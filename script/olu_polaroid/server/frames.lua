-- The frame's owner-specific stash holds the original prints.
local inv=exports.ox_inventory
local known, cooldown, locked={}, {}, {}
local prefix='olu_photo_frame_'
local printScale=.32
local layoutRevision=0
local nearby,requests={},{}
local index=PolaroidSpatialIndex()
local placing={}
local summary,loading={},{}
local surfaceVersion=0
local function who(s)
    local p=exports.qbx_core:GetPlayer(s)
    return p and p.PlayerData.citizenid
end
local function key(id) return prefix..id end
local function register(f)
    local old=known[f.id]
    if not old or not old.registered or old.x~=f.x or old.y~=f.y or old.z~=f.z then
        inv:RegisterStash(key(f.id),PolaroidText('originals_inside_frame'),32,128,f.owner,nil,vector3(f.x,f.y,f.z),f.bucket)
    end
    f.registered=true
    if old and old.x==f.x and old.y==f.y and old.z==f.z and old.heading==f.heading then return end
    known[f.id]=f;index.put(f)
end
local function closeStash(f)
    known[f.id]=nil;index.remove(f.id);summary[f.id]=nil
    inv:RegisterStash(key(f.id),PolaroidText('packed_frame'),32,128,f.owner,nil,vector3(0,0,-5000))
end
local function near(s,f,d)
    local ped=GetPlayerPed(s)
    return ped~=0 and f and f.bucket==GetPlayerRoutingBucket(s) and #(GetEntityCoords(ped)-vector3(f.x,f.y,f.z))<=d
end
local function boardItems(f,summaryOnly)
    local items=inv:GetInventoryItems(key(f.id),f.owner)
    if not items then return end
    local board,revision={},{}
    for slot,it in pairs(items) do
        if it.name=='polaroid_photo' and type(it.metadata.photo_id)=='string' then
            local p=it.metadata.frame_pose or {}
            board[#board+1]={id=it.metadata.photo_id,slot=tonumber(slot),it=it,
                pose={x=p.x or 0,y=p.y or 0,angle=p.angle or 0,scale=p.size or printScale}}
        end
    end
    table.sort(board,function(a,b)return a.slot<b.slot end)
    if summaryOnly then return board end
    for _,c in ipairs(board) do
        local p=c.pose
        revision[#revision+1]=('%d/%s/%.5f/%.5f/%.2f/%.3f'):format(c.slot,c.id,p.x,p.y,p.angle,p.scale)
        local inkVersion=exports[GetCurrentResourceName()]:FilmInk(c.id,true)
        if inkVersion>0 then revision[#revision]=revision[#revision]..'/'..inkVersion end
    end
    return board,table.concat(revision,';'),next(items)==nil
end
local function findPrint(board,id)
    for _,c in ipairs(board or {}) do if c.id==id then return c end end
end
-- Use four separating axes. The narrow uncovered edge allows natural corner overlap.
local function axes(p)
    local a=math.rad(p.angle)
    return {{math.cos(a),math.sin(a)},{-math.sin(a),math.cos(a)}}
end
local function radius(p,basis,axis)
    return p.scale*(.079*math.abs(axis[1]*basis[1][1]+axis[2]*basis[1][2])+
        .096*math.abs(axis[1]*basis[2][1]+axis[2]*basis[2][2]))
end
local function fitsBoard(p,board,id)
    local basis=axes(p)
    if math.abs(p.x)+radius(p,basis,{1,0})>.128 or math.abs(p.y)+radius(p,basis,{0,1})>.144 then return false end
    for _,c in ipairs(board) do
        if c.id~=id then
            local q=c.pose;local other=axes(q);local separated=false
            for _,axis in ipairs({basis[1],basis[2],other[1],other[2]}) do
                local gap=math.abs((p.x-q.x)*axis[1]+(p.y-q.y)*axis[2])
                if gap>=(radius(p,basis,axis)+radius(q,other,axis))*.88 then separated=true;break end
            end
            if not separated then return false end
        end
    end
    return true
end
local function rate(s,kind,ms)
    local t=cooldown[s] or {};cooldown[s]=t
    local now=GetGameTimer()
    if (t[kind] or 0)>now then return false end
    t[kind]=now+ms;return true
end
local function frameFrom(stash)
    local id=tostring(stash):match('^olu_photo_frame_(%d+)')
    return id and known[tonumber(id)]
end
local filter={inventoryFilter={'^olu_photo_frame_'}}
local function mayEdit(s,f) return f and not locked[f.id] and f.owner==who(s) and near(s,f,2.4) end
inv:registerHook('openInventory',function(p)
    return false -- Frame contents move only through the close-up editor.
end,filter)
local swap=inv:registerHook('swapItems',function(p)
    local into=frameFrom(p.toInventory)
    local f=into or frameFrom(p.fromInventory)
    if not mayEdit(p.source,f) then return false end
    local incoming=into and p.fromSlot or (p.action=='swap' and p.toSlot)
    if not incoming then return true end
    return type(incoming)=='table' and incoming.name=='polaroid_photo' and
        type(incoming.metadata)=='table' and type(incoming.metadata.photo_id)=='string' and #incoming.metadata.photo_id==36
end,filter)
local function refresh(f)
    f.generation=(f.generation or 0)+1
    summary[f.id]=nil
    for _,id in ipairs(GetPlayers()) do
        local s=tonumber(id)
        if near(s,f,18) then nearby[s]=nil;TriggerClientEvent('olu:frame:refresh',s) end
    end
end
AddEventHandler(swap,function(ok,p)
    if not ok then return end
    local f=frameFrom(p.toInventory) or frameFrom(p.fromInventory)
    if f then refresh(f);TriggerClientEvent('olu:frame:paperSound',p.source) end
end)
local schemaReady=false
MySQL.ready(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS olu_photo_frames (
      id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY, album VARCHAR(100) NOT NULL UNIQUE, owner VARCHAR(64) NOT NULL,
      bucket INT NOT NULL, x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL, heading FLOAT NOT NULL,
      INDEX nearby(bucket,x,y)) ENGINE=InnoDB]])
    MySQL.query.await('ALTER TABLE olu_photo_frames ADD COLUMN IF NOT EXISTS archived TINYINT NOT NULL DEFAULT 0')
    for _,f in ipairs(MySQL.query.await('SELECT * FROM olu_photo_frames WHERE archived=0')) do
        known[f.id]=f;index.put(f)
    end
    schemaReady=true
