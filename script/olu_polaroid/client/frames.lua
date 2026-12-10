local paper,pool=PolaroidPaper,PolaroidDui
local model=joaat('olu_table_frame')
local frames,preview,editor={},nil,nil
local atlasName='olu_frame_boards'
local atlas,slots,job= nil,{},0
local function releaseBoard(f)
    if f.surface then f.surface.owner=nil;f.surface=nil end
end
local function claimBoard(f)
    local slot
    for _,v in ipairs(slots) do
        if not v.owner and v.frame==f.id and v.revision==f.revision then slot=v;break end
        if not v.owner and (not slot or v.used<slot.used) then slot=v end
    end
    if (not slot or slot.frame~=f.id or slot.revision~=f.revision) and #slots<3 then
        atlas=atlas or CreateRuntimeTxd(atlasName)
        local name='board'..(#slots+1)
        slot={name=name,texture=CreateRuntimeTexture(atlas,name,512,576)}
        slots[#slots+1]=slot
    end
    if slot then slot.owner=f;slot.used=GetGameTimer();f.surface=slot end
    return slot
end
local function leaveEditor(immediate)
    local e=editor
    if not e then return end
    editor=nil
    SendNUIMessage({type='frameClose'})
    PolaroidInput.release(e)
    RenderScriptCams(false,not immediate,320,true,true)
    DestroyCam(e.cam,false)
end
local function notify(msg) PolaroidNotice(msg) end
local function objectAt(pos,heading)
    local o=CreateObjectNoOffset(model,pos.x,pos.y,pos.z,false,false,false)
    if o==0 then return end
    SetEntityHeading(o,heading);FreezeEntityPosition(o,true);SetEntityCollision(o,false,false)
    return o
end
local function erase(o) if o and DoesEntityExist(o) then DeleteEntity(o) end end
local function clearFrame(f)
    if editor and editor.frame==f then leaveEditor(false) end
    releaseBoard(f)
    erase(f.obj);f.obj=nil
end
local function refresh() TriggerServerEvent('olu:frame:list') end
local queued=false
RegisterNetEvent('olu:frame:refresh',function()
    if source~=65535 or queued then return end
    queued=true
    SetTimeout(400,function() queued=false;refresh() end)
end)
RegisterNetEvent('olu:frame:paperSound',function() if source==65535 then PolaroidLCD.sound('pull','classic') end end)
RegisterNetEvent('olu:frame:list',function(rows)
    if source~=65535 then return end
    local seen={}
    for _,r in ipairs(rows) do
        seen[r.id]=true
        local f=frames[r.id]
        if not f then f={};frames[r.id]=f end
        local pos=vector3(r.x,r.y,r.z)
        if f.obj and (f.h~=r.h or f.pos~=pos) then
            if editor and editor.frame==f then leaveEditor(false) end
            f.corners=nil;SetEntityCoordsNoOffset(f.obj,r.x,r.y,r.z,false,false,false);SetEntityHeading(f.obj,r.h)
        end
        if f.revision~=r.revision then f.retry=0;f.ticket=nil end
        f.id,f.pos,f.h,f.photo,f.mine,f.revision=r.id,pos,r.h,r.photo,r.mine,r.revision
    end
    for id,f in pairs(frames) do if not seen[id] then clearFrame(f);frames[id]=nil end end
end)
RegisterNUICallback('frameBaked',function(d,cb)
    cb(true)
    local f=frames[d.id]
    if not f or not f.surface or f.ticket~=d.ticket or f.revision~=d.revision then return end
    f.ticket=nil
    if type(d.png)~='string' or #d.png>1800000 or not d.png:match('^data:image/png;base64,') then return end
    local slot=f.surface
    if SetRuntimeTextureImage(slot.texture,d.png) then slot.frame=f.id;slot.revision=f.revision end
end)
local function loadBoard(f)
    local slot=f.surface or claimBoard(f)
    if not slot or (slot.frame==f.id and slot.revision==f.revision) then return end
    job=job+1;local ticket,revision=job,f.revision;f.ticket=ticket;f.retry=GetGameTimer()+8000
    CreateThread(function()
        local ok,data=pcall(lib.callback.await,'olu:frame:board',false,f.id)
        if f.ticket~=ticket or f.surface~=slot or f.revision~=revision then return end
        if not ok or not data or data.visualVersion~=revision then f.ticket=nil;f.retry=GetGameTimer()+1200;return end
        SendNUIMessage({type='bakeFrame',id=f.id,revision=revision,ticket=ticket,cards=data.mounted})
    end)
end
local function boardPoint(obj,x,z)
    return GetOffsetFromEntityInWorldCoords(obj,x,.021+z*(.065/.300),.158+z)
end
local function drawPrint(f)
    local tx,tn=atlasName,f.surface.name
    -- Keep the print just forward of the sloping mat, including at grazing camera angles.
    local function corner(x,z)return boardPoint(f.obj,x,z) end
    if not f.corners then f.corners={corner(-.128,.144),corner(.128,.144),corner(.128,-.144),corner(-.128,-.144)} end
    local a,b,c,d=table.unpack(f.corners)
    local function tri(p,q,r,u,v,w,x,y,z)
        DrawSpritePoly(p.x,p.y,p.z,q.x,q.y,q.z,r.x,r.y,r.z,255,255,255,255,tx,tn,u,v,1.,w,x,1.,y,z,1.)
    end
    -- The native reads UVW as floats. Integer 1 samples effectively zero.
    tri(a,b,c,0.0,0.0,1.0,0.0,1.0,1.0)
    tri(a,c,d,0.0,0.0,1.0,1.0,0.0,1.0)
    tri(a,c,b,0.0,0.0,1.0,1.0,1.0,0.0)
    tri(a,d,c,0.0,0.0,0.0,1.0,1.0,1.0)
end
local function place(slot,id)
    if preview or editor or PolaroidLiveActive() or paper.pending() or (PolaroidInput.busy() and not paper.active()) then notify(PolaroidText('finish_shooting_or_wait_for_the_print_to_eject'));return end
    paper.stow()
    if LocalPlayer.state.invOpen then exports.ox_inventory:closeInventory() end
    local ped=PlayerPedId()
    if IsPedInAnyVehicle(ped,false) or IsEntityDead(ped) then return end
    local f=id and frames[id]
    local s={heading=f and f.h or GetEntityHeading(ped),slot=slot,id=id};preview=s;PolaroidInput.claim(s,'place')
    if f and f.obj then SetEntityVisible(f.obj,false,false) end
    CreateThread(function()
        local deadline=GetGameTimer()+4500;RequestModel(model)
        while preview==s and not HasModelLoaded(model) and GetGameTimer()<deadline do Wait(20) end
        if preview==s and HasModelLoaded(model) then s.obj=objectAt(GetEntityCoords(ped),s.heading) end
        if not s.obj then notify(PolaroidText('frame_model_failed_to_load')) else
            SetEntityAlpha(s.obj,160,false);SetEntityVisible(s.obj,false,false)
            local ray
            while preview==s and not pool.stopped and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped,false) and not PolaroidLiveActive() do
                for _,k in ipairs({24,25,37}) do DisableControlAction(0,k,true) end
                if not ray then
                    local eye=GetFinalRenderedCamCoord();local rot=GetFinalRenderedCamRot(2)
                    local pitch,yaw=math.rad(rot.x),math.rad(rot.z)
                    local target=eye+vector3(-math.sin(yaw)*math.cos(pitch),math.cos(yaw)*math.cos(pitch),math.sin(pitch))*6
                    ray=StartShapeTestLosProbe(eye.x,eye.y,eye.z,target.x,target.y,target.z,17,ped,7)
                end
                local status,hit,pos,n,entity=GetShapeTestResult(ray)
                if status~=1 then
                    ray=nil;s.pos=nil
                    if status==2 and (hit==1 or hit==true) and n.z>.96 and #(pos-GetEntityCoords(ped))<2.75 and
                        (not entity or entity==0 or GetEntitySpeed(entity)<.03) then
                        s.pos=pos;SetEntityCoordsNoOffset(s.obj,pos.x,pos.y,pos.z,false,false,false)
                    end
                    SetEntityVisible(s.obj,s.pos~=nil,false)
                end
                if PolaroidInput.pressed(s,'down') then s.heading=(s.heading-10)%360 end
                if PolaroidInput.pressed(s,'up') then s.heading=(s.heading+10)%360 end
                SetEntityHeading(s.obj,s.heading)
                PolaroidHint(s,s.pos and 'place' or 'aim')
                if PolaroidInput.pressed(s,'back') then break end
                if s.pos and PolaroidInput.pressed(s,'use') then
                    local ok,msg=lib.callback.await('olu:frame:place',false,slot,id,s.pos.x,s.pos.y,s.pos.z,s.heading)
                    if ok then PolaroidLCD.sound('selector','classic');refresh() else notify(msg or PolaroidText('position_could_not_be_saved')) end
                    break
                end
                Wait(0)
            end
        end
        erase(s.obj);PolaroidInput.release(s);PolaroidHint(s,nil);preview=nil
        if f and f.obj then SetEntityVisible(f.obj,true,false) end
    end)
end
exports('useFrame',function(data,slot)
    local n=type(slot)=='table' and slot.slot or slot or data.slot
    if type(n)=='number' then place(n,nil) end
end)
RegisterCommand('polaroid_frame',function()
    local it=exports.ox_inventory:GetSlotWithItem('polaroid_frame')
    if it then place(it.slot,nil) else notify(PolaroidText('you_need_a_standing_frame_in_your_inventory')) end
end,false)
local function onScreen(obj,x,z)
    local p=boardPoint(obj,x,z)
    local visible,u,v=GetScreenCoordFromWorldCoord(p.x,p.y,p.z)
    if visible then return {x=u,y=v} end
end
local function openEditor(f)
    if editor or preview or not f.obj or PolaroidLiveActive() or paper.pending() then return end
    paper.stow()
    -- Compose the board above the film tray, leaving its lower edge reachable.
    local focus=GetOffsetFromEntityInWorldCoords(f.obj,0.,.030,.120)
    local eye=GetOffsetFromEntityInWorldCoords(f.obj,0.,-.59,.278)
    local cam=CreateCam('DEFAULT_SCRIPTED_CAMERA',true)
    if cam==0 then return end
    local e={frame=f,cam=cam,worldVersion=f.revision};editor=e;PolaroidInput.claim(e,'editor')
    SetCamCoord(cam,eye.x,eye.y,eye.z);PointCamAtCoord(cam,focus.x,focus.y,focus.z)
    SetCamFov(cam,41.);SetCamNearClip(cam,.025)
    RenderScriptCams(true,true,450,true,true)
    CreateThread(function()
        local ok,data=pcall(lib.callback.await,'olu:frame:cards',false,f.id)
        if editor~=e then return end
        if not ok or not data then leaveEditor(false);notify(PolaroidText('cannot_open_the_frame_right_now'));return end
        Wait(480)
        if editor~=e then return end
        local left,right=onScreen(f.obj,-.128,0),onScreen(f.obj,.128,0)
        local top,bottom=onScreen(f.obj,0,.144),onScreen(f.obj,0,-.144)
        if not (left and right and top and bottom) then leaveEditor(false);return end
        e.revision=data.revision
        e.rect={left=left.x,right=right.x,top=top.y,bottom=bottom.y}
        SendNUIMessage({type='frameOpen',data=data,rect=e.rect})
        PolaroidLCD.sound('page','classic')
    end)
end
local function syncVisitor(e,now)
    local wanted=e.frame.revision
    if e.frame.mine or not e.rect or e.worldVersion==wanted or e.updating or now<(e.nextUpdate or 0) then return end
    e.updating=true
    CreateThread(function()
        local ok,data=pcall(lib.callback.await,'olu:frame:cards',false,e.frame.id)
        e.updating=false;e.nextUpdate=GetGameTimer()+600
        if editor==e and e.frame.revision==wanted and ok and data then
            e.worldVersion=wanted;e.revision=data.revision
            SendNUIMessage({type='frameOpen',data=data,rect=e.rect})
        end
    end)
end
RegisterNUICallback('frameDetail',function(d,cb)
    local e=editor
    if not e then cb(false);return end
    local ok,ph=pcall(lib.callback.await,'olu:frame:detail',false,e.frame.id,d.id)
    cb(ok and editor==e and ph or false)
end)
RegisterNUICallback('frameExit',function(_,cb)
    if editor and not editor.saving then leaveEditor(false) end
    cb(true)
end)
RegisterNUICallback('frameSave',function(d,cb)
    local e=editor
    if not e or e.saving or not e.frame.mine then cb({ok=false});return end
    e.saving=true
    local called,ok,msg,slot=pcall(lib.callback.await,'olu:frame:mount',false,e.frame.id,e.revision,d.id,d.slot or 0,d.pose or {},d.take==true)
    e.saving=false
    cb({ok=called and ok==true,slot=slot,message=not ok and msg or nil})
    if editor==e and called and ok then
        e.revision=msg;PolaroidLCD.sound(d.take and 'pull' or 'pressPaper','classic');refresh()
    end
end)
local hintOwner,focused={},nil
local function available(ped)
    return not editor and not preview and not PolaroidInput.busy() and not PolaroidLiveActive() and not paper.active()
        and not LocalPlayer.state.invOpen and not IsNuiFocused() and not IsPauseMenuActive()
        and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped,false)
