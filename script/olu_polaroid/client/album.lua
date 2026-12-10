local book,pending,serial=nil,false,0
local props={}
local dict='olu_album_reading'
local function playHold(s)
    local clip=(s.coverTurn and s.coverTurn.toOpen or (not s.coverTurn and s.opened)) and 'open' or 'closed'
    if s.clip~=clip or not IsEntityPlayingAnim(s.ped,dict,clip,3) then
        TaskPlayAnim(s.ped,dict,clip,5.,-4.,-1,49,1.,false,false,false)
        s.clip=clip
    end
end
local pool=PolaroidDui
local WIDTH,HEIGHT=1120,768
local bodies={}
for _,binding in ipairs({'linen','leather','indigo','clay','cream','graphite','lilac','ochre'}) do
    for _,pose in ipairs({'open','closed'}) do
        local name=binding..'_'..pose;bodies[name]=joaat('olu_album_'..name)
    end
end
local function drop(v)
    if v.obj and DoesEntityExist(v.obj) then DeleteEntity(v.obj) end
    if v.request then SetModelAsNoLongerNeeded(v.request) end
end
local function cross(a,b)
    return vector3(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)
end
-- The two clips place the wrists at the lower corners. Fit the cover to the
-- animated hand plane so the prop and fingers share the same breathing motion.
local function pose(v)
    local ped=v.ped
    local left=GetPedBoneCoords(ped,18905,0.,0.,0.)
    local right=GetPedBoneCoords(ped,57005,0.,0.,0.)
    local r=right-left
    if #r<.01 then local h=GetEntityForwardVector(ped);r=vector3(h.y,-h.x,0.) end
    r=r/#r
    local normal=GetPedBoneCoords(ped,18905,0.,0.,1.)-left+right-GetPedBoneCoords(ped,57005,0.,0.,1.)
    local f=cross(normal,r)
    if #f<.01 then f=cross(vector3(0.,0.,1.),r) end
    if #f<.01 then f=GetEntityForwardVector(ped) end
    f=f/#f
    local up=cross(r,f)
    local origin=(left+right)*.5+f*.082+up*.042
    SetEntityMatrix(v.obj,f.x,f.y,f.z,r.x,r.y,r.z,up.x,up.y,up.z,origin.x,origin.y,origin.z)
    return origin,r,f,up
end
local holders={}
AddStateBagChangeHandler('oluMemoryAlbum',nil,function(bag,_,name)
    local id=tonumber(bag:match('^player:(%d+)$'))
    if id then holders[id]=bodies[name] and name or nil end
end)
local function reconcileHolders()
    local scoped={}
    for _,player in ipairs(GetActivePlayers()) do
        if player~=PlayerId() then
            local id=GetPlayerServerId(player)
            local name=Player(id).state.oluMemoryAlbum
            if bodies[name] then scoped[id]=name end
        end
    end
    holders=scoped
end
CreateThread(function()
    local nextReconcile=0
    while true do
        local now=GetGameTimer()
        if now>=nextReconcile then reconcileHolders();nextReconcile=now+8000 end
        local ownId=GetPlayerServerId(PlayerId())
        holders[ownId]=book and book.binding..(book.opened and '_open' or '_closed') or nil
        local seen={};local here=GetEntityCoords(PlayerPedId())
        for id,name in pairs(holders) do
            local player=GetPlayerFromServerId(id)
            local ped=player~=-1 and GetPlayerPed(player)
            if ped and DoesEntityExist(ped) and #(here-GetEntityCoords(ped))<20 then
                local model=bodies[name]
                if model and (IsEntityPlayingAnim(ped,dict,'closed',3) or IsEntityPlayingAnim(ped,dict,'open',3)) then
                    seen[id]=true;local v=props[id]
                    if not v or v.ped~=ped then
                        if v then drop(v) end
                        v={ped=ped};props[id]=v
                    end
                    if v.request and v.request~=model then SetModelAsNoLongerNeeded(v.request);v.request=nil end
                    if v.model~=model then
                        if not v.request then RequestModel(model);v.request=model end
                        if HasModelLoaded(model) then
                            local pos=GetEntityCoords(ped)
                            local obj=CreateObjectNoOffset(model,pos.x,pos.y,pos.z,false,false,false)
                            if obj~=0 then
                                if v.obj then DeleteEntity(v.obj) end
                                v.obj=obj;v.hidden=nil;v.model=model;v.open=name:sub(-5)=='_open'
                                SetEntityCollision(obj,false,false);FreezeEntityPosition(obj,true);pose(v)
                                SetModelAsNoLongerNeeded(model);v.request=nil
                            end
                        end
                    end
                end
            end
        end
        for id,v in pairs(props) do if not seen[id] then drop(v);props[id]=nil end end
        Wait(book and 50 or next(props) and 180 or 450)
    end
end)

