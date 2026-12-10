-- Explicit local acceptance commands only: nothing spawns automatically, no network or player camera changes.
local C,P=PolaroidA,PolaroidDui
local objects, held, ticket, busy = {},nil,0,false
local pending = {}
local function dark()
    ticket=ticket+1; busy=false
    if held then P.release(held,true); held=nil end
end
local function removeObjects(list)
    for i=#list,1,-1 do local o=list[i]; if DoesEntityExist(o) then DeleteEntity(o) end end
end
local function clear()
    dark(); removeObjects(objects); objects={}
end
local function begin()
    if busy or held or P.stopped or (PolaroidLiveActive and PolaroidLiveActive()) then return end
    busy=true; ticket=ticket+1; local id=ticket
    CreateThread(function()
        local requested,staged={},{}; local h
        pending[id] = {requested=requested, staged=staged}
        local ok,err=pcall(function()
            if not DoesEntityExist(objects[1] or 0) then
                removeObjects(objects); objects={}
                local function load(name)
                    local m=GetHashKey(name); assert(IsModelInCdimage(m) and IsModelValid(m),'missing archetype '..name)
                    RequestModel(m); requested[#requested+1]=m; local start=GetGameTimer()
                    while not HasModelLoaded(m) do Wait(10); assert(id==ticket,'cancelled'); assert(GetGameTimer()-start<C.loadTimeout,'model timeout '..name) end
                    return m
                end
                local m=load('cam_body'); for _,p in ipairs(C.parts) do load(p[1]) end
                local cam=GetFinalRenderedCamCoord(); local rot=GetFinalRenderedCamRot(2)
                local yaw,pitch=math.rad(rot.z),math.rad(rot.x)
                local x=cam.x-math.sin(yaw)*math.cos(pitch)*C.distance
                local y=cam.y+math.cos(yaw)*math.cos(pitch)*C.distance
                local z=cam.z+math.sin(pitch)*C.distance-0.047
                local function spawn(model)
                    local o=CreateObjectNoOffset(model,x,y,z,false,false,false); assert(o~=0 and DoesEntityExist(o),'spawn failed')
                    staged[#staged+1]=o; SetEntityAsMissionEntity(o,true,true); SetEntityCollision(o,false,false);return o
                end
                local body=spawn(m);SetEntityHeading(body,rot.z+180.0);FreezeEntityPosition(body,true)
                for _,p in ipairs(C.parts) do
                    local o=spawn(GetHashKey(p[1]));AttachEntityToEntity(o,body,-1,p[2],p[3],p[4],0.0,0.0,0.0,false,false,false,false,2,true)
                end
            end
            local why; h,why=P.acquire('live','static-bench','https://cfx-nui-'..GetCurrentResourceName()..'/dui/lcd-test.png');assert(h,why)
            assert(id==ticket,'cancelled');local bound,msg=P.bind(h,C.screen);assert(bound,msg)
            if #staged>0 then objects=staged;staged={} end
            held=h;h=nil;P.audit('on')
        end)
        if h then P.release(h,true) end; removeObjects(staged)
        for _,m in ipairs(requested) do SetModelAsNoLongerNeeded(m) end
        pending[id]=nil; if id==ticket then busy=false end
        if not ok then print('[polaroid:A] '..tostring(err)) end
    end)
end
PolaroidClearBench = clear
RegisterCommand('polaroid_a',function(_,args)
    if args[1]=='on' then begin()
    elseif args[1]=='off' then dark();P.audit('off') -- leave the same object to inspect original textures
    elseif args[1]=='clear' then clear();P.audit('clear')
    elseif args[1]=='audit' then P.audit('manual')
    else print('[polaroid:A] polaroid_a on | off | clear | audit') end
end,false)
local function stop(r)
    if r~=GetCurrentResourceName() then return end
    clear()
    for id,job in pairs(pending) do
        removeObjects(job.staged)
        for _,m in ipairs(job.requested) do SetModelAsNoLongerNeeded(m) end
        pending[id]=nil
    end
end
AddEventHandler('onResourceStop',stop); AddEventHandler('onClientResourceStop',stop)

