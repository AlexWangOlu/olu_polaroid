local core,inv=exports.qbx_core,exports.ox_inventory
local account=PolaroidShop.account
assert(account=='cash' or account=='bank','PolaroidShop.account must be cash or bank')
local vendors,index={},PolaroidSpatialIndex()
local models={mp_m_shopkeep_01=true,s_f_y_shop_mid=true,a_m_y_business_02=true}
local catalog={
    {id='polaroid_frame',label=PolaroidText('standing_frame'),price=120},
    {id='polaroid_album',label=PolaroidText('memory_album'),price=180},
    {id='polaroid_camera',label='600 Classic',price=680},
    {id='polaroid_camera_pocket',label='Pocket Instant',price=520},
    {id='polaroid_camera_slr',label='Analog SLR',price=980},
    {id='polaroid_film_600_color',label=PolaroidText('600_color_film'),price=60},
    {id='polaroid_film_600_bw',label=PolaroidText('600_b_w_film'),price=55},
    {id='polaroid_film_duotone',label=PolaroidText('duotone_film'),price=75},
    {id='polaroid_film_sx70',label=PolaroidText('sx_70_film'),price=80},
}
local allowed={};for _,item in ipairs(catalog) do allowed[item.id]=true end
local ready=false
local seen,throttle,purchases={},{},{}
local function integer(n,min,max)
    return type(n)=='number' and n%1==0 and n>=min and n<=max
end
local function rate(s,key,ms)
    local now=GetGameTimer()
    throttle[s]=throttle[s] or {}
    if now<(throttle[s][key] or 0) then return false end
    throttle[s][key]=now+ms
    return true
end
local function admin(s)
    return IsPlayerAceAllowed(s,PolaroidShop.adminAce) or IsPlayerAceAllowed(s,'command.polaroid_admin')
end
local function position(s)
    local ped=GetPlayerPed(s)
    if ped==0 then return end
    return GetEntityCoords(ped),GetPlayerRoutingBucket(s),GetEntityHeading(ped)
end
local function within(s,v)
    local pos,bucket=position(s)
    return v and pos and bucket==v.bucket and #(pos-vector3(v.x,v.y,v.z))<=3.
end
local function errorResult(message)return {ok=false,message=message} end
local function snapshot(s,page)
    local frames=PolaroidFrameAdmin.list(page)
    if not frames or not admin(s) then return errorResult(PolaroidText('admin_data_is_not_ready_yet')) end
    local list={}
    for _,v in pairs(vendors) do list[#list+1]=v end
    table.sort(list,function(a,b)return a.id<b.id end)
    return {ok=true,frames=frames,vendors=list,catalog=catalog}
end
MySQL.ready(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS olu_film_vendors (
        id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, name VARCHAR(120) NOT NULL, model VARCHAR(40) NOT NULL,
        bucket INT NOT NULL,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,heading FLOAT NOT NULL,
        prices TEXT NOT NULL, revision INT UNSIGNED NOT NULL DEFAULT 1) ENGINE=InnoDB]])
    for _,v in ipairs(MySQL.query.await('SELECT * FROM olu_film_vendors')) do
        v.prices=json.decode(v.prices);vendors[v.id]=v;index.put(v)
    end
    ready=true
