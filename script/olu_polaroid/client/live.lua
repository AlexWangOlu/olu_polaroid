-- Native fullscreen view, one screenshot per shutter. No live game frames enter CEF.
local B,P,L=PolaroidB,PolaroidDui,PolaroidLCD
local current,last,serial=nil,nil,0
AddEventHandler('olu:film:inkChanged',function(id,ink) if last and last.id==id then last.ink=ink end end)
local anim='amb@world_human_paparazzi@male@base'
function PolaroidLiveActive() return current~=nil end
-- Read-only local snapshot for a future print NUI. Nothing uploads the full image.
exports('GetLastCameraPhoto',function() if last then return PolaroidPaper.snapshot(last) end end)
local function usable(s) return current==s and s.stage=='up' and not P.stopped end
local function closeProof(s)
    s.proof=nil;s.proofId=nil
    SendNUIMessage({type='proofOff'});SendNUIMessage({type='exposing',on=false})
    if usable(s) then PolaroidFinderHint(s) end
end
local function temperature(ped,hour)
    if GetInteriorFromEntity(ped)~=0 then return 0 end
    if hour>=20 or hour<6 or IsNextWeatherType('XMAS') then return -1 end
    if hour>=11 and hour<=16 and IsNextWeatherType('EXTRASUNNY') then return 1 end
    return 0
end
local function captureData(data)
    if type(data)~='string' or #data>16*1024*1024 then return false end
    local mime=data:match('^data:image/(%a+);base64,')
    return mime=='jpeg' or mime=='png'
end
local function toggleProof(s)
    if not s or not usable(s) then return end
    if s.proof then closeProof(s);return end
    if s.review or s.reviewLoading or s.countdown or s.ticket then return end
    serial=serial+1;local id=serial;s.proofId=id;s.proof='loading'
    PolaroidHint(s,nil);SendNUIMessage({type='exposing',on=true})
    local function pending() return usable(s) and s.proofId==id and s.proof=='loading' end
    local function failed() if pending() then closeProof(s);L.notice(s,PolaroidText('proof_unavailable_open_the_proof_again')) end end
    SetTimeout(8000,failed)
    CreateThread(function()
        Wait(70);if not pending() then return end
        local ok=pcall(function()
            exports['screenshot-basic']:requestScreenshot({encoding='jpeg',quality=.84,maxWidth=1280,maxHeight=720},function(data)
                if not pending() then return end
                if not captureData(data) then failed();return end
                SendNUIMessage({type='exposing',on=false});PolaroidHint(s,'loadingProof')
                SendNUIMessage({type='proofScene',id=id,data=data,thermal=temperature(s.ped,GetClockHours())});L.display(s)
            end)
        end)
        if not ok then failed() end
    end)
end
RegisterCommand('polaroid_proof',function()if PolaroidInput.canUseBinding() then toggleProof(current) end end,false)
RegisterKeyMapping('polaroid_proof',PolaroidText('instant_camera_filter_proof'),'keyboard','L')
RegisterNUICallback('proofReady',function(d,cb)
    cb({});local s=current
    if not s or not usable(s) or s.proofId~=d.id then return end
    if not d.ok then closeProof(s);L.notice(s,PolaroidText('could_not_develop_the_test_print'));return end
    s.proof='view';SendNUIMessage({type='exposing',on=false});PolaroidFinderHint(s)
end)
local function closeReview(s)
    s.reviewLoading=nil;s.paperReady=nil;if usable(s) then PolaroidFinderHint(s) end
    if s.review then P.release(s.review);s.review=nil end
    SendNUIMessage({type='reviewMode',on=false})
end
local function sendPaper(s)
    if s.review and last then P.send(s.review,{type='paper',photo=PolaroidPaper.snapshot(last)}) end