end)
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<20000 end
lib.callback.register('olu:frame:place',function(s,slot,id,x,y,z,angle)
    if not schemaReady or not rate(s,'edit',450) then return false,PolaroidText('try_again_shortly') end
    local owner=who(s)
    if not owner or not(finite(x) and finite(y) and finite(z) and finite(angle)) then return false,PolaroidText('invalid_placement') end
    local f={owner=owner,bucket=GetPlayerRoutingBucket(s),x=x,y=y,z=z,heading=angle%360}
    if not near(s,f,2.9) then return false,PolaroidText('move_closer_to_a_flat_floor_or_table') end
    if id then
        local old=known[id]
        if not mayEdit(s,old) then return false,PolaroidText('move_closer_to_your_frame') end
        locked[id]=true
        local ok,n=pcall(MySQL.update.await,'UPDATE olu_photo_frames SET x=?,y=?,z=?,heading=? WHERE id=? AND owner=?',{x,y,z,f.heading,id,owner})
        locked[id]=nil
        if not ok or n~=1 then return false,PolaroidText('position_could_not_be_saved') end
        f.id=id;f.album=old.album;refresh(old)
    else
        if type(slot)~='number' or placing[s] then return false,PolaroidText('use_a_standing_frame_from_your_inventory') end
        placing[s]=true
        local success,newId,serial=pcall(function()
            local it=inv:GetSlot(s,slot)
            if not it or it.name~='polaroid_frame' then return end
            local token=it.metadata.frame_serial or MySQL.scalar.await('SELECT UUID()')
            if who(s)~=owner or not near(s,f,2.9) then return end
            it=inv:GetSlot(s,slot)
            if not it or it.name~='polaroid_frame' then return end
            if not it.metadata.frame_serial then
                it.metadata.frame_serial=token
                inv:SetMetadata(s,slot,it.metadata)
                if not inv:PersistFilmInventory(s) then return end
            end
            token=it.metadata.frame_serial
            local rowId=MySQL.insert.await('INSERT IGNORE INTO olu_photo_frames(album,owner,bucket,x,y,z,heading) VALUES(?,?,?,?,?,?,?)',
                {'frame:'..token,owner,f.bucket,x,y,z,f.heading})
            if not rowId or rowId==0 then return end
            local current=inv:GetSlot(s,slot)
            if who(s)~=owner or not near(s,f,2.9) or not current or current.name~='polaroid_frame'
                or current.metadata.frame_serial~=token or not inv:RemoveItem(s,'polaroid_frame',1,current.metadata,slot) then
                MySQL.update.await('DELETE FROM olu_photo_frames WHERE id=?',{rowId});return
            end
            return rowId,'frame:'..token
        end)
        placing[s]=nil
        if not success or not newId then return false,PolaroidText('could_not_place_the_frame_check_your_inventory_and_the_surface') end
        f.id=newId;f.album=serial
    end
    layoutRevision=layoutRevision+1;register(f);refresh(f);return true
end)
lib.callback.register('olu:frame:pack',function(s,id)
    local f=known[id]
    if not mayEdit(s,f) or not rate(s,'edit',450) then return false,PolaroidText('move_closer_to_your_frame') end
    register(f);locked[id]=true
    local ok,result=pcall(function()
        local _,_,empty=boardItems(f)
        if not empty then return false end
        local md={frame_serial=f.album:match('^frame:(.+)$') or ('legacy-'..id)}
        local slot=inv:GetEmptySlot(s)
        if not slot or not inv:CanCarryItem(s,'polaroid_frame',1,md) then return false end
        local added=inv:AddItem(s,'polaroid_frame',1,md,slot)
        if not added then return false end
        local saved,n=pcall(MySQL.update.await,'DELETE FROM olu_photo_frames WHERE id=? AND owner=?',{id,f.owner})
        if saved and n==1 then return true end
        inv:RemoveItem(s,'polaroid_frame',1,md,slot)
        return false
    end)
    if ok and result then layoutRevision=layoutRevision+1;closeStash(f);refresh(f) end
    locked[id]=nil
    if ok and result then return true end
    return false,PolaroidText('remove_the_photos_and_leave_one_inventory_slot_for_the_frame')
end)
local function readSummary(f)
    if summary[f.id] then return summary[f.id] end
    if loading[f.id] then return Citizen.Await(loading[f.id]) end
    local waiting=promise.new()
    local generation=f.generation
    loading[f.id]=waiting
    local ok,board=pcall(boardItems,f,true)
    local entry
    if ok and board and known[f.id]==f and f.generation==generation then
        surfaceVersion=surfaceVersion+1
        entry={photo=board[1] and board[1].id,version=tostring(surfaceVersion)}
        summary[f.id]=entry
    end
    loading[f.id]=nil
    waiting:resolve(entry)
    return entry
