local vendors, focused, session = {}, nil, nil
local hintOwner = {}

local function close()
    if not session then return end
    PolaroidInput.release(session)
    session = nil
    SendNUIMessage({type='studioClose'})
end

local function available()
    local ped = PlayerPedId()
    return not PolaroidInput.busy() and not PolaroidLiveActive() and not PolaroidPaper.pending()
        and not LocalPlayer.state.invOpen and PolaroidInput.canUseBinding()
        and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped,false)
end

local function request(endpoint, data)
    local ok, result = pcall(lib.callback.await, endpoint, false, data)
    return ok and type(result)=='table' and result or {ok=false,message=PolaroidText('connection_unavailable_try_again_shortly')}
end

local function open(mode, id)
    if session or not available() then return end
    local current = {mode=mode,id=id}
    session = current
    PolaroidHint(hintOwner,nil)
    PolaroidInput.claim(current,'editor')
    local result
    if mode=='admin' then result=request('olu:studio:admin',{action='list',page=1})
    else result=request('olu:studio:shop',id) end
    if session~=current then return end
    if not result.ok then close();PolaroidNotice(result.message);return end
    SendNUIMessage({type='studioOpen',mode=mode,data=result})
end

RegisterCommand('polaroid_admin',function() open('admin') end,false)
RegisterCommand('polaroid_recover',function()
    local ok,count,remaining=pcall(lib.callback.await,'olu:frame:recover',false)
    if not ok or count==nil then PolaroidNotice(PolaroidText('cannot_collect_right_now_try_again_shortly'));return end
    PolaroidNotice((PolaroidText('recovered_d_original_print_s')):format(count)..(remaining and PolaroidText('another_frame_awaits_collection_free_a_slot_first') or ''))
end,false)

RegisterNUICallback('studioExit',function(_,cb) close();cb(true) end)
RegisterNUICallback('studioAction',function(d,cb)
    local current=session
    if not current or current.pending then cb({ok=false,message=PolaroidText('try_again_shortly')});return end
    current.pending=true
    local result
    if current.mode=='admin' then result=request('olu:studio:admin',d)
    elseif d.action=='buy' then
        d.id=current.id
        result=request('olu:studio:buy',d)
    else result=request('olu:studio:shop',current.id) end
    current.pending=false
    cb(result)
end)

local function removeVendor(v)
    if v.ped and DoesEntityExist(v.ped) then DeleteEntity(v.ped) end
    SetModelAsNoLongerNeeded(v.hash)
end

RegisterNetEvent('olu:studio:vendors',function(rows)
    if source~=65535 then return end
    local nextSet={}
    for _,row in ipairs(rows) do
        local v=vendors[row.id]
        if v and v.model~=row.model then removeVendor(v);v=nil end
        nextSet[row.id]=v or {id=row.id,hash=joaat(row.model),model=row.model,
            pos=vector3(row.x,row.y,row.z),heading=row.heading}
    end
    for id,v in pairs(vendors) do if not nextSet[id] then removeVendor(v) end end
    vendors=nextSet
end)

local function ensurePed(v)
    if v.ped and DoesEntityExist(v.ped) then return end
    if not IsModelAPed(v.hash) or not IsModelInCdimage(v.hash) then return end
    if not HasModelLoaded(v.hash) then RequestModel(v.hash);return end
    local ped=CreatePed(4,v.hash,v.pos.x,v.pos.y,v.pos.z-1.0,v.heading,false,false)
    if ped==0 then return end
    SetEntityInvincible(ped,true)
    SetBlockingOfNonTemporaryEvents(ped,true)
    FreezeEntityPosition(ped,true)
    v.ped=ped
    SetModelAsNoLongerNeeded(v.hash)
end

lib.addKeybind({name='polaroid_shop_interact',description=PolaroidText('instant_camera_browse_shop'),defaultKey='E',
    onPressed=function()
        local v=focused
        if v and vendors[v.id]==v and #(GetEntityCoords(PlayerPedId())-v.pos)<=2.4 then open('shop',v.id) end
    end})

CreateThread(function()
    local nextSync=0
    while true do
        local now=GetGameTimer()
        local ped=PlayerPedId()
        local pos=GetEntityCoords(ped)
        if now>=nextSync and NetworkIsPlayerActive(PlayerId()) then
            nextSync=now+3500
            TriggerServerEvent('olu:studio:nearby')
        end
        local nearest,distance=nil,2.4
        for _,v in pairs(vendors) do
            ensurePed(v)
            local d=#(pos-v.pos)
            if v.ped and d<distance and HasEntityClearLosToEntity(ped,v.ped,17) then nearest,distance=v,d end
        end
        focused=nearest
        if session and (IsEntityDead(ped) or (session.id and (not vendors[session.id] or #(pos-vendors[session.id].pos)>3.0))) then close() end
        PolaroidHint(hintOwner,nearest and available() and 'shop' or nil)
        Wait(next(vendors) and 300 or 900)
    end
end)

AddEventHandler('onClientResourceStop',function(name)
    if name~=GetCurrentResourceName() then return end
    close();PolaroidHint(hintOwner,nil)
    for _,v in pairs(vendors) do removeVendor(v) end
end)