local function surface(s,v,origin,r,f,up)
    local tx,tn=pool.texture(s.handle);if not tx then return end
    -- Match the exported leaf profile, including the dip at the sewn binding.
    local wide=s.coverTurn~=nil or s.opened==true
    local profile=wide and {{-.140,.0052},{-.036,.0079},{-.009,.0058},{0.,.0025},{.009,.0058},{.036,.0079},{.140,.0052}}
        or {{-.069,.01055},{.069,.01055}}
    local width=wide and .280 or .138
    local half=wide and .096 or .097
    local function uv(x)return wide and (.5+x/width) or (.5+.5*x/width) end
    local function tri(a,b,c,u,t,w,x,y,z)
        DrawSpritePoly(a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z,255,255,255,255,tx,tn,u,t,1.,w,x,1.,y,z,1.)
    end
    local cols={}
    for i,pt in ipairs(profile) do
        local mid=origin+r*pt[1]+up*pt[2]
        cols[i]={mid+f*half,mid-f*half,uv(pt[1])}
    end
    for i=1,#cols-1 do
        local a,d,u=table.unpack(cols[i]);local b,c,w=table.unpack(cols[i+1])
        tri(a,d,c,u,0.,u,1.,w,1.);tri(a,c,b,u,0.,w,1.,w,0.)
        -- GTA culls by triangle winding, including on different graphics paths.
        tri(a,c,d,u,0.,w,1.,u,1.);tri(a,b,c,u,0.,w,0.,w,1.)
    end
    s.columns=cols
end
-- Invert each projected quadrilateral. This also works during camera interpolation and on ultrawide screens.
local function onQuad(a,b,c,d,x,y)
    local function project(p)
        local ok,sx,sy=GetScreenCoordFromWorldCoord(p.x,p.y,p.z)
        if ok then return {x=sx,y=sy} end
    end
    a,b,c,d=project(a),project(b),project(c),project(d)
    if not a or not b or not c or not d then return end
    local bx,by=b.x-c.x,b.y-c.y;local dx,dy=d.x-c.x,d.y-c.y
    local ex,ey=a.x-b.x+c.x-d.x,a.y-b.y+c.y-d.y
    local det=bx*dy-dx*by;if math.abs(det)<1e-10 then return end
    local g,h=(ex*dy-dx*ey)/det,(bx*ey-ex*by)/det
    local k,l=b.x-a.x+g*(b.x-x),d.x-a.x+h*(d.x-x)
    local m,n=b.y-a.y+g*(b.y-y),d.y-a.y+h*(d.y-y)
    det=k*n-l*m;if math.abs(det)<1e-10 then return end
    return ((x-a.x)*n-l*(y-a.y))/det,(k*(y-a.y)-(x-a.x)*m)/det
end
local function pointer(s,x,y)
    if not s.columns or not s.handle then return false end
    local best,px,py
    for i=1,#s.columns-1 do
        local a,d,u=table.unpack(s.columns[i]);local b,c,w=table.unpack(s.columns[i+1])
        local across,down=onQuad(a,b,c,d,x,y)
        if across then
            local miss=math.max(0,-across,across-1)*math.abs(w-u)+math.max(0,-down,down-1)
            if not best or miss<best then best=miss;px=(u+across*(w-u))*WIDTH;py=down*HEIGHT end
        end
    end
    if not best or (best>.0005 and not s.drag) then return false end
    px=math.floor(math.max(0,math.min(WIDTH-1,px)));py=math.floor(math.max(0,math.min(HEIGHT-1,py)))
    if px~=s.px or py~=s.py then pool.mouse(s.handle,'move',px,py);s.px,s.py=px,py end
    return true
