-- Local representations: one distinct drawable/texture pair per visible photographer.
local P,A,L=PolaroidDui,PolaroidA,PolaroidLCD
local slots,byId={},{}
local function clear(s)
    if slots[s.n]~=s then return end
    slots[s.n]=nil;byId[s.id]=nil
    for i=#s.objs,1,-1 do if DoesEntityExist(s.objs[i]) then DeleteEntity(s.objs[i]) end end
    if s.h then P.send(s.h,{type='sleep'});P.release(s.h,true) end
end
function PolaroidClearObserverPreview() if byId[-1] then clear(byId[-1]) end end
function PolaroidObserverReady(n) local s=slots[n];if s and s.h then P.send(s.h,{type='lcd',state=s.state,thumb=s.thumb}) end end
local function mount(s)
    CreateThread(function()
        local models={};local ok,err=pcall(function()
            local start=GetGameTimer();local function check() assert(slots[s.n]==s,'cancelled');assert(GetGameTimer()-start<A.loadTimeout,'stream timeout') end
            local function load(name)
                local m=joaat(name);assert(IsModelInCdimage(m),'missing '..name);RequestModel(m);models[#models+1]=m
                while not HasModelLoaded(m) do Wait(10);check() end;return m
            end
            local m=PolaroidModels[s.state.model or 'classic'] or PolaroidModels.classic;local classic=m.body=='cam_body';load(classic and 'olu_cam_obs'..s.n or m.body);if classic then for _,p in ipairs(A.parts) do load(p[1]) end end
            local ped
            if s.id~=-1 then repeat local i=GetPlayerFromServerId(s.id);ped=i~=-1 and GetPlayerPed(i) or 0;if ped==0 then Wait(50);check() end until ped~=0;s.ped=ped end
            if classic then
            local h,msg=P.acquire('status','observer:'..s.n,'https://cfx-nui-'..GetCurrentResourceName()..'/dui/screen.html?slot='..s.n);assert(h,msg)
            if slots[s.n]~=s then P.release(h);return end;s.h=h
            local prefix='obs'..s.n..'_polaroid_screen_';assert(P.bind(h,{txd='olu_observers',diffuse=prefix..'d',emissive=prefix..'e'})) end
            local pos=ped and GetEntityCoords(ped) or GetFinalRenderedCamCoord();local rot=GetFinalRenderedCamRot(2)
            if not ped then local y,x=math.rad(rot.z),math.rad(rot.x);pos=pos+vector3(-math.sin(y)*math.cos(x),math.cos(y)*math.cos(x),math.sin(x))*.34-vector3(0,0,.047) end
            for i,m in ipairs(models) do
                local o=CreateObjectNoOffset(m,pos.x,pos.y,pos.z,false,false,false);assert(o~=0,'spawn failed');s.objs[i]=o;SetEntityCollision(o,false,false)
                if i==1 then s.body=o;if ped then AttachEntityToEntity(o,ped,GetPedBoneIndex(ped,57005),.033,-.006,-.020,-85.0,8.0,80.0,false,false,false,true,2,true) else SetEntityRotation(o,-rot.x,0.0,rot.z+180.0,2,true);FreezeEntityPosition(o,true) end
                else local p=A.parts[i-1];AttachEntityToEntity(o,s.body,-1,p[2],p[3],p[4],0.0,0.0,0.0,false,false,false,false,2,true) end
            end
            PolaroidObserverReady(s.n);print(('[polaroid:C] observer=%d slot=%d thumbnailBytes=%d'):format(s.id,s.n,#s.thumb))
        end)
        for _,m in ipairs(models) do SetModelAsNoLongerNeeded(m) end
        if not ok and slots[s.n]==s then print('[polaroid:C] '..tostring(err));if s.id~=-1 and not s.h and not s.body then SetTimeout(2500,function() if slots[s.n]==s then mount(s) end end) else clear(s) end end
    end)
end
local function observe(id,state,thumb)
    local s=byId[id];if s and s.state.model~=state.model then clear(s);s=nil end;if s then
        if s.body and state.dial~=s.state.dial then L.click(s.body) end;s.state=state;if type(thumb)=='string' then s.thumb=thumb end;PolaroidObserverReady(s.n);return
    end
    local n;for i=1,3 do if not slots[i] then n=i;break end end
    if not n and id~=-1 and byId[-1] then n=byId[-1].n;PolaroidClearObserverPreview() end
    if not n then return end;s={id=id,n=n,objs={},state=state,thumb=type(thumb)=='string' and thumb or ''};slots[n]=s;byId[id]=s;mount(s)
end
RegisterNetEvent('olu:camera:observe',function(id,state,thumb) if source==65535 then observe(id,state,thumb) end end)
RegisterNetEvent('olu:camera:inspectSelf',function(state,thumb) if source==65535 and not PolaroidLiveActive() then PolaroidClearObserverPreview();observe(-1,state,thumb) end end)
RegisterNetEvent('olu:camera:leave',function(id) if source==65535 and byId[id] then clear(byId[id]) end end)
CreateThread(function() while not P.stopped do
    for _,s in pairs(slots) do if s.body then
        if s.ped and (not DoesEntityExist(s.ped) or GetPlayerPed(GetPlayerFromServerId(s.id))~=s.ped) then local id,state,thumb=s.id,s.state,s.thumb;clear(s);observe(id,state,thumb)
        elseif s.objs[4] then L.glow(s.body,s.state.low);L.wheel(s,s.state.dial,GetFrameTime()) end
    end end;Wait(next(slots) and 0 or 250)
end end)
local function stop(r) if r==GetCurrentResourceName() then for i=1,3 do if slots[i] then clear(slots[i]) end end end end
AddEventHandler('onClientResourceStop',stop);AddEventHandler('onResourceStop',stop)
