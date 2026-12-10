-- Only the single hand/slot prop uses global texture replacement; walls have independent textured quads.
local P,A,D=PolaroidDui,PolaroidA,PolaroidD;local F={};PolaroidPaper=F
local held,walls,viewer,waste=nil,{},nil,nil;local requested={}
local expected={view={},slot={},wallImage={},frameImage={}}
RegisterNetEvent('olu:film:incoming',function(kind,id)
 local bucket=expected[kind];if source~=65535 or not bucket or type(id)~='string' then return end
 local now=GetGameTimer();for key,untilAt in pairs(bucket) do if untilAt<now then bucket[key]=nil end end
 bucket[id]=now+15000
end)
local function authorized(kind,ph)
 if type(ph)~='table' or type(ph.id)~='string' then return false end
 local bucket=expected[kind];local untilAt=bucket[ph.id];bucket[ph.id]=nil
 return source==65535 or (tonumber(source)==0 and untilAt and GetGameTimer()<=untilAt)
end
local function snapshot(ph) local copy={};for k,v in pairs(ph) do copy[k]=v end;copy.ageMs=ph.ageMs+math.max(0,GetGameTimer()-(ph.received or GetGameTimer()));return copy end
F.snapshot=snapshot
local photoPose='cellphone@'
local cameraPose='anim@amb@business@cfid@cfid_photograph@'
local readClip='cellphone_text_read_base'
local function discard(o)
 if o and DoesEntityExist(o) then SetEntityAsMissionEntity(o,true,true);DetachEntity(o,true,false);DeleteEntity(o) end
end
local function release(s)
 if not s or s.dead then return end
 if s.writing then s.writing=nil;SendNUIMessage({type='inkClose'}) end
 PolaroidInput.release(s)
 PolaroidHint(s,nil);s.dead=true
 if s.anim and s.ped then StopAnimTask(s.ped,s.anim[1],s.anim[2],2.5) end
 if s.h then P.send(s.h,{type='sleep'});P.release(s.h);s.h=nil end
 for i=#(s.objs or {}),1,-1 do discard(s.objs[i]) end
end
local function play(s,dict,clip,duration,flags)
 RequestAnimDict(dict)
 if not HasAnimDictLoaded(dict) then return false end
 -- TaskPlayAnim cross-fades the secondary task. Do not clear the arms between clips.
 TaskPlayAnim(s.ped,dict,clip,3.0,-3.0,duration,flags,0,false,false,false);s.anim={dict,clip};return true
end
local function send(s) if s and s.h and s.ph then P.send(s.h,{type='paper',photo=snapshot(s.ph)}) end end
local function finishWriting(s)
 s.writing=nil;PolaroidInput.claim(s,s.zoom and 'zoom' or 'hand');SendNUIMessage({type='inkClose'})
 PolaroidHint(s,s.zoom and 'zoom' or 'hand')
end
RegisterNUICallback('inkExit',function(_,cb)
 local s=held;if s and s.writing and not s.inkSaving then finishWriting(s) end;cb(true)
end)
RegisterNUICallback('inkSave',function(d,cb)
 local s=held
 if not s or not s.writing or s.inkSaving or d.id~=s.ph.id then cb({ok=false});return end
 s.inkSaving=true
 local ok,ink,msg=pcall(lib.callback.await,'olu:film:ink',false,d.id,d.version,d.ink)
 s.inkSaving=nil
 if not ok or not ink then cb({ok=false,message=msg or PolaroidText('ink_could_not_be_saved')});return end
 s.ph.ink=ink;TriggerEvent('olu:film:inkChanged',s.ph.id,ink)
 if held==s and not s.dead then send(s);finishWriting(s);PolaroidLCD.sound('pressPaper',s.ph.model) end
 cb({ok=true})
end)
function F.ready(surface) if surface=='image' then send(held) elseif surface=='album' then send(viewer) elseif surface=='wall' then for _,s in pairs(walls) do send(s) end end end
local function texture(s,surface)
    local bare=surface=='image';local h,why=P.acquire(surface=='album' and 'live' or 'paper',surface..s.ph.id,'https://cfx-nui-'..GetCurrentResourceName()..'/dui/audio.html?paper=1&surface='..surface,bare and 512 or 800,bare and 622 or 971)
    if not h then return false end;if s.dead then P.release(h);return false end
    if bare and not P.bindPaper(h) then P.release(h);return false end;s.h=h;send(s);return true