end
local function hint(s)
    PolaroidHint(s,s.write and 'bookWrite' or s.cursor and 'bookMouse' or s.cam and 'bookNear' or 'bookHand')
end
local function cursor(s,on)
    on=on and s.cam~=nil and s.handle~=nil
    if on==s.cursor then return end
    s.cursor=on;s.px=nil;s.py=nil
    if s.handle then
        pool.send(s.handle,{type='bookPointer',active=on})
        if not on and s.drag then pool.mouse(s.handle,'up');s.drag=false end
    end
    hint(s)
end
local function camera(s,origin,f,up)
    local aspect=GetAspectRatio(false)
    local height=math.max(.245,.34/math.max(.5,aspect))
    -- Look down from slightly beyond the page normal to keep the lens clear of the reader's face.
    local eye=origin+(up+f*.28)*(height/(2*math.tan(math.rad(17))))
    SetCamCoord(s.cam,eye.x,eye.y,eye.z);PointCamAtCoord(s.cam,origin.x,origin.y,origin.z)
end
local function leaveFirstPerson(s)
    if not s.firstCam then return end
    if not s.cam then RenderScriptCams(false,false,0,true,true) end
    DestroyCam(s.firstCam,false);s.firstCam=nil
end
local function firstPerson(s,origin)
    if s.cam or GetFollowPedCamViewMode()~=4 then leaveFirstPerson(s);return end
    if not s.firstCam then
        local cam=CreateCam('DEFAULT_SCRIPTED_CAMERA',true);if cam==0 then return end
        s.firstCam=cam;s.lookYaw=0.;s.lookPitch=0.
        SetCamNearClip(cam,.025);SetCamFov(cam,60.)
        RenderScriptCams(true,true,180,true,true)
    end
    local head=GetPedBoneCoords(s.ped,31086,0.,0.,0.)
    local ahead=GetEntityForwardVector(s.ped)
    local eye=head+ahead*.155+vector3(0.,0.,.06)
    local delta=origin-eye
    local gain=IsUsingKeyboard(0) and 9. or 115.*GetFrameTime()
    s.lookYaw=math.max(-82.,math.min(82.,s.lookYaw-GetControlNormal(0,1)*gain))
    s.lookPitch=math.max(-48.,math.min(60.,s.lookPitch-GetControlNormal(0,2)*gain))
    local pitch=math.deg(math.atan(delta.z,math.sqrt(delta.x^2+delta.y^2)))
    local yaw=math.deg(math.atan(-delta.x,delta.y))
    SetCamCoord(s.firstCam,eye.x,eye.y,eye.z)
    SetCamRot(s.firstCam,math.max(-85.,math.min(85.,pitch+s.lookPitch)),0.,yaw+s.lookYaw,2)
end
local function leaveNear(s,immediate)
    cursor(s,false)
    if s.cam then
        RenderScriptCams(false,not immediate,340,true,true);DestroyCam(s.cam,false);s.cam=nil
    end
end
local function close(immediate)
    serial=serial+1;pending=false
    local s=book;if not s then return end
    if s.write then SendNUIMessage({type='bookTypingClose',token=s.token}) end
    leaveFirstPerson(s);leaveNear(s,immediate);book=nil;PolaroidHint(s,nil);PolaroidInput.release(s)
    if s.handle then pool.release(s.handle,true);s.handle=nil end
    if s.clip then StopAnimTask(s.ped,dict,s.clip,2.) end
    TaskClearLookAt(s.ped);RemoveAnimDict(dict)
    local id=GetPlayerServerId(PlayerId());if props[id] then drop(props[id]);props[id]=nil end
    TriggerServerEvent('olu:book:close',s.key)