end
function PolaroidSyncFrames(s)
    local owner=who(s);local ped=GetPlayerPed(s)
    if not schemaReady or not owner or ped==0 or not rate(s,'list',300) then return end
    local p=GetEntityCoords(ped);local bucket=GetPlayerRoutingBucket(s);local revision=layoutRevision
    local cached=nearby[s]
    if cached and cached.bucket==bucket and cached.owner==owner and #(cached.pos-p)<2 and GetGameTimer()<cached.expires then return end
    local ticket={}
    requests[s]=ticket
    local rows=index.closest(bucket,p,16,12)
    local list={}
    for _,f in ipairs(rows) do
        if known[f.id]~=f then return end
        register(f)
        local entry=readSummary(f)
        if not entry then return end
        if entry then list[#list+1]={id=f.id,x=f.x,y=f.y,z=f.z,h=f.heading,photo=entry.photo,
            revision=entry.version,mine=f.owner==owner} end
    end
    if requests[s]~=ticket or revision~=layoutRevision or who(s)~=owner or GetPlayerRoutingBucket(s)~=bucket then return end
    nearby[s]={pos=p,bucket=bucket,owner=owner,expires=GetGameTimer()+60000}
    TriggerClientEvent('olu:frame:list',s,list)
end
RegisterNetEvent('olu:frame:list',function() PolaroidSyncFrames(source) end)
local thumbs,order,head={},{},1
local function cachedThumb(id)
    if thumbs[id] then return thumbs[id] end
    local image=exports[GetCurrentResourceName()]:FilmRead(id,true)
    if not image then return end
    if order[head] then thumbs[order[head]]=nil end
    order[head]=id;thumbs[id]=image;head=head%128+1
    return image
