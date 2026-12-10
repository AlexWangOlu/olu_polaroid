-- Phase C local controls and physical LCD. The server owns the pack and accepts the shutter.
local P,A=PolaroidDui,PolaroidA
local L={}; PolaroidLCD=L
local active,pack=nil,{stock='600C',remaining=8,dial=0,low=false,flash='ready'}
local function display(s)
    if not s then return end
    s.low=pack.low or s.lowTest or false
    SendNUIMessage({type='finder',state={model=s.model,look=s.look,lookName=PolaroidLooks[s.look],tele=s.tele,double=s.double,split=s.split,layer=s.firstExposure~=nil,timer=s.timer,seconds=s.seconds,tile=s.strip and (#s.tiles+1) or nil,stock=pack.stock,remaining=pack.remaining,dial=pack.dial,flash=pack.flash,low=s.low,near=s.near or false}})
end
L.display=display
local audioReady=false
RegisterNUICallback('cameraAudio',function(d,cb) audioReady=d.ready==true;cb({}) end)
function L.sound(sound,model)
    SendNUIMessage({type='filmSound',sound=sound,model=model})
end
function L.shutter(model)
    if audioReady then L.sound('shutter',model)
    else PlaySoundFrontend(-1,'Camera_Shoot','Phone_SoundSet_Default',true) end
end
function L.raise(s) active=s; display(s);PolaroidFinderHint(s);TriggerServerEvent('olu:camera:wear',true,s.model) end
function L.lower(s) if active==s then active=nil;PolaroidHint(s,nil);SendNUIMessage({type='finderOff'});TriggerServerEvent('olu:camera:wear',false) end end
function L.glow(body,low)
    local p=GetOffsetFromEntityInWorldCoords(body,0.0,.05,.047)
    DrawLightWithRange(p.x,p.y,p.z,157,184,150,.28,low and .023 or .056)
end
function L.click(body)
    local d=GetEntityCoords(body)-GetFinalRenderedCamCoord();local r=GetFinalRenderedCamRot(2);local z,x=math.rad(r.z),math.rad(r.x)
    local f=-d.x*math.sin(z)+d.y*math.cos(z)
    SendNUIMessage({type='ratchet',x=d.x*math.cos(z)+d.y*math.sin(z),y=f*math.cos(x)+d.z*math.sin(x),z=d.z*math.cos(x)-f*math.sin(x)})
end
function L.wheel(s,target,dt)
    local goal=target*4.5;local a=s.angle or 0;if a==goal then return end
    local step=dt*48;s.angle=a+math.max(-step,math.min(step,goal-a));local p=A.parts[2]
    AttachEntityToEntity(s.objs[3],s.body,-1,p[2],p[3],p[4],0.0,s.angle,0.0,false,false,false,false,2,true)
end
RegisterNetEvent('olu:camera:self',function(snapshot)
    if source~=65535 then return end
    if active and pack.dial~=snapshot.dial then L.click(active.ped) end
    pack=snapshot;display(active)
end)
RegisterNUICallback('lcdReady',function(d,cb) cb({});if d.slot==0 then display(active) elseif PolaroidObserverReady then PolaroidObserverReady(d.slot) end end)
function L.notice(s,message)
    local now=GetGameTimer()
    if s.noticeText==message and now<(s.noticeUntil or 0) then return end
    s.noticeText=message;s.noticeUntil=now+1400
    PolaroidNotice(message)
end
local function input(a)
    local s=active;if not s or s.stage~='up' or s.review or s.reviewLoading then return end
    if s.proof and (s.proof~='view' or a~='look') then return end
    if a=='plus' or a=='minus' then
        local goal=math.max(-2,math.min(2,pack.dial+(a=='plus' and 1 or -1)));if goal~=pack.dial then TriggerServerEvent('olu:camera:dial',goal) end
    elseif s.ticket or s.countdown then return
    elseif a=='look' then PolaroidCycle(s);L.sound('selector',s.model);PolaroidFinderHint(s)
    elseif a=='double' then
        if s.model=='slr' then
            s.double=not s.double;s.firstExposure=nil;SendNUIMessage({type='registration',image=false})
        elseif s.model=='classic' then
            s.split=not s.split;s.firstExposure=nil;SendNUIMessage({type='registration',image=false})
        elseif s.model=='pocket' then s.strip=not s.strip;s.tiles={}
        else return end
        L.sound('selector',s.model);display(s);PolaroidFinderHint(s)
    elseif a=='feature' then
        if s.model=='slr' then s.tele=not s.tele;SetCamFov(s.cam,s.tele and 32.0 or PolaroidModels.slr.fov+0.0)
        elseif s.model=='pocket' then s.timer=not s.timer else TriggerServerEvent('olu:camera:flash') end
        L.sound('selector',s.model);display(s)
    elseif a=='trip' then
        if pack.remaining<=0 then L.notice(s,PolaroidText('out_of_film_load_a_new_pack'))
        elseif pack.flash=='charging' then L.notice(s,PolaroidText('flash_is_charging'))
        elseif s.timer then
            s.countdown=true;s.seconds=3;PolaroidFinderHint(s);L.sound('timer',s.model)
            local target=GetPedBoneCoords(s.ped,31086,0.,0.,0.);local fwd=GetEntityForwardVector(s.ped);local pos=target+fwd*2.8
            SetCamCoord(s.cam,pos.x,pos.y,pos.z+.06);PointCamAtCoord(s.cam,target.x,target.y,target.z-.20);display(s);CreateThread(function()
                for n=2,0,-1 do Wait(1000);if active~=s or s.stage~='up' then return end;s.seconds=n;if n>0 then PolaroidFinderHint(s);L.sound(n==1 and 'timerLast' or 'timer',s.model) end;display(s) end
                PolaroidShoot(s,pack);s.countdown=nil;s.seconds=nil;if not s.ticket then StopCamPointing(s.cam);PolaroidFinderHint(s) end;display(s)
            end)
        else PolaroidShoot(s,pack) end
    elseif a=='flash' then TriggerServerEvent('olu:camera:flash')
    elseif a=='lowtest' then s.lowTest=not s.lowTest;display(s) end
end
function L.tick(s,dt)
    if s.stage~='up' then return end
    if s.review or s.reviewLoading then return end
    local pressed=PolaroidInput.pressed
    if pressed(s,'up') then input('plus') elseif pressed(s,'down') then input('minus') end
    if pressed(s,'filter') then input('look') elseif pressed(s,'feature') then input('feature') end
    if pressed(s,'shutter') then input('trip') end
    local now=GetGameTimer();if s.ray then
        local done,hit=GetShapeTestResult(s.ray);if done~=1 then s.ray=nil;local near=done==2 and (hit==1 or hit==true);if s.near~=near then s.near=near;display(s) end end
    elseif now>=(s.testAt or 0) then
        local a=GetCamCoord(s.cam);local rot=GetCamRot(s.cam,2);local x,z=math.rad(rot.x),math.rad(rot.z)
        local b=a+vector3(-math.sin(z)*math.cos(x),math.cos(z)*math.cos(x),math.sin(x))*.60
        s.ray=StartShapeTestLosProbe(a.x,a.y,a.z,b.x,b.y,b.z,511,s.ped,7);s.testAt=now+175
    end
end
RegisterCommand('polaroid_sequence',function() if PolaroidInput.canUseBinding() then input('double') end end,false)
RegisterKeyMapping('polaroid_sequence',PolaroidText('instant_camera_split_four_panels_double_exposure'),'keyboard','J')
RegisterCommand('polaroid_c',function(_,args)
    local a=args[1];if a=='inspect' and not PolaroidLiveActive() then TriggerServerEvent('olu:camera:inspect') elseif a=='clear' then PolaroidClearObserverPreview() else input(a) end
end,false)
