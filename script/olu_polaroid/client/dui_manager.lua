-- Client-local, four stable runtime texture names. Never bind the same source pair to two screens.
local C = PolaroidA
local Pool = { slots = {}, owners = {}, handles = {}, stopped = false, made = 0, freed = 0 }
PolaroidDui = Pool
local runtimeName = 'olu_polaroid_a_rt'
for i = 1, 8 do Pool.slots[i] = { index = i, kind = i == 1 and 'live' or i<=4 and 'status' or 'paper', refs = 0, epoch = 0 } end
local function key(txd, txn) return txd .. '/' .. txn end
local function unbind(s)
    for _, pair in ipairs(s.bound or {}) do
        RemoveReplaceTexture(pair[1], pair[2]); Pool.owners[key(pair[1], pair[2])] = nil
    end
    s.bound = nil
end
local function retire(s)
    unbind(s) -- always before DestroyDui
    if s.dui then DestroyDui(s.dui); s.dui = nil; Pool.freed = Pool.freed + 1 end
    s.key, s.loading, s.texture, s.refs, s.idleAt = nil, nil, nil, 0, nil
    s.epoch = s.epoch + 1
end
local function lease(s)
    local h = {}; Pool.handles[h] = s; s.refs = s.refs + 1; s.idleAt = nil; return h
end
-- A key names immutable content for a single local owner. Concurrent initializers retry rather than double-allocate.
function Pool.acquire(kind, id, url, width, height)
    if Pool.stopped or (kind ~= 'live' and kind ~= 'status' and kind ~= 'paper') then return nil, 'unavailable' end
    width,height=width or C.width,height or C.height
    local target, idle
    -- World displays share three paper slots. The fourth stays available for a hand-held sheet.
    local worldPaper=kind=='paper' and type(id)=='string' and (id:sub(1,4)=='wall' or id:sub(1,5)=='frame')
    for _, s in ipairs(Pool.slots) do
        if s.kind == kind and not (worldPaper and s.index==8) then
            if s.key == id then
                if s.loading or s.url ~= url or s.width~=width or s.height~=height then return nil, 'key busy/conflict' end
                return lease(s)
            end
            if not s.key then target = target or s
            elseif s.refs == 0 and not s.loading then if not idle or (s.idleAt or 0)<(idle.idleAt or 0) then idle=s end end
        end
    end
    target = target or idle
    if not target then return nil, 'pool full' end
    local s = target; retire(s); local gen = s.epoch
    s.key, s.url, s.loading = id, url, true
    local ok, err = pcall(function()
        s.width,s.height=width,height
        local dui = CreateDui(url .. '#' .. PolaroidLocale,width,height)
        assert(dui and dui ~= 0, 'CreateDui failed'); s.dui = dui; Pool.made = Pool.made + 1
        local started = GetGameTimer()
        while not IsDuiAvailable(s.dui) do
            assert(GetGameTimer() - started < C.loadTimeout, 'CEF timeout'); Wait(10)
            assert(s.epoch == gen and not Pool.stopped, 'cancelled')
        end
        -- One dictionary per slot: rebuild its dictionary when its old browser was destroyed.
        s.txdName = runtimeName .. '_' .. s.index
        local txd = CreateRuntimeTxd(s.txdName); assert(txd and txd ~= 0, 'runtime TXD')
        s.txn = 'screen_' .. s.index
        s.texture = CreateRuntimeTextureFromDuiHandle(txd, s.txn, GetDuiHandle(s.dui))
        assert(s.texture and s.texture ~= 0, 'runtime texture')
    end)
    if not ok then if s.epoch == gen then retire(s) end; return nil, tostring(err) end
    s.loading = nil; return lease(s)
end
function Pool.send(h, message)
    local s = Pool.handles[h]
    if not s or not s.dui then return false end
    SendDuiMessage(s.dui, json.encode(message)); return true
end
function Pool.mouse(h,kind,x,y)
    local s=Pool.handles[h];if not s or not s.dui then return end
    if kind=='move' then SendDuiMouseMove(s.dui,x,y)
    elseif kind=='down' then SendDuiMouseDown(s.dui,'left')
    elseif kind=='up' then SendDuiMouseUp(s.dui,'left')
    elseif kind=='wheel' then SendDuiMouseWheel(s.dui,y,0) end