end
local function focusScore(f,ped,pos)
    if not f.obj or not (f.mine or f.photo) or #(pos-f.pos)>1.8 then return end
    local center=onScreen(f.obj,0,0)
    if not center then return end
    local dx=(center.x-.5)*GetAspectRatio(false)
    local dy=center.y-.5
    local radius=dx*dx+dy*dy
    if radius<=.32*.32 and HasEntityClearLosToEntity(ped,f.obj,17) then return radius end
end
lib.addKeybind({
    name='polaroid_frame_interact',description=PolaroidText('instant_camera_interact_with_frame'),defaultKey='E',
    onPressed=function()
        local f=focused
        if not f then return end
        local ped=PlayerPedId()
        if frames[f.id]==f and available(ped) and focusScore(f,ped,GetEntityCoords(ped)) then
            focused=nil;PolaroidHint(hintOwner,nil);openEditor(f)
        end
    end
})
local function updateFocus(sorted,ped,pos)
    local best,score
    if sorted[1] and sorted[1].distance<=1.8 and available(ped) then
        for _,f in ipairs(sorted) do
            if f.distance>1.8 then break end
            local candidate=focusScore(f,ped,pos)
            if candidate and (not score or candidate<score) then best,score=f,candidate end
        end
    end
    focused=best
    if best then
        PolaroidHint(hintOwner,best.mine and 'frameOwner' or 'frameGuest')
    else PolaroidHint(hintOwner,nil) end