end
local function input(s,d)
    if book~=s then return end
    if d.write and s.write==d.write and type(d.value)=='string' and #d.value<=1200 then
        pool.send(s.handle,{type='bookText',write=d.write,value=d.value,done=d['end'],cancel=d.cancel})
        if d['end'] then s.write=nil;PolaroidInput.claim(s,'book');cursor(s,true) end
    elseif s.write then return
    elseif d.page and s.cam and s.ready then pool.send(s.handle,{type='bookPage',direction=d.page})
    elseif d.alt then cursor(s,not s.cursor)
    elseif d.leave and not s.saving then
        if s.ready and s.handle then pool.send(s.handle,{type='bookBack'}) else close(false) end
    elseif d.near then
        if s.cam then leaveNear(s,false)
        elseif s.origin and s.handle then
            local cam=CreateCam('DEFAULT_SCRIPTED_CAMERA',true)
            if cam~=0 then
                s.cam=cam;SetCamFov(cam,34.);SetCamNearClip(cam,.025)
                camera(s,s.origin,s.f,s.up);RenderScriptCams(true,true,420,true,true)
            end
        end
        hint(s)
    elseif s.cursor and type(d.x)=='number' and type(d.y)=='number' then
        local inside=pointer(s,d.x,d.y)
        if d.button=='down' and inside and not s.drag then pool.mouse(s.handle,'down');s.drag=true
        elseif d.button=='up' and s.drag then pool.mouse(s.handle,'up');s.drag=false
        elseif d.wheel and inside then pool.mouse(s.handle,'wheel',0,d.wheel>0 and -120 or 120) end
    end
end
CreateThread(function()
    while true do
        local id=GetPlayerServerId(PlayerId())
        for player,v in pairs(props) do
            if v.obj and DoesEntityExist(v.obj) and DoesEntityExist(v.ped) then
                local origin,r,f,up=pose(v);local s=book
                if player==id and s then
                    s.origin,s.f,s.up=origin,f,up
                    firstPerson(s,origin)
                    if s.cam then camera(s,origin,f,up) end
                    if s.write then
                        DisableControlAction(0,30,true);DisableControlAction(0,31,true)
                        for control=32,35 do DisableControlAction(0,control,true) end
                        DisableControlAction(0,21,true);DisableControlAction(0,22,true)
                    end
                    DisableControlAction(0,24,true);DisableControlAction(0,25,true)
                    local hideBody=s.coverTurn~=nil or (s.opened==true)~=v.open
                    if hideBody~=v.hidden then SetEntityVisible(v.obj,not hideBody,false);v.hidden=hideBody end
                    if s.handle then surface(s,v,origin,r,f,up) end
                    if s.cursor then
                        SetMouseCursorActiveThisFrame()
                        DisableControlAction(0,1,true);DisableControlAction(0,2,true)
                        pointer(s,GetDisabledControlNormal(0,239),GetDisabledControlNormal(0,240))
                    end
                end
            end
        end
        Wait(next(props) and 0 or 100)
    end
end)
local function open(slot)
    if book or pending or PolaroidLiveActive() or PolaroidPaper.pending() then return end
    if PolaroidInput.busy() and not PolaroidPaper.active() then return end
    PolaroidPaper.stow()
    if LocalPlayer.state.invOpen then exports.ox_inventory:closeInventory() end
    local ped=PlayerPedId();if IsEntityDead(ped) or IsPedInAnyVehicle(ped,false) then return end
    pending=true;serial=serial+1;local token=serial
    local ok,data=pcall(lib.callback.await,'olu:book:open',false,slot)
    if serial~=token then return end
    pending=false
    if not ok or not data then PolaroidNotice(PolaroidText('cannot_open_this_album_right_now'));return end
    if PolaroidInput.busy() or PolaroidLiveActive() then TriggerServerEvent('olu:book:close',data.key);return end
    local s={key=data.key,data=data,binding=data.binding,ped=ped,slot=slot,token=token,cursor=false}
    book=s
    s.action=function(action,down)
        if action=='cursor' then if down then cursor(s,not s.cursor) end
        elseif action=='near' then input(s,{near=true})
        elseif action=='back' then input(s,{leave=true})
        elseif action=='prev' or action=='next' then input(s,{page=action})
        elseif s.cursor and (action=='shutter' or action=='up' or action=='down') then
            local event={x=GetDisabledControlNormal(0,239),y=GetDisabledControlNormal(0,240)}
            if action=='shutter' then event.button=down and 'down' or 'up'
            else event.wheel=action=='up' and -1 or 1 end
            input(s,event)
        end
    end
    PolaroidInput.claim(s,'book');RequestAnimDict(dict);hint(s)
    local animDeadline=GetGameTimer()+6000
    while book==s and not HasAnimDictLoaded(dict) and GetGameTimer()<animDeadline do Wait(0) end
    if book~=s then return end
    if not HasAnimDictLoaded(dict) then close(true);PolaroidNotice(PolaroidText('holding_animation_timed_out_reopen_the_album'));return end
    playHold(s)
    local url='https://cfx-nui-'..GetCurrentResourceName()..'/dui/album.html?book='..token
    local handle=pool.acquire('live','album:'..token,url,WIDTH,HEIGHT)
    if book~=s then if handle then pool.release(handle,true) end;return end
    if not handle then close(true);PolaroidNotice(PolaroidText('the_pages_could_not_be_displayed'));return end
    s.handle=handle;PolaroidLCD.sound('bookCover','classic')
    local deadline=GetGameTimer()+6000
    CreateThread(function()
        while book==s do
            local it=exports.ox_inventory:GetPlayerItems()[slot]
            if PlayerPedId()~=ped or IsEntityDead(ped) or IsPedInAnyVehicle(ped,false) or not it or it.metadata.container~=s.key then close(true);return end
            if (not s.ready or not s.origin or not HasAnimDictLoaded(dict)) and GetGameTimer()>deadline then close(true);PolaroidNotice(PolaroidText('page_loading_timed_out_reopen_the_album'));return end
            playHold(s)
            if s.origin then TaskLookAtCoord(ped,s.origin.x,s.origin.y,s.origin.z,850,0,2) end
            Wait(300)
        end
    end)