end
RegisterNUICallback('paperReady',function(d,cb) cb({});PolaroidPaper.ready(d.surface);if d.surface=='frame' and PolaroidFrameReady then PolaroidFrameReady() end;if current and d.surface=='proof' then sendPaper(current) end end)
RegisterNUICallback('finderReady',function(_,cb) cb({});if current and current.stage~='down' then L.display(current) end end)
RegisterNUICallback('paperPainted',function(d,cb) cb({});if current and current.review and last and d.id==last.id then current.paperReady=true end end)
local function review(s)
    if not usable(s) or not last or s.review or s.reviewLoading or s.proof then return end
    local ticket={};s.reviewLoading=ticket;PolaroidHint(s,'loadingReview')
    CreateThread(function()
        local h,err=P.acquire('live','paper-review','https://cfx-nui-'..GetCurrentResourceName()..'/dui/audio.html?paper=1',800,971)
        if not usable(s) or s.reviewLoading~=ticket then if h then P.release(h,true) end;return end
        s.reviewLoading=nil;if not h then PolaroidFinderHint(s);print('[polaroid] preview: '..tostring(err));return end
        s.review=h;PolaroidHint(s,'review');sendPaper(s);SendNUIMessage({type='reviewMode',on=true})
    end)
end
local function finish(s)
    if current~=s then return end
    DestroyCam(s.cam,false);if s.clip then StopAnimTask(s.ped,anim,s.clip,3.0) end
    RemoveAnimDict(anim);PolaroidInput.release(s);current=nil
end
local function lower(immediate)
    local s=current;if not s then return end
    if s.stage~='down' then
        PolaroidInput.release(s)
        if s.clip then StopAnimTask(s.ped,anim,s.clip,2.8);s.clip=nil end
        s.stage='down';s.ticket=nil;s.tiles=nil;s.firstExposure=nil;closeReview(s);L.lower(s);LocalPlayer.state:set('polaroidFinder',false,false);s.ends=GetGameTimer()+B.blendMs;RenderScriptCams(false,not immediate,B.blendMs,true,true) end
    if immediate then RenderScriptCams(false,false,0,true,true);finish(s) end
end
local function failShot(s,t,reason)
    if current~=s or s.ticket~=t then return end
    s.ticket=nil;if s.tripod then StopCamPointing(s.cam) end;s.tripod=nil;PolaroidFinderHint(s);SendNUIMessage({type='exposing',on=false})
    print('[polaroid] '..reason);L.notice(s,reason)
end
-- Crop and encode locally before requesting a server-authorized exposure: failure costs no film.
function PolaroidShoot(s,pack)
    if not usable(s) or s.ticket or s.review or s.reviewLoading or s.proof then return end
    if PolaroidPaper.pending() then L.notice(s,PolaroidText('film_is_ejecting_wait_for_the_print'));return end
    if not PolaroidOwnsBody(s.model) then L.notice(s,PolaroidText('missing_from_inventory')..PolaroidModels[s.model].title..'。');return end
    serial=serial+1;local hour=GetClockHours();local thermal=temperature(s.ped,hour);local t={thermal=thermal,n=serial,stock=pack.stock,dial=pack.dial,model=s.model,look=s.look,frame=PolaroidModels[s.model].frame};s.ticket=t;s.tripod=s.countdown;PolaroidHint(s,nil)
    if pack.flash=='ready' and (hour<6 or hour>=19 or GetInteriorFromEntity(s.ped)~=0) then s.lit=GetGameTimer()+250 end
    L.shutter(s.model)
    SendNUIMessage({type='exposing',on=true})
    SetTimeout(18000,function() failShot(s,t,PolaroidText('shot_timed_out_before_the_camera_confirmed_ejection')) end)
    CreateThread(function()
        Wait(70);if not usable(s) or s.ticket~=t then return end
        local ok,err=pcall(function() exports['screenshot-basic']:requestScreenshot({encoding='jpeg',quality=.90,maxWidth=1920,maxHeight=1080},function(data)
            if not usable(s) or s.ticket~=t then return end
            local mime=type(data)=='string' and data:match('^data:image/(%a+);base64,')
            if not captureData(data) then failShot(s,t,PolaroidText('invalid_screenshot')..(mime or type(data))..PolaroidText('your_film_was_kept'));return end
            -- The screenshot is complete: feedback cannot leak into the photograph.
            SendNUIMessage({type='exposing',on=false});SendNUIMessage({type='tripFlash'})
            PolaroidHint(s,'processing')
            SendNUIMessage({type='preparePhoto',ticket=t.n,data=data,dial=t.dial,stock=t.stock,thermal=t.thermal,look=t.look,first=s.firstExposure,split=s.split,stash=(s.double or s.split) and not s.firstExposure,strip=s.strip,tiles=s.strip and s.tiles or nil})
        end) end);if not ok then print('[polaroid] capture export: '..tostring(err));failShot(s,t,PolaroidText('screenshot_provider_unavailable')) end
    end)