end)
local function sync(s)
    local pos,bucket=position(s)
    if not pos or not ready then return end
    local rows,signature={},tostring(bucket)
    for _,v in ipairs(index.closest(bucket,pos,50,12)) do
        rows[#rows+1]={id=v.id,model=v.model,x=v.x,y=v.y,z=v.z,heading=v.heading}
        signature=signature..':'..v.id..'.'..v.revision
    end
    if signature==seen[s] then return end
    seen[s]=signature;TriggerClientEvent('olu:studio:vendors',s,rows)
end
RegisterNetEvent('olu:studio:nearby',function()
    local s=source
    if not rate(s,'nearby',900) then return end
    sync(s)
    PolaroidSyncWalls(s)
    PolaroidSyncFrames(s)
end)
local function vendorChanged(v)
    for _,id in ipairs(GetPlayers()) do
        local s=tonumber(id);local pos,bucket=position(s)
        if pos and bucket==v.bucket and #(pos-vector3(v.x,v.y,v.z))<55 then sync(s) end
    end
end
lib.callback.register('olu:studio:admin',function(s,d)
    if not ready or not admin(s) or type(d)~='table' or not rate(s,'admin',180) then return errorResult(PolaroidText('permission_denied_or_too_many_requests')) end
    local page=integer(d.page,1,1000000) and d.page or 1
    if d.action=='list' then return snapshot(s,page) end
    local id=integer(d.id,1,4294967295) and d.id
    if d.action=='teleport' or d.action=='archive' then
        local ok=d.action=='teleport' and PolaroidFrameAdmin.teleport(s,id)
        if d.action=='archive' then ok=PolaroidFrameAdmin.archive(id) end
        if not ok then return errorResult(PolaroidText('frame_changed_or_is_busy_refresh_the_list')) end
    elseif d.action=='vendorSave' then
        if type(d.name)~='string' or #d.name>120 or not d.name:match('%S') or d.name:find('%c')
            or not models[d.model] or type(d.prices)~='table' then return errorResult(PolaroidText('enter_a_shop_name_and_choose_a_clerk')) end
        local prices={}
        for k,n in pairs(d.prices) do
            if not allowed[k] or not integer(n,1,1000000) then return errorResult(PolaroidText('prices_must_be_whole_numbers_between_1_and_1_000_000')) end
            prices[k]=n
        end
        if not next(prices) then return errorResult(PolaroidText('list_at_least_one_product')) end
        local v
        if d.id~=nil then
            local old=id and vendors[id]
            if not old or old.revision~=d.revision then return errorResult(PolaroidText('someone_edited_this_shop_refresh_the_list')) end
            local n=MySQL.update.await('UPDATE olu_film_vendors SET name=?,model=?,prices=?,revision=revision+1 WHERE id=? AND revision=?',
                {d.name,d.model,json.encode(prices),id,d.revision})
            if n~=1 then return errorResult(PolaroidText('someone_edited_this_shop_refresh_the_list')) end
            v={id=id,bucket=old.bucket,x=old.x,y=old.y,z=old.z,heading=old.heading,revision=d.revision+1}
        else
            local pos,bucket,heading=position(s)
            if not pos then return errorResult(PolaroidText('stand_where_you_want_the_clerk_to_appear')) end
            v={bucket=bucket,x=pos.x,y=pos.y,z=pos.z,heading=heading,revision=1}
            v.id=MySQL.insert.await('INSERT INTO olu_film_vendors(name,model,bucket,x,y,z,heading,prices) VALUES(?,?,?,?,?,?,?,?)',
                {d.name,d.model,bucket,v.x,v.y,v.z,heading,json.encode(prices)})
            if not v.id then return errorResult(PolaroidText('clerk_position_could_not_be_saved')) end
        end
        v.name=d.name;v.model=d.model;v.prices=prices;vendors[v.id]=v;index.put(v);vendorChanged(v)
    elseif d.action=='vendorRemove' then
        local v=id and vendors[id]
        if not v or d.revision~=v.revision or MySQL.update.await('DELETE FROM olu_film_vendors WHERE id=? AND revision=?',{id,d.revision})~=1 then
            return errorResult(PolaroidText('the_shop_changed_refresh_the_list'))
        end
        vendors[id]=nil;index.remove(id);vendorChanged(v)
    else return errorResult(PolaroidText('invalid_action')) end
    return snapshot(s,page)
end)
lib.callback.register('olu:studio:shop',function(s,id)
    local v=vendors[id]
    if not within(s,v) or not rate(s,'shop',250) then return errorResult(PolaroidText('move_closer_to_the_clerk')) end
    return {ok=true,vendor=v,catalog=catalog,account=account}
end)
lib.callback.register('olu:studio:buy',function(s,d)
    if type(d)~='table' or not integer(d.count,1,10) or not allowed[d.item] then return errorResult(PolaroidText('select_a_valid_product_and_quantity')) end
    local v=vendors[d.id]
    if not within(s,v) or not v.prices[d.item] or d.revision~=v.revision then return errorResult(PolaroidText('move_closer_and_reopen_the_shop_to_see_current_prices')) end
    if purchases[s] or not rate(s,'buy',400) then return errorResult(PolaroidText('try_again_shortly')) end
    purchases[s]=true
    local ok,response=pcall(function()
        if not inv:CanCarryItem(s,d.item,d.count) then return errorResult(PolaroidText('inventory_is_full')) end
        local price=d.count*v.prices[d.item]
        if (core:GetMoney(s,account) or 0)<price or not core:RemoveMoney(s,account,price,'polaroid-shop') then
            return errorResult(PolaroidText('insufficient_funds'))
        end
        local called,added,slots=pcall(function() return inv:AddItem(s,d.item,d.count) end)
        local delivered=0
        if called and added then
            -- Stackable items return the destination slot. Non-stackables return each new slot.
            delivered=slots.slot and d.count or #slots
        end
        if delivered<d.count then
            local refund=(d.count-delivered)*v.prices[d.item]
            assert(core:AddMoney(s,account,refund,'polaroid-shop-refund'),'purchase refund failed')
            if delivered==0 then return errorResult(PolaroidText('item_delivery_failed_your_money_was_refunded')) end
            return {ok=true,message=(PolaroidText('delivered_d_item_s_and_refunded_d')):format(delivered,refund)}
        end
        return {ok=true,message=PolaroidText('added_to_inventory')}
    end)
    purchases[s]=nil
    if not ok then print('[polaroid] shop transaction: '..tostring(response));return errorResult(PolaroidText('transaction_interrupted_ask_an_administrator_to_check_the_purchase')) end
    return response
end)
AddEventHandler('playerDropped',function() seen[source]=nil;throttle[source]=nil;purchases[source]=nil end)