end
local function current(d)return book and tonumber(d.token)==book.token and book end
RegisterNetEvent('olu:book:read',function(slot) if source==65535 then open(slot) end end)
RegisterNUICallback('bookHello',function(d,cb)local s=current(d);if s then s.ready=true end;cb(s and s.data or false) end)
RegisterNUICallback('bookWrite',function(d,cb)
    local s=current(d)
    if s and s.cursor and type(d.value)=='string' then
        s.write=d.write;cursor(s,false);PolaroidInput.claim(s,'bookText')
        SendNUIMessage({type='bookTyping',token=s.token,write=d.write,value=d.value,limit=d.limit,start=d.start,['end']=d['end']});hint(s)
    end
    cb(true)
end)
RegisterNUICallback('bookTextInput',function(d,cb)
    local s=current(d)
    if s and s.write and d.write==s.write then input(s,d) end
    cb(true)
end)
RegisterNUICallback('bookSound',function(d,cb)
    local s=current(d)
    if s and (d.cue=='bookCover' or d.cue=='page') then
        PolaroidLCD.sound(d.cue,'classic')
    end
    cb(true)
end)
RegisterNUICallback('bookExit',function(d,cb)local s=current(d);cb(true);if s and not s.saving then close(false) end end)
RegisterNUICallback('bookCoverStart',function(d,cb)
    local s=current(d)
    if not s or not s.handle or s.coverTurn then cb(false);return end
    s.coverTurn={toOpen=d.open==true};playHold(s)
    cb(true)
end)
RegisterNUICallback('bookTurn',function(d,cb)
    local s=current(d)
    if s then s.coverTurn=nil end
    if s and (s.opened==true)~=(d.open==true) then s.opened=d.open==true;TriggerServerEvent('olu:book:pose',s.key,s.opened) end
    if s then playHold(s) end
    cb(true)
end)
RegisterNUICallback('bookImages',function(d,cb)
    local s=current(d);if not s then cb({});return end
    local ok,result=pcall(lib.callback.await,'olu:book:images',false,s.key,d.ids,d.full==true)
    cb(ok and s==book and result or {})
end)
RegisterNUICallback('bookEdit',function(d,cb)
    local s=current(d);if not s or s.saving then cb({ok=false});return end
    s.saving=true;local ok,result=pcall(lib.callback.await,'olu:book:edit',false,s.key,d);s.saving=false
    if s==book and ok and result and result.ok then
        s.data=result.data;s.binding=result.data.binding
        PolaroidLCD.sound((d.action=='paste' or d.action=='layout') and 'pressPaper' or d.action=='take' and 'pull' or 'selector','classic')
    end
    cb(s==book and ok and result or {ok=false})
end)
AddEventHandler('onClientResourceStop',function(name)
    if name~=GetCurrentResourceName() then return end
    close(true);for _,v in pairs(props) do drop(v) end
end)
