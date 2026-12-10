-- ox_inventory container slots are the originals. Slot 1/2 = page 1, 3/4 = page 2, etc.
local inv,film=exports.ox_inventory,exports[GetCurrentResourceName()]
local sessions,locks={},{}
local bindings={linen=true,leather=true,indigo=true,clay=true,cream=true,graphite=true,lilac=true,ochre=true}
local papers={ivory=true,ruled=true,kraft=true}
local function index(n,max)
    return type(n)=='number' and n%1==0 and n>=1 and n<=max
end
local function shortText(s,max,multiline)
    if type(s)~='string' or #s>max*4 then return false end
    local size=utf8.len(s)
    return size and size<=max and not s:find(multiline and '[%z\1-\9\11-\31\127]' or '[%c]')
end
local function resolve(s,slot,key)
    if not index(slot,200) then return end
    local it=inv:GetSlot(s,slot)
    if not it or it.name~='polaroid_album' or type(it.metadata.container)~='string'
        or (key and it.metadata.container~=key) then return end
    return it
end
local function card(it)
    if it and it.name=='polaroid_photo' and it.count==1 and type(it.metadata.photo_id)=='string' then
        return {id=it.metadata.photo_id,slot=it.slot,model=it.metadata.camera_model or 'classic',stock=it.metadata.film_stock or ''}
    end