end
function Pool.texture(h)
    local s=Pool.handles[h];if s and s.dui then return s.txdName,s.txn end
end
function Pool.bind(h, screen)
    local s = Pool.handles[h]; if not s then return false, 'expired lease' end
    if not screen.txd or not screen.diffuse or not screen.emissive or screen.diffuse == screen.emissive then return false, 'invalid pair' end
    if s.bound then
        return s.bound[1][1] == screen.txd and s.bound[1][2] == screen.diffuse and s.bound[2][2] == screen.emissive, 'already bound'
    end
    for _, txn in ipairs({screen.diffuse, screen.emissive}) do
        if Pool.owners[key(screen.txd, txn)] then return false, 'texture owned by another slot' end
    end
    s.bound = {}
    local ok, err = pcall(function()
        for _, txn in ipairs({screen.diffuse, screen.emissive}) do
            AddReplaceTexture(screen.txd, txn, s.txdName, s.txn)
            s.bound[#s.bound+1] = {screen.txd, txn}; Pool.owners[key(screen.txd, txn)] = s
        end
    end)
    if not ok then unbind(s); return false, tostring(err) end
    return true
end
function Pool.bindPaper(h)
    local s=Pool.handles[h];local txd,txn='olu_polaroid','polaroid_image';local k=key(txd,txn)
    if not s or s.bound or Pool.owners[k] then return false end
    AddReplaceTexture(txd,txn,s.txdName,s.txn);s.bound={{txd,txn}};Pool.owners[k]=s;return true
end
function Pool.release(h, immediate)
    local s = Pool.handles[h]; if not s then return end
    Pool.handles[h] = nil; s.refs = s.refs - 1
    if s.refs == 0 then
        unbind(s); s.idleAt = GetGameTimer(); local gen = s.epoch; local idleAt = s.idleAt
        if immediate then retire(s) else SetTimeout(C.idleMs, function()
            if s.epoch == gen and s.refs == 0 and s.idleAt==idleAt then retire(s) end
        end) end
    end
end
function Pool.audit(label)
    local n,b,h,refs,live,status,errors = 0,0,0,0,0,0,0; local counted = {}
    for _, s in pairs(Pool.handles) do h=h+1; counted[s]=(counted[s] or 0)+1 end
    for _, s in ipairs(Pool.slots) do
        if s.dui then n=n+1; if s.kind=='live' then live=live+1 elseif s.kind=='status' then status=status+1 end end
        refs=refs+s.refs
        if s.refs ~= (counted[s] or 0) or (s.idleAt and GetGameTimer()-s.idleAt > C.idleMs+1000) then errors=errors+1 end
        for _, pair in ipairs(s.bound or {}) do if Pool.owners[key(pair[1],pair[2])] ~= s then errors=errors+1 end end
    end
    for _, s in pairs(Pool.owners) do b=b+1; if not s.dui or s.refs==0 then errors=errors+1 end end
    if Pool.made-Pool.freed~=n or h~=refs or live>1 or status>3 or n>8 then errors=errors+1 end
    if n>0 or errors>0 or label~='periodic' then
        print(('[polaroid:A] %s live=%d status=%d dui=%d refs=%d replacements=%d created=%d destroyed=%d errors=%d'):format(label,live,status,n,refs,b,Pool.made,Pool.freed,errors))
    end
    return n,b,errors
end
function Pool.shutdown()
    if Pool.stopped then return end; Pool.stopped=true; Pool.handles={}
    for _,s in ipairs(Pool.slots) do retire(s) end; Pool.audit('resource-stop')
end
CreateThread(function() while not Pool.stopped do Wait(C.auditMs); if not Pool.stopped then Pool.audit('periodic') end end end)
local function stop(r) if r==GetCurrentResourceName() then Pool.shutdown() end end
AddEventHandler('onResourceStop',stop); AddEventHandler('onClientResourceStop',stop)