end
local function photoCard(it)
    local md=it.metadata
    local thumb=cachedThumb(md.photo_id)
    if not thumb then return end
    return {id=md.photo_id,slot=it.slot,thumb=thumb,ink=exports[GetCurrentResourceName()]:FilmInk(md.photo_id,false),model=md.camera_model,stock=md.film_stock,taken=md.taken_at}
end
local function mountedCards(board)
    local cards={}
    for _,c in ipairs(board) do
        local card=photoCard(c.it) or {id=c.id,slot=c.slot}
        card.pose=c.pose;card.mounted=true;cards[#cards+1]=card
    end
    return cards
end
lib.callback.register('olu:frame:board',function(s,id)
    local f=known[id]
    if not near(s,f,16) or not rate(s,'board',120) then return end
    register(f)
    local entry=readSummary(f)
    if not entry then return end
    local board,revision=boardItems(f)
    if board and summary[id]==entry and near(s,f,16) then
        return {mounted=mountedCards(board),revision=revision,visualVersion=entry.version}
    end
end)
lib.callback.register('olu:frame:cards',function(s,id)
    local f=known[id]
    if not near(s,f,2.4) or not rate(s,'cards',300) then return end
    local mine=f.owner==who(s);local cards={}
    if mine then
        for _,it in pairs(inv:GetInventoryItems(s) or {}) do
            if it.name=='polaroid_photo' and type(it.metadata.photo_id)=='string' then
                local c=photoCard(it);if c then cards[#cards+1]=c end
            end
        end
        table.sort(cards,function(a,b)return a.slot<b.slot end)
    end
    local board,revision=boardItems(f)
    if board then return {mine=mine,cards=cards,mounted=mountedCards(board),revision=revision} end
end)
lib.callback.register('olu:frame:detail',function(s,id,pid)
    local f=known[id]
    if not near(s,f,2.4) or not rate(s,'detail',100) or type(pid)~='string' or #pid~=36 then return end
    if not findPrint(boardItems(f),pid) and not (mayEdit(s,f) and inv:GetSlotWithItem(s,'polaroid_photo',{photo_id=pid},false)) then return end
    return exports[GetCurrentResourceName()]:GetPhotoById(pid)
end)
local function movePrint(from,to,slot,pid,pose)
    local it=inv:GetSlot(from,slot)
    if not it or it.name~='polaroid_photo' or it.count~=1 or it.metadata.photo_id~=pid then return false end
    local dest=inv:GetEmptySlot(to)
    if not dest or not inv:CanCarryItem(to,it.name,1,it.metadata) then return false end
    local md={};for k,v in pairs(it.metadata) do md[k]=v end
    md.frame_pose=pose
    local ok,added=inv:AddItem(to,it.name,1,md,dest)
    if not ok then return false end
    if not inv:RemoveItem(from,it.name,1,it.metadata,slot) then
        inv:RemoveItem(to,it.name,1,md,added.slot or dest);return false
    end
    return true,added.slot or dest
end
local function mount(s,id,expected,pid,slot,pose,take)
    local f=known[id]
    local stash=inv:GetInventory(key(id),f.owner)
    if not stash or stash.owner~=f.owner then return false,PolaroidText('cannot_open_the_frame_right_now') end
    local board,revision=boardItems(f)
    if not board or revision~=expected then return false,PolaroidText('frame_contents_changed_reopen_it') end
    if type(pid)~='string' or #pid~=36 then return false,PolaroidText('select_an_original_print') end
    local mounted=findPrint(board,pid)
    if take then
        if not mounted or not movePrint(stash.id,s,mounted.slot,pid,nil) then return false,PolaroidText('leave_one_inventory_slot_free') end
    else
        if type(pose)~='table' or not finite(pose.x) or not finite(pose.y) or not finite(pose.angle)
            or math.abs(pose.angle)>180 then return false,PolaroidText('invalid_placement_angle') end
        local size=pose.scale
        if size==nil then size=mounted and mounted.pose.scale or printScale end
        if not finite(size) or size<.20 or size>.64 then return false,PolaroidText('invalid_photo_dimensions') end
        pose={x=pose.x,y=pose.y,angle=pose.angle,scale=size,size=size}
        if not fitsBoard(pose,board,pid) then return false,PolaroidText('no_room_here_move_to_a_free_spot_on_the_backing') end
        if mounted then
            local it=inv:GetSlot(stash.id,mounted.slot)
            if not it or it.metadata.photo_id~=pid then return false,PolaroidText('the_original_has_moved') end
            it.metadata.frame_pose=pose;inv:SetMetadata(stash.id,mounted.slot,it.metadata)
        elseif type(slot)~='number' or slot%1~=0 or not movePrint(s,stash.id,slot,pid,pose) then
            return false,PolaroidText('the_print_stayed_in_place_select_it_again')
        end
    end
    layoutRevision=layoutRevision+1;refresh(f)
    local _,nextRevision=boardItems(f)
    local returned=take and inv:GetSlotWithItem(s,'polaroid_photo',{photo_id=pid},false)
    return true,nextRevision,returned and returned.slot
end
lib.callback.register('olu:frame:mount',function(s,id,...)
    if not mayEdit(s,known[id]) or not rate(s,'mount',300) then return false,PolaroidText('move_closer_to_your_frame') end
    locked[id]=true
    local called,ok,msg,slot=pcall(mount,s,id,...)
    locked[id]=nil
    if not called then print('[polaroid] frame edit failed: '..tostring(ok));return false,PolaroidText('cannot_save_the_frame_right_now') end
    return ok,msg,slot
end)
-- Archived boards leave the world immediately. Their owner can recover the
-- original photo metadata after a restart or while the owner is offline.
PolaroidFrameAdmin={}
function PolaroidFrameAdmin.list(page)
    if not schemaReady then return end
    local total=MySQL.scalar.await('SELECT COUNT(*) FROM olu_photo_frames WHERE archived=0')
    page=math.min(page,math.max(1,math.ceil(total/25)))
    local rows=MySQL.query.await('SELECT id,owner,bucket,x,y,z FROM olu_photo_frames WHERE archived=0 ORDER BY id DESC LIMIT 25 OFFSET ?',{(page-1)*25})
    return {total=total,page=page,rows=rows}
end
function PolaroidFrameAdmin.teleport(s,id)
    local f=known[id];local ped=GetPlayerPed(s)
    if not f or locked[id] or ped==0 then return false end
    SetPlayerRoutingBucket(s,f.bucket)
    local angle=math.rad(f.heading)
    SetEntityCoords(ped,f.x+math.sin(angle)*1.25,f.y-math.cos(angle)*1.25,f.z+.5,false,false,false,false)
    SetEntityHeading(ped,f.heading)
    nearby[s]=nil;TriggerClientEvent('olu:frame:refresh',s)
    return true
end
function PolaroidFrameAdmin.archive(id)
    local f=known[id]
    if not f or locked[id] then return false end
    locked[id]=true
    local ok,n=pcall(MySQL.update.await,'UPDATE olu_photo_frames SET archived=1 WHERE id=? AND archived=0',{id})
    if ok and n==1 then layoutRevision=layoutRevision+1;closeStash(f);refresh(f) end
    locked[id]=nil
    return ok and n==1
end
lib.callback.register('olu:frame:recover',function(s)
    local owner=who(s)
    if not schemaReady or not owner or not rate(s,'recover',1000) then return end
    local rows=MySQL.query.await('SELECT id FROM olu_photo_frames WHERE archived=1 AND owner=? ORDER BY id LIMIT 25',{owner})
    local count=0
    for _,row in ipairs(rows) do
        local id=row.id
        if who(s)~=owner then break end
        if not locked[id] then
            locked[id]=true
            local ok=pcall(function()
                inv:RegisterStash(key(id),PolaroidText('prints_awaiting_collection'),32,128,owner,nil,vector3(0,0,-5000))
                local stash=inv:GetInventory(key(id),owner)
                if not stash then return end
                for slot,it in pairs(stash.items) do
                    if movePrint(stash.id,s,slot,it.metadata.photo_id,nil) then count=count+1 end
                end
                local remaining=inv:GetInventoryItems(key(id),owner)
                if remaining and not next(remaining) then MySQL.update.await('DELETE FROM olu_photo_frames WHERE id=? AND archived=1',{id}) end
            end)
            locked[id]=nil
            if not ok then break end
        end
    end
    return count,MySQL.scalar.await('SELECT 1 FROM olu_photo_frames WHERE archived=1 AND owner=? LIMIT 1',{owner})~=nil
end)
AddEventHandler('playerDropped',function() cooldown[source]=nil;nearby[source]=nil;requests[source]=nil end)
AddEventHandler('onResourceStop',function(name)
    if name==GetCurrentResourceName() then for _,f in pairs(known) do if f.registered then closeStash(f) end end end
end)