end
local function snapshot(s,it)
    local box=inv:GetContainerFromSlot(s,it.slot)
    if not box then return end
    local meta=it.metadata.memoryBook or {}
    local mounted,hand={},{}
    for _,v in pairs(box.items or {}) do local c=card(v);if c then mounted[#mounted+1]=c end end
    for _,v in pairs(inv:GetInventoryItems(s) or {}) do local c=card(v);if c then hand[#hand+1]=c end end
    for _,c in ipairs(mounted) do
        local layout=(meta.layout or {})[tostring(c.slot)]
        if layout and layout.id==c.id then c.pose=layout end
    end
    local coverPhoto=''
    for _,c in ipairs(mounted) do if c.id==meta.coverPhoto then coverPhoto=c.id;break end end
    table.sort(hand,function(a,b)return a.slot<b.slot end)
    return {key=it.metadata.container,revision=meta.revision or 0,binding=meta.binding or 'linen',paper=meta.paper or 'ivory',
        title=meta.title or '',byline=meta.byline or '',coverPhoto=coverPhoto,align=meta.align or 'middle',notes=meta.notes or {},mounted=mounted,hand=hand}
end
local function current(s,key)
    local session=sessions[s]
    if session and session.key==key then return resolve(s,session.slot,key) end
end
local function appearance(s,binding,opened)
    Player(s).state:set('oluMemoryAlbum',binding and (binding..(opened and '_open' or '_closed')) or nil,true)
end
lib.callback.register('olu:book:open',function(s,slot)
    local it=resolve(s,slot);if not it then return end
    local data=snapshot(s,it)
    if data then sessions[s]={slot=slot,key=data.key,opened=false};appearance(s,data.binding,false) end
    return data
end)
RegisterNetEvent('olu:book:pose',function(key,open)
    local s=source;local it=current(s,key)
    if not it or type(open)~='boolean' or sessions[s].opened==open then return end
    sessions[s].opened=open;appearance(s,(it.metadata.memoryBook or {}).binding or 'linen',open)
end)
RegisterNetEvent('olu:book:close',function(key)
    local s=source;if sessions[s] and sessions[s].key==key then sessions[s]=nil;appearance(s,nil) end
end)
lib.callback.register('olu:book:images',function(s,key,ids,full)
    local it=current(s,key)
    if not it or type(full)~='boolean' or type(ids)~='table' or #ids>(full and 1 or 10) then return end
    local box=inv:GetContainerFromSlot(s,it.slot);if not box then return end
    local have={}
    for _,items in ipairs({box.items or {},inv:GetInventoryItems(s) or {}}) do
        for _,item in pairs(items) do local c=card(item);if c then have[c.id]=c end end
    end
    local out={}
    for _,id in ipairs(ids) do
        local c=have[id]
        if c then
            if full then out[id]=film:GetPhotoById(id)
            else c.thumb=film:FilmRead(id,true);c.ink=film:FilmInk(id,false);out[id]=c end
        end
    end
    return out
end)
local function move(from,to,sourceSlot,pid,dest)
    local item=inv:GetSlot(from,sourceSlot)
    local c=card(item)
    if not c or c.id~=pid or not dest or inv:GetSlot(to,dest) then return false end
    local ok,placed=inv:AddItem(to,item.name,1,item.metadata,dest)
    if not ok then return false end
    if placed.slot~=dest or not inv:RemoveItem(from,item.name,1,item.metadata,sourceSlot) then
        inv:RemoveItem(to,item.name,1,placed.metadata,placed.slot);return false
    end
    return true
end
local function edit(s,it,d)
    local meta=it.metadata.memoryBook or {}
    if d.revision~=(meta.revision or 0) then return false,PolaroidText('album_updated_close_and_reopen_it') end
    if d.action=='cover' then
        if not bindings[d.binding] or not papers[d.paper] or not shortText(d.title,32) or not shortText(d.byline,36) then return false end
        if not ({top=true,middle=true,bottom=true})[d.align] or type(d.coverPhoto)~='string' then return false end
        if d.coverPhoto~='' then
            local box=inv:GetContainerFromSlot(s,it.slot)
            local found=false
            for _,v in pairs(box and box.items or {}) do local c=card(v);if c and c.id==d.coverPhoto then found=true;break end end
            if not found then return false,PolaroidText('mount_the_photo_in_this_album_before_using_it_on_the_cover') end
        end
        meta.align,meta.coverPhoto=d.align,d.coverPhoto
        meta.binding,meta.paper,meta.title,meta.byline=d.binding,d.paper,d.title,d.byline
    elseif d.action=='layout' then
        if not index(d.position,24) or type(d.pose)~='table' then return false end
        local box=inv:GetContainerFromSlot(s,it.slot)
        local c=box and card(inv:GetSlot(box.id,d.position))
        if not c or c.id~=d.id then return false,PolaroidText('this_print_has_moved') end
        local x,y,a=d.pose.x,d.pose.y,d.pose.angle
        if type(x)~='number' or not (x>=0 and x<=1) or type(y)~='number' or not (y>=0 and y<=1)
            or type(a)~='number' or not (a>=-180 and a<=180) then return false end
        meta.layout=meta.layout or {};meta.layout[tostring(d.position)]={id=c.id,x=x,y=y,angle=a}
    elseif d.action=='note' then
        if not index(d.page,12) or not shortText(d.text,300,true) then return false end
        meta.notes=meta.notes or {};meta.notes['p'..d.page]=d.text~='' and d.text or nil
    elseif d.action=='paste' or d.action=='take' then
        if not index(d.position,24) or type(d.id)~='string' or #d.id~=36 then return false end
        local box=inv:GetContainerFromSlot(s,it.slot);if not box then return false end
        if d.action=='paste' then
            if not index(d.from,200) or not inv:CanCarryItem(box.id,'polaroid_photo',1) or not move(s,box.id,d.from,d.id,d.position) then
                return false,PolaroidText('the_photo_or_mount_changed_select_it_again')
            end
        elseif not move(box.id,s,d.position,d.id,inv:GetEmptySlot(s)) then return false,PolaroidText('free_an_inventory_slot_to_retrieve_the_original') end
        -- The album and the loose photo share the same carrier. Total carried weight stays constant.
        if meta.layout then meta.layout[tostring(d.position)]=nil end
        it.metadata.weight=inv:GetInventory(box.id).weight
        if d.action=='take' and meta.coverPhoto==d.id then meta.coverPhoto='' end
    else return false end
    meta.revision=(meta.revision or 0)+1;it.metadata.memoryBook=meta
    inv:SetMetadata(s,it.slot,it.metadata)
    if d.action=='cover' then appearance(s,meta.binding,sessions[s].opened) end
    return true,meta.revision
end
lib.callback.register('olu:book:edit',function(s,key,d)
    local it=current(s,key)
    if not it or type(d)~='table' or locks[key] then return {ok=false,message=PolaroidText('check_that_the_album_is_still_in_your_inventory')} end
    locks[key]=true
    local called,ok,value=pcall(edit,s,it,d)
    locks[key]=nil
    if not called then print('[polaroid] album edit failed: '..tostring(ok)) end
    if called and ok then return {ok=true,data=snapshot(s,it)} end
    return {ok=false,message=called and value or PolaroidText('could_not_save_the_album')}
end)
AddEventHandler('playerDropped',function() sessions[source]=nil end)
AddEventHandler('onResourceStop',function(name)
    if name==GetCurrentResourceName() then for s in pairs(sessions) do appearance(s,nil) end end
end)