end
RegisterNUICallback('frameManage',function(d,cb)
    local e=editor
    if not e or e.saving or not e.frame.mine then cb({ok=false});return end
    if d.action=='move' then
        leaveEditor(false);place(nil,e.frame.id);cb({ok=true});return
    end
    if d.action~='pack' then cb({ok=false});return end
    e.saving=true
    local called,ok,msg=pcall(lib.callback.await,'olu:frame:pack',false,e.frame.id)
    e.saving=false
    if called and ok then
        if editor==e then leaveEditor(false) end
        refresh()
    end
    cb({ok=called and ok==true,message=msg})
end)
CreateThread(function()
    local nextImage,nextScan=0,0
    local sorted={}
    while not pool.stopped do
        local now=GetGameTimer()
        if now>=nextScan then
            nextScan=now+200;sorted={}
            local ped=PlayerPedId();local pos=GetEntityCoords(ped)
            for _,f in pairs(frames) do
                f.distance=#(pos-f.pos)
                if f.distance<16 then
                    sorted[#sorted+1]=f
                else clearFrame(f);f.wanted=false end
            end
            table.sort(sorted,function(a,b)return a.distance<b.distance end)
            updateFocus(sorted,ped,pos)
        end
        local count,drawn=0,false
        for _,f in ipairs(sorted) do
            if frames[f.id]~=f then goto nextFrame end
            if not f.obj then RequestModel(model);if HasModelLoaded(model) then f.obj=objectAt(f.pos,f.h) end end
            f.wanted=f.photo~=nil and f.obj and IsEntityOnScreen(f.obj) and count<3
            if f.wanted then count=count+1 end
            if not f.wanted and f.surface then f.ticket=nil;f.retry=0;releaseBoard(f) end
            if f.wanted and (not f.surface or f.surface.frame~=f.id or f.surface.revision~=f.revision) and now>=nextImage and now>=(f.retry or 0) then
                nextImage=now+200;loadBoard(f)
            end
            if f.wanted and f.surface and f.surface.frame==f.id and f.surface.revision==f.revision and not (preview and preview.id==f.id) and not (editor and editor.frame==f and editor.revision~=nil) then drawPrint(f);drawn=true end
            ::nextFrame::
        end
        if editor then
            syncVisitor(editor,now)
            local ped=PlayerPedId()
            SetEntityLocallyInvisible(ped);HideHudAndRadarThisFrame()
            DisableControlAction(0,24,true);DisableControlAction(0,25,true)
            DisableControlAction(0,30,true);DisableControlAction(0,31,true)
            if editor.frame.distance>2.6 or IsEntityDead(ped) or IsPedInAnyVehicle(ped,false) then leaveEditor(false) end
        end
        Wait((drawn or editor or preview) and 0 or (#sorted>0 and 100 or 400))
    end
end)
AddEventHandler('onClientResourceStop',function(name)
    if name~=GetCurrentResourceName() then return end
    PolaroidHint(hintOwner,nil)
    if preview then erase(preview.obj);PolaroidInput.release(preview);PolaroidHint(preview,nil);preview=nil end
    for _,f in pairs(frames) do clearFrame(f) end
    leaveEditor(true);SetModelAsNoLongerNeeded(model)
end)