end
F.authorizedImage=authorized
F.frameTexture=texture
F.sendPhoto=send
F.releaseSurface=release
function F.busy() return held~=nil or viewer~=nil end
local function spawn(s,name)
 local m=joaat(name);RequestModel(m);requested[m]=(requested[m] or 0)+1;local untilAt=GetGameTimer()+5000
 while not HasModelLoaded(m) and not s.dead and GetGameTimer()<untilAt do Wait(15) end
 local o;if HasModelLoaded(m) and not s.dead then local pos=GetEntityCoords(PlayerPedId());o=CreateObjectNoOffset(m,pos.x,pos.y,pos.z,false,false,false);if o~=0 then SetEntityAsMissionEntity(o,true,true);SetEntityHasGravity(o,false);s.objs[#s.objs+1]=o;SetEntityCollision(o,false,false) else o=nil end end
 requested[m]=(requested[m] or 1)-1;if requested[m]<=0 then requested[m]=nil;SetModelAsNoLongerNeeded(m) end;return o
end
local function attach(o,to,b,x,y,z,rx,ry,rz) AttachEntityToEntity(o,to,b,x,y,z,rx+.0,ry+.0,rz+.0,false,false,false,true,2,true) end
local function grip(o,left) local ped=PlayerPedId();attach(o,ped,GetPedBoneIndex(ped,left and 18905 or 57005),.033,-.006,-.020,left and 65 or -85,8,80) end
-- Integral of 0.3s acceleration, 0.6s cruise and 0.3s deceleration (normalised travel).
local function travel(x) if x<.25 then return x*x/.375 elseif x<.75 then return (x-.125)/.75 else return 1-(1-x)*(1-x)/.375 end end
local length,halfWidth=.1079,.04445
-- Local Y points into the camera. The sheet's leading edge is at -length/2.
local function outletPoint(s,x,along,height)
 local o=s.outlet
 return o.x+x,o.y+along*s.outletCos-height*s.outletSin,o.z+along*s.outletSin+height*s.outletCos
end
local function paperRise(t) return .00020+.00236*t*t end
local function posePaper(s,fraction)
 local x,y,z=outletPoint(s,0,(.5-fraction)*length,-paperRise(fraction))
 attach(s.paper,s.body,-1,x,y,z,s.outlet.pitch,0,0)
end
local function curled(s,fraction)
 local function point(x,t)
  return GetOffsetFromEntityInWorldCoords(s.body,outletPoint(s,x,-t*length,paperRise(fraction-t)-paperRise(fraction)))
 end
 local tx,tn
 if s.h and s.phase~='motor' then tx,tn=P.texture(s.h) end
 local function triangle(a,b,c,au,av,bu,bv,cu,cv)
  if tx and tn then
   DrawSpritePoly(a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z,255,255,255,255,tx,tn,au,av,1.,bu,bv,1.,cu,cv,1.)
   DrawPoly(c.x,c.y,c.z,b.x,b.y,b.z,a.x,a.y,a.z,220,220,213,255)
  else
   DrawPoly(a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z,237,236,225,255)
   DrawPoly(c.x,c.y,c.z,b.x,b.y,b.z,a.x,a.y,a.z,220,220,213,255)
  end
 end
 for i=1,4 do
  local t0=fraction*(i-1)/4;local t1=fraction*i/4
  local a,b,c,d=point(-halfWidth,t0),point(halfWidth,t0),point(halfWidth,t1),point(-halfWidth,t1)
  local v0,v1=1.-fraction+t0,1.-fraction+t1
  triangle(a,c,b,0.,v0,1.,v1,1.,v0);triangle(a,d,c,0.,v0,0.,v1,1.,v1)
 end
end
local function shell(s,left)
 local model=PolaroidModels[s.ph and s.ph.model or 'classic'] or PolaroidModels.classic
 s.outlet=model.outlet;s.outletCos=math.cos(math.rad(s.outlet.pitch));s.outletSin=math.sin(math.rad(s.outlet.pitch))
 s.body=spawn(s,model.body);if not s.body then return false end;if left then
  -- base_photographer: midpoint of the two index knuckles in left wrist space.
  -- Model has its lens/eject slot on -Y, its back on +Y and its top on +Z.
  attach(s.body,s.ped,GetPedBoneIndex(s.ped,18905),.1645,-.0027,.0668,15.45,116.10,76.50)
 else grip(s.body,false) end;s.parts={};if model.body~='cam_body' then return true end;for i,p in ipairs(A.parts) do local o=spawn(s,p[1]);if not o then return false end;attach(o,s.body,-1,p[2],p[3],p[4],0,0,0);s.parts[i]=o end;return true
end
-- Fixed in the native reading wrist's local space. Neither camera heading nor
-- the individual animated fingertips drive the paper transform.
local function enterHand(s)
 DetachEntity(s.paper,true,false);SetEntityCollision(s.paper,false,false);FreezeEntityPosition(s.paper,false)
 attach(s.paper,s.ped,GetPedBoneIndex(s.ped,57005),.1588,.0376,-.0167,18.18,-160.59,-57.06)
 s.phase='hand';s.entry=s.body and readClip or 'cellphone_text_in';s.showAt=GetGameTimer()+(s.body and 460 or 650)
 PolaroidInput.claim(s,'hand');PolaroidHint(s,'hand');SetEntityVisible(s.paper,true,false);RequestAnimDict(photoPose)
end
-- Fullscreen lightbox, not an FOV change. Reuse the same developing image DUI;
-- no screenshot, photo copy, extra DUI, or reset of the development clock.
local function drawMagnified(s)
 local t,n=P.texture(s.h);if not t then return end
 local aspect=GetAspectRatio(false);local h=math.min(.94,.94*aspect*1.214);local w=h/(1.214*aspect)
 DrawRect(.5,.5,1.,1.,13,15,14,245)
 DrawSprite(t,n,.5,.5,w,h,0.,255,255,255,255)
end
function F.stow() if held and held.phase=='hand' then release(held);held=nil end;if viewer then release(viewer);viewer=nil end end
function F.active() return held~=nil or viewer~=nil end
function F.pending() return held and held.phase~='hand' end
function F.slot(ph,restored)
 if held and held.ph.id==ph.id then return end;release(held);ph.received=ph.received or GetGameTimer();local s={ped=PlayerPedId(),ph=ph,phase='loading',objs={}};held=s;RequestAnimDict(cameraPose);RequestAnimDict(photoPose)
 CreateThread(function() if not shell(s,true) then if held==s then release(s);held=nil end;return end;s.paper=spawn(s,'paper');if not s.paper then release(s);if held==s then held=nil end;return end;posePaper(s,restored and .4 or 0);s.travel=restored and .4 or 0;SetEntityVisible(s.paper,false,false);if s.dead then return end;s.t0=GetGameTimer()+D.motorDelay;s.phase=restored and 'slot' or 'motor';PolaroidHint(s,'eject')
 end)
end
RegisterNetEvent('olu:film:slot',function(ph,restored) if authorized('slot',ph) then if restored and PolaroidLiveActive() then ExecuteCommand('polaroid_b down') end;F.slot(ph,restored) end end)
RegisterNetEvent('olu:film:hand',function(id) local s=held;if source~=65535 or not s or s.ph.id~=id or not s.paper then return end;if s.phase=='hand' or s.phase=='zoom' then return end;enterHand(s);PolaroidLCD.sound('pull',s.ph.model) end)
RegisterNetEvent('olu:film:stow',function(id) if source==65535 and held and held.ph.id==id then release(held);held=nil end end)
RegisterNetEvent('olu:film:waste',function() if source~=65535 then return end;release(waste);local s={objs={}};waste=s;CreateThread(function() if shell(s) then local h=A.parts[3];attach(s.parts[3],s.body,-1,h[2],h[3],h[4],45,0,0);s.paper=spawn(s,'paper_waste');if s.paper then local start=GetGameTimer();while not s.dead and GetGameTimer()-start<1050 do posePaper(s,math.min(1,(GetGameTimer()-start)/900));Wait(0) end;if not s.dead then DetachEntity(s.paper,true,true);SetEntityCollision(s.paper,true,true);SetEntityHasGravity(s.paper,true);ActivatePhysics(s.paper);Wait(1600) end end end;release(s);if waste==s then waste=nil end end) end)
local function wallRay(id) local a=GetFinalRenderedCamCoord();local r=GetFinalRenderedCamRot(2);local x,z=math.rad(r.x),math.rad(r.z);local b=a+vector3(-math.sin(z)*math.cos(x),math.cos(z)*math.cos(x),math.sin(x))*7
 local ray=StartShapeTestLosProbe(a.x,a.y,a.z,b.x,b.y,b.z,1,PlayerPedId(),7);for _=1,12 do Wait(0);local done,hit,p,n=GetShapeTestResult(ray);if done==2 then if (hit==1 or hit==true) and math.abs(n.z)<.35 and #(p-GetEntityCoords(PlayerPedId()))<=2.9 then TriggerServerEvent('olu:film:wall',id,p.x,p.y,p.z,n.x,n.y,n.z) end;break end end end
exports('wallItem',function(id) CreateThread(function() wallRay(id) end) end)
RegisterCommand('polaroid_wall',function() local s=viewer or held;if s and s.ph and (s==viewer or s.phase=='hand') then wallRay(s.ph.id) end end,false)
RegisterNetEvent('olu:film:walls',function(rows) if source~=65535 then return end;local seen={};for _,r in ipairs(rows) do seen[r.id]=true;if not walls[r.id] then walls[r.id]={r=r} end end;for id,s in pairs(walls) do if not seen[id] then release(s);walls[id]=nil end end end)
RegisterNetEvent('olu:film:wallImage',function(ph) if not authorized('wallImage',ph) then return end;local s=walls[ph.id];if not s or s.ph then return end;ph.received=GetGameTimer();s.ph=ph;CreateThread(function() if not texture(s,'wall') then s.ph=nil end end) end)
local function drawWall(s)
 local r=s.r;local t,n=P.texture(s.h);if not t then return end;local norm=vector3(r.nx,r.ny,r.nz);local pos=vector3(r.x,r.y,r.z)+norm*.009;local right=vector3(-norm.y,norm.x,0);right=right/#right;local up=vector3(-right.y*norm.z,right.x*norm.z,norm.x*right.y-norm.y*right.x);right=right*.04445;up=up*.05395;local a,b,c,d=pos-right+up,pos+right+up,pos+right-up,pos-right-up
 local function tri(i,j,k,u,v,w,y,e,f) DrawSpritePoly(i.x,i.y,i.z,j.x,j.y,j.z,k.x,k.y,k.z,255,255,255,255,t,n,u,v,1.0,w,y,1.0,e,f,1.0) end;tri(a,c,b,0.0,0.0,1.0,1.0,1.0,0.0);tri(a,d,c,0.0,0.0,0.0,1.0,1.0,1.0)
end

CreateThread(function() while not P.stopped do local active=false;local pos=GetEntityCoords(PlayerPedId());for id,s in pairs(walls) do local r=s.r;if #(pos-vector3(r.x,r.y,r.z))<=D.wallDistance then if s.h then drawWall(s);active=true elseif not s.ph and GetGameTimer()>(s.retry or 0) then s.retry=GetGameTimer()+3500;TriggerServerEvent('olu:film:wallImage',id) end elseif s.h then release(s);walls[id]={r=r} end end
 local s=held;local now=GetGameTimer();if s and s.paper and not s.dead then active=true
  if not s.writing and s.phase~='hand' and s.phase~='pocket' and not PolaroidLiveActive() then PolaroidInput.claim(s,'eject') end
  if now>=(s.visibilityAt or 0) then
    s.visibilityAt=now+250;local subject=s.body or s.paper;local shown=(s.phase=='hand' or IsEntityOnScreen(subject) and not IsEntityOccluded(subject)) and not IsPauseMenuActive()
    if shown and not s.h and not s.opening then s.opening=true;CreateThread(function() texture(s,'image');s.opening=false end)
    elseif not shown and s.h then P.send(s.h,{type='sleep'});P.release(s.h);s.h=nil end
  end
  if s.ped~=PlayerPedId() or IsEntityDead(s.ped) or IsPedInAnyVehicle(s.ped,false) then release(s);held=nil
  elseif s.phase=='motor' and now>=s.t0 then
   if not s.sounding then s.sounding=true;PolaroidLCD.sound('motor',s.ph.model) end
   if not s.anim then play(s,cameraPose,'base_photographer',-1,49) end
   local x=math.min(1,(now-s.t0)/D.ejectMs);s.travel=.4*travel(x)
   if x==1 then posePaper(s,.4);s.phase='slot' end
  elseif s.phase=='slot' and not PolaroidLiveActive() and HasAnimDictLoaded(photoPose) then
   TriggerServerEvent('olu:film:grip',s.ph.id);s.phase='pull';s.start=now
  elseif s.phase=='pull' then
   local x=math.min(1,math.max(0,(now-s.start-D.holdMs)/D.pullMs));s.travel=.4+.6*x*x*(3-2*x);posePaper(s,s.travel)
   if x==1 then TriggerServerEvent('olu:film:pull',s.ph.id);s.phase='wait';s.start=now end
  elseif s.phase=='wait' and now-s.start>4000 then
   s.travel=.4;s.phase='blocked';PolaroidHint(s,'blocked');posePaper(s,.4)
  elseif s.phase=='blocked' and PolaroidInput.pressed(s,'use') then s.phase='slot'
  elseif s.phase=='hand' then
   if s.entry then
    if play(s,photoPose,s.entry,-1,s.entry==readClip and 49 or 50) then
     s.poseAt=now+(s.entry==readClip and 380 or math.floor(1000*GetAnimDuration(photoPose,s.entry)));s.entry=nil
    end
   elseif now>=(s.poseAt or 0) and not IsEntityPlayingAnim(s.ped,photoPose,readClip,3) then
    if play(s,photoPose,readClip,-1,49) then s.poseAt=now+400 end
   end
   if s.body and now>=s.showAt then
    for i=#s.objs,1,-1 do if s.objs[i]~=s.paper then discard(s.objs[i]) end end
    s.objs={s.paper};s.body=nil;s.parts=nil
   end
   -- Default is the player's unmodified gameplay camera. Look inputs 1/2 are
   -- reserved only in the flat inspection mode; rotating in hand is unrestricted.
   for _,k in ipairs({24,25}) do DisableControlAction(0,k,true) end
   local toggle=PolaroidInput.pressed(s,'near');local back=PolaroidInput.pressed(s,'back')
   if LocalPlayer.state.invOpen then F.stow()
   elseif s.writing then HideHudAndRadarThisFrame()
   elseif PolaroidInput.pressed(s,'write') then
    s.writing=true;PolaroidInput.claim(s,'editor');PolaroidHint(s,'ink');SendNUIMessage({type='inkOpen',photo=snapshot(s.ph)})
   elseif s.zoom and (toggle or back) then s.zoom=false;PolaroidInput.claim(s,'hand');PolaroidHint(s,'hand')
   elseif not s.zoom and toggle then s.zoom=true;PolaroidInput.claim(s,'zoom');PolaroidHint(s,'zoom')
   elseif PolaroidInput.pressed(s,'use') or back then
    s.zoom=false
    local ms=math.floor(1000*GetAnimDuration(photoPose,'cellphone_text_out'));play(s,photoPose,'cellphone_text_out',ms,48);s.phase='pocket';s.ends=now+ms
   end
   if s.zoom and not s.writing and not s.dead then
    DisableControlAction(0,1,true);DisableControlAction(0,2,true);HideHudAndRadarThisFrame();drawMagnified(s)
   end
  elseif s.phase=='pocket' then if now>=s.ends then release(s);held=nil end
  end
  if s.body and not s.dead and s.phase~='hand' and s.phase~='pocket' and (s.travel or 0)>0 then curled(s,s.travel) end
 end
 if viewer and (IsEntityDead(PlayerPedId()) or IsPedInAnyVehicle(PlayerPedId(),false)) then release(viewer);viewer=nil end
 if viewer and viewer.h then active=true;local t,n=P.texture(viewer.h);local a=GetAspectRatio(false);local h=math.min(.84,a*.9*1.214);DrawRect(.5,.5,1.,1.,16,16,16,210);local width=h/1.214/a;local turn=math.min(1,(now-viewer.born)/240);local scale=.84+.16*turn;DrawRect(.5,.5,width*1.17,h*1.08,88,75,59,255);DrawRect(.5,.5,width*1.13,h*1.04,206,194,175,255);DrawRect(.5-width*.545,.5,width*.012,h*1.03,145,134,113,255);DrawSprite(t,n,.5+(1-turn)*width*.06,.5,width*scale,h,(1-turn)*1.8,255,255,255,255)
  if PolaroidInput.pressed(viewer,'back') then release(viewer);viewer=nil elseif PolaroidInput.pressed(viewer,'next') and viewer.page<viewer.total then TriggerServerEvent('olu:film:view',viewer.slot,viewer.page+1) elseif PolaroidInput.pressed(viewer,'prev') and viewer.page>1 then TriggerServerEvent('olu:film:view',viewer.slot,viewer.page-1) end end;Wait(active and 0 or 160) end end)
RegisterNetEvent('olu:film:view',function(ph,slot,page,total,inAlbum)
 if not authorized('view',ph) or PolaroidLiveActive() or (PolaroidInput.busy() and not F.active()) or F.pending() then return end
 F.stow();ph.received=GetGameTimer()
 if not inAlbum then
  local s={ph=ph,ped=PlayerPedId(),phase='loading',objs={}};held=s
  CreateThread(function() s.paper=spawn(s,'paper');if held~=s then return end;if s.paper then enterHand(s) else release(s);held=nil end end);return
 end
 local s={ph=ph,slot=slot,page=page,total=total,born=GetGameTimer()};viewer=s;PolaroidInput.claim(s,'album');PolaroidHint(s,'album',('%d / %d'):format(page,total))
 CreateThread(function() if texture(s,'album') then
  if viewer==s then PolaroidLCD.sound('page',ph.model) end
 elseif viewer==s then release(s);viewer=nil end end)
end)
local function slotNumber(data,slot) return type(slot)=='number' and slot or type(slot)=='table' and slot.slot or type(data)=='table' and data.slot end
exports('viewItem',function(data,slot)
 if F.pending() or PolaroidLiveActive() then PolaroidNotice(PolaroidText('finish_the_current_shot_first'));return end
 local n=slotNumber(data,slot);if n then TriggerServerEvent('olu:film:view',n,1) end
end)
exports('loadPack',function(data,slot) local n=slotNumber(data,slot);if n then TriggerServerEvent('olu:film:reload',n) end end)
exports('useCamera',function(data,slot)
 local name=type(slot)=='table' and slot.name or data.name
 for model,body in pairs(PolaroidModels) do
  if body.item==name then
   if PolaroidLiveActive() then
    local same=PolaroidModel()==model
    ExecuteCommand('polaroid_b down')
    if same then return end
   end
   PolaroidChoose(model);return
  end
 end
end)
RegisterCommand('polaroid_album',function(_,args) local slot=tonumber(args[1]);if slot then TriggerServerEvent('olu:film:view',slot,1) end end,false)
local function stop(r) if r~=GetCurrentResourceName() then return end;release(held);release(viewer);release(waste);for _,s in pairs(walls) do release(s) end;for m in pairs(requested) do SetModelAsNoLongerNeeded(m) end;RemoveAnimDict(photoPose);RemoveAnimDict(cameraPose);LocalPlayer.state:set('polaroidFinder',false,false) end
AddEventHandler('onClientResourceStop',stop);AddEventHandler('onResourceStop',stop)