end
RegisterNUICallback('photoPrepared',function(d,cb)
    cb({});local s=current;local t=s and s.ticket
    if not s or not usable(s) or not t or t.n~=d.ticket or t.ready then return end
    if s.strip and #s.tiles<3 then
        if type(d.tile)~='string' or #d.tile>96000 or not d.tile:match('^data:image/jpeg;base64,') then failShot(s,t,PolaroidText('could_not_save_this_panel_shoot_it_again'));return end
        s.tiles[#s.tiles+1]=d.tile;s.ticket=nil;L.sound('advance',s.model)
        if s.tripod then StopCamPointing(s.cam);s.tripod=nil end
        L.display(s);PolaroidFinderHint(s);return
    end
    if d.stash and (s.double or s.split) and not s.firstExposure then
        if type(d.layer)~='string' or #d.layer>365000 or not d.layer:match('^data:image/jpeg;base64,') then failShot(s,t,PolaroidText('could_not_save_the_negative'));return end
        s.firstExposure=d.layer;s.ticket=nil;L.sound('advance',s.model)
        SendNUIMessage({type='registration',image=d.layer,split=s.split});L.display(s);PolaroidFinderHint(s);return
    end
    if type(d.image)~='string' or #d.image>365000 or type(d.thumb)~='string' or #d.thumb>24600 then failShot(s,t,PolaroidText('processing_failed_your_film_was_kept'));return end
    t.image,t.thumb,t.ready=d.image,d.thumb,true;TriggerServerEvent('olu:film:request',t.n,t.thermal,t.model,t.look)
end)
RegisterNetEvent('olu:camera:tripRejected',function(nonce,reason)
    local s=current;if source==65535 and s and s.ticket and s.ticket.n==nonce then failShot(s,s.ticket,reason or PolaroidText('the_server_declined_this_shot')) end
end)
RegisterNetEvent('olu:film:upload',function(nonce)
    local t=current and current.ticket;if source==65535 and t and t.ready and nonce==t.n then TriggerLatentServerEvent('olu:film:commit',180000,t.n,t.image,t.thumb) end
end)
RegisterNetEvent('olu:camera:tripOK',function(id,nonce,duration)
    local s=current;local t=s and s.ticket;if source~=65535 or not t or not t.ready or nonce~=t.n then return end
    s.ticket=nil;last={model=t.model,look=t.look,id=id,image=t.image,frameId=t.frame,stock=t.stock,ev=t.dial,ageMs=0,durationMs=duration,received=GetGameTimer()};PolaroidPaper.slot(last,false)
    SetTimeout(150,function() if usable(s) then lower(false) end end)
end)
local function aim(s,dt)
    local dx,dy=PolaroidInput.motion(s)
    if not s.review and not s.reviewLoading and not s.ticket and not s.proof then
        s.yaw=s.yaw-dx;s.pitch=math.max(-75,math.min(75,s.pitch-dy))
    end
    SetEntityHeading(s.ped,s.yaw);local head=GetPedBoneCoords(s.ped,31086,0.0,0.0,0.0);local z=math.rad(s.yaw)
    SetCamCoord(s.cam,head.x-.15*math.sin(z),head.y+.15*math.cos(z),head.z+.052)
    SetCamRot(s.cam,s.pitch+(s.lit and math.max(0,s.lit-GetGameTimer())/250*.6 or 0)+B.breathDegrees*math.sin(GetGameTimer()*.00175),0.0,s.yaw,2)
end
local function guardFinder(s,fn)
    local ok,err=xpcall(fn,debug.traceback)
    if ok then return true end
    if current==s then lower(true) end
    print('[polaroid] finder stopped: '..tostring(err))
    return false
end
local function raise()
    local ped=PlayerPedId();if current or (PolaroidInput.busy() and not PolaroidPaper.active()) or IsEntityDead(ped) or IsPedInAnyVehicle(ped,false) then return end
    if PolaroidPaper.pending() then return end
    local model=PolaroidOwnedModel();if not model then PolaroidNotice(PolaroidText('you_need_an_instant_camera_in_your_inventory'));return end
    PolaroidPaper.stow();PolaroidClearBench();PolaroidClearObserverPreview();local r=GetFinalRenderedCamRot(2)
    local cam=CreateCam('DEFAULT_SCRIPTED_CAMERA',false);if cam==0 then return end
    local s={model=model,look=PolaroidLook(model),canReview=last~=nil,cam=cam,ped=ped,yaw=r.z,pitch=r.x,stage='raising',ends=GetGameTimer()+B.blendMs};current=s
    if not guardFinder(s,function()
        PolaroidInput.claim(s,'finder')
        RequestAnimDict(anim);SetCamFov(cam,PolaroidModels[model].fov+0.0);SetCamNearClip(cam,.035);aim(s,0);SetCamActive(cam,true);RenderScriptCams(true,true,B.blendMs,true,true);LocalPlayer.state:set('polaroidFinder',true,false);L.raise(s)
    end) then return end
    local function run()
        while current==s do
            if PlayerPedId()~=ped or IsEntityDead(ped) or IsPedInAnyVehicle(ped,false) then lower(true);break end
            if s.stage=='down' then if GetGameTimer()>=s.ends then finish(s);break end
            else
                if s.stage=='raising' and GetGameTimer()>=s.ends then s.stage='up';PolaroidFinderHint(s) end
                local clip='base'
                if s.clip~=clip and HasAnimDictLoaded(anim) then
                    TaskPlayAnim(ped,anim,clip,5.0,-4.0,-1,49,0,false,false,false);s.clip=clip
                end
                for _,c in ipairs({1,2,24,25,37}) do DisableControlAction(0,c,true) end
                HideHudAndRadarThisFrame();if not s.countdown and not s.tripod then SetEntityLocallyInvisible(ped);aim(s,GetFrameTime()) end;if s.lit and GetGameTimer()<s.lit then local light=GetCamCoord(cam);DrawLightWithRange(light.x,light.y,light.z,255,242,220,9.0,14.0) end
                if PolaroidInput.pressed(s,'back') then if s.proof then closeProof(s) elseif s.review or s.reviewLoading then closeReview(s) else lower(false) end
                elseif PolaroidInput.pressed(s,'review') then if s.review then closeReview(s) elseif not s.ticket and not s.countdown then review(s) end
                elseif s.review and PolaroidInput.pressed(s,'shutter') then closeReview(s)
                else L.tick(s,GetFrameTime()) end
                if s.review then
                    DrawRect(.5,.5,1.0,1.0,13,15,14,205);local txd,txn=P.texture(s.review);local a=GetAspectRatio(false);local h=math.min(.84,.90*a*971.2/800)
                    if txd and s.paperReady then DrawSprite(txd,txn,.5,.485,h*800/971.2/a,h,0.0,255,255,255,255) end
                end
            end;Wait(0)
        end
    end
    CreateThread(function() guardFinder(s,run) end)
end
RegisterCommand('polaroid_b',function(_,args)
    local a=args[1];if a=='up' then raise() elseif a=='down' then lower(true) elseif a=='audit' then P.audit('fullscreen') elseif a=='review' and current and not current.ticket then if current.review then closeReview(current) else review(current) end elseif not a and PolaroidInput.canUseBinding() then if current then lower(false) else raise() end end
end,false)
RegisterKeyMapping('polaroid_b',PolaroidText('instant_camera_raise_lower'),'keyboard','')
exports('IsHoldingCamera',PolaroidLiveActive)
exports('TakePhoto',function() if current and usable(current) then ExecuteCommand('polaroid_c trip') end end)
local function stop(r) if r==GetCurrentResourceName() or r=='screencapture' or r=='screenshot-basic' then lower(true) end end
AddEventHandler('onResourceStop',stop);AddEventHandler('onClientResourceStop',stop)
