local R=GetCurrentResourceName();local cam=exports[R];local inv=exports.ox_inventory
local busy,permits,nextAt,grips={}, {}, {}, {};local ready=false
local stocks={polaroid_film_600_color='600C',polaroid_film_600_bw='600B',polaroid_film_duotone='DUO',polaroid_film_sx70='SX70'}
local function hasCamera(s,model) return inv:Search(s,'count',PolaroidModels[model].item)>0 end
local wallIndex=PolaroidSpatialIndex()
local D_PULL_MIN=PolaroidD.holdMs+PolaroidD.pullMs-150 -- network jitter allowance
local function citizen(s) local p=exports.qbx_core:GetPlayer(s);return p and p.PlayerData.citizenid end
local function guard(s,k,ms) local now=GetGameTimer();local t=nextAt[s] or {};nextAt[s]=t;if (t[k] or 0)>now then return false end;t[k]=now+ms;return true end
local function serial(s,f) local who=citizen(s);if not ready or not who or busy[who] then return end;busy[who]=true;local ok,e=pcall(f,who);busy[who]=nil;if not ok then print('[polaroid:D] storage action failed: '..tostring(e):sub(1,180)) end end
local function pack(who) MySQL.update.await('INSERT IGNORE INTO olu_film_packs(citizen) VALUES(?)',{who});return MySQL.single.await('SELECT * FROM olu_film_packs WHERE citizen=?',{who}) end
local function row(id) if type(id)=='string' and #id==36 then return MySQL.single.await('SELECT * FROM olu_film_prints WHERE id=?',{id}) end end
local function payload(r) if not r then return end;local image=cam:FilmRead(r.id,false);if not image then return end;return {model=r.camera_model or 'classic',look=r.film_look or 0,id=r.id,image=image,ink=cam:FilmInk(r.id,false),stock=r.stock,frameId=r.frame_id,ev=r.ev,ageMs=math.max(0,(os.time()-tonumber(r.taken_at))*1000),durationMs=r.duration_ms} end
-- On this artifact reassembled latent client events report source 0. Authorize
-- only the expected event and photo ID through a small, ordinary server event.
local function deliver(kind,s,ph,...)
 TriggerClientEvent('olu:film:incoming',s,kind,ph.id)
 TriggerLatentClientEvent('olu:film:'..kind,s,250000,ph,...)
end
local function sync(s,who,restore) local p=pack(who);if citizen(s)~=who then return end;cam:PackSync(s,p.stock,p.remaining,p.last_photo and cam:FilmRead(p.last_photo,true) or '',false);if restore and p.pending then local ph=payload(row(p.pending));if ph then deliver('slot',s,ph,true) end end end
MySQL.ready(function() local ddl=assert(LoadResourceFile(R,'sql/install.sql'));for q in ddl:gmatch('([^;]+);') do MySQL.query.await(q) end;for _,wall in ipairs(MySQL.query.await("SELECT id,bucket,x,y,z,nx,ny,nz FROM olu_film_prints WHERE location='wall'")) do wallIndex.put(wall) end;ready=true end)
RegisterNetEvent('olu:camera:wear',function(up) local s=source;if up==true and guard(s,'restore',400) then serial(s,function(w) sync(s,w,true) end) elseif up==false then permits[s]=nil end end)
RegisterNetEvent('olu:film:request',function(nonce,thermal,model,look)
 model=model or 'classic';look=look or 0;local body=PolaroidModels[model];if not body then return end;local allowed=false;for _,v in ipairs(body.filters) do if look==v then allowed=true end end;if not allowed then return end
 local s=source;if type(nonce)~='number' or nonce%1~=0 or nonce<1 or nonce>2147483647 or not guard(s,'shot',1200) then return end
 serial(s,function(w) local p=pack(w);local settings=cam:ExposureSettings(s);local reason
  if citizen(s)~=w then return
  elseif not hasCamera(s,model) then reason=PolaroidText('missing_from_inventory')..body.title..'。'
  elseif p.pending then reason=PolaroidText('take_the_previous_print_first')
  elseif p.remaining<1 then reason=PolaroidText('out_of_film_load_a_new_pack')
  elseif not settings or settings.model~=model then reason=PolaroidText('camera_is_not_ready')
  elseif tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM olu_film_prints WHERE author=?',{w}))>=500 then reason=PolaroidText('photo_storage_is_full') end
  if reason then TriggerClientEvent('olu:camera:tripRejected',s,nonce,reason);return end
  local temp=thermal==-1 and -1 or thermal==1 and 1 or 0;permits[s]={model=model,look=look,who=w,n=nonce,ends=GetGameTimer()+12000,ev=settings.ev,temp=temp};TriggerClientEvent('olu:film:upload',s,nonce)
 end)
end)
RegisterNetEvent('olu:film:commit',function(n,image,thumb)
 local s=source;local t=permits[s];if not t or t.n~=n then return end;permits[s]=nil;if t.ends<GetGameTimer() or type(image)~='string' or #image>365000 or type(thumb)~='string' or #thumb>24600 then return end
 serial(s,function(w) if w~=t.who then return end;local p=pack(w);local settings=cam:ExposureSettings(s);if citizen(s)~=w or not settings or settings.model~=t.model or not hasCamera(s,t.model) or p.pending or p.remaining<=0 then TriggerClientEvent('olu:camera:tripRejected',s,n);return end
  local id=cam:FilmWrite(image,thumb);if not id then TriggerClientEvent('olu:camera:tripRejected',s,n);return end
  local duration=math.floor(1000*PolaroidD.developSeconds*(t.temp<0 and PolaroidD.coldFactor or t.temp>0 and PolaroidD.warmFactor or 1));local stamp=os.time()
  local ok=MySQL.transaction.await({{query='INSERT INTO olu_film_prints(id,author,stock,frame_id,ev,taken_at,duration_ms,camera_model,film_look) VALUES(?,?,?,?,?,?,?,?,?)',values={id,w,p.stock,PolaroidModels[t.model].frame,t.ev,stamp,duration,t.model,t.look}},{query='UPDATE olu_film_packs SET remaining=remaining-1,pending=?,last_photo=? WHERE citizen=?',values={id,id,w}}});if not ok then cam:FilmRollback(id);TriggerClientEvent('olu:camera:tripRejected',s,n);return end
  if citizen(s)==w then cam:PackSync(s,p.stock,p.remaining-1,cam:FilmRead(id,true),true);TriggerClientEvent('olu:camera:tripOK',s,id,n,duration) end
 end)
end)
RegisterNetEvent('olu:film:grip',function(id) local s=source;if not ready or type(id)~='string' or #id~=36 or not guard(s,'grip',350) then return end;local w=citizen(s);if not w then return end
 if MySQL.scalar.await('SELECT pending FROM olu_film_packs WHERE citizen=?',{w})==id and citizen(s)==w then grips[s]={id=id,who=w,at=GetGameTimer()} end end)
RegisterNetEvent('olu:film:ungrip',function() grips[source]=nil;wallViews[source]=nil end)
RegisterNetEvent('olu:film:pull',function(id)
 local s=source;local g=grips[s];grips[s]=nil;if not g or g.id~=id or GetGameTimer()-g.at<D_PULL_MIN or GetGameTimer()-g.at>5000 or not guard(s,'pull',900) then return end;serial(s,function(w) if w~=g.who then return end;local p=pack(w);if p.pending~=id then return end;local r=row(id);if not r or os.time()-tonumber(r.taken_at)<2 then return end
  local md={photo_id=id,film_stock=r.stock,camera_model=r.camera_model,film_look=r.film_look,taken_at=r.taken_at,description=(PolaroidModels[r.camera_model] or PolaroidModels.classic).title..' · '..r.stock..' · '..(PolaroidLooks[r.film_look] or PolaroidLooks[0])..' / '..id:sub(1,8)}
  if citizen(s)~=w then return end;local has=inv:GetSlotWithItem(s,'polaroid_photo',{photo_id=id},false)
  if not has then if r.location~='slot' or not inv:CanCarryItem(s,'polaroid_photo',1,md) then return end
    if MySQL.update.await("UPDATE olu_film_prints SET location='claiming' WHERE id=? AND location='slot'",{id})~=1 then return end
    if citizen(s)~=w or not inv:AddItem(s,'polaroid_photo',1,md) then MySQL.update.await("UPDATE olu_film_prints SET location='slot' WHERE id=?",{id});return end
  end
  if not inv:PersistFilmInventory(s) then return end
  if MySQL.transaction.await({{query="UPDATE olu_film_prints SET location='item' WHERE id=?",values={id}},{query='UPDATE olu_film_packs SET pending=NULL WHERE citizen=? AND pending=?',values={w,id}}}) and citizen(s)==w then TriggerClientEvent('olu:film:hand',s,id) end
 end)
end)
RegisterNetEvent('olu:film:reload',function(slot)
 local s=source;if type(slot)~='number' or not guard(s,'reload',1300) then return end;serial(s,function(w) local p=pack(w);local it=inv:GetSlot(s,slot);local stock=it and stocks[it.name];if not stock or p.pending or citizen(s)~=w or not inv:RemoveItem(s,it.name,1,nil,slot) then return end
  local ok,result=pcall(MySQL.update.await,'UPDATE olu_film_packs SET stock=?,remaining=8 WHERE citizen=?',{stock,w});if not ok then inv:AddItem(s,it.name,1,it.metadata);return end;sync(s,w,false);TriggerClientEvent('olu:film:waste',s)
 end)
end)
local function hasItem(s,id) return type(id)=='string' and #id==36 and inv:GetSlotWithItem(s,'polaroid_photo',{photo_id=id},false) end
local function cleanInk(d)
 if type(d)~='table' or type(d.signature)~='string' or #d.signature>96 or d.signature:find('%c') then return end
 local letters=utf8.len(d.signature)
 if not letters or letters>24 or type(d.date)~='string' or type(d.strokes)~='table' then return end
 if d.date~='' then
  local y,m,day=d.date:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
  y,m,day=tonumber(y),tonumber(m),tonumber(day)
  if not y or y<1 or m<1 or m>12 then return end
  local leap=y%4==0 and (y%100~=0 or y%400==0)
  if day<1 or day>({31,leap and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m] then return end
 end
 local result={signature=d.signature,date=d.date,strokes={}}
 if d.textArea~=nil and d.textArea~='margin' and d.textArea~='image' then return end
 result.textArea=d.textArea
 if #d.strokes>24 then return end
 local points=0
 for _,stroke in ipairs(d.strokes) do
  if type(stroke)~='table' or (stroke.pen~='black' and stroke.pen~='white') or type(stroke.xy)~='table' then return end
  local n=#stroke.xy
  if n<2 or n%2~=0 or n>280 then return end
  points=points+n/2;if points>900 then return end
  local xy={}
  for i=1,n do local v=stroke.xy[i];if type(v)~='number' or v%1~=0 or v<0 or v>1023 then return end;xy[i]=v end
  if stroke.space~=nil and stroke.space~='paper' then return end
  result.strokes[#result.strokes+1]={pen=stroke.pen,space=stroke.space,xy=xy}
 end
 return result
end
lib.callback.register('olu:film:ink',function(s,id,version,d)
 if not ready or not guard(s,'ink',350) or not hasItem(s,id) then return false,PolaroidText('hold_the_original_print_first') end
 if type(version)~='number' or version<0 or version%1~=0 then return false,PolaroidText('invalid_photo_version') end
 local ink=cleanInk(d);if not ink then return false,PolaroidText('signature_date_or_strokes_exceed_the_allowed_limits') end
 local saved=cam:FilmWriteInk(id,version,ink)
 if not saved then return false,PolaroidText('this_print_changed_pick_it_up_again_to_edit_it') end
 return saved
end)
RegisterNetEvent('olu:film:view',function(slot,page) local s=source;if not ready or type(slot)~='number' or not guard(s,'view',450) then return end;local it=inv:GetSlot(s,slot);if not it then return end
 if it.name=='polaroid_album' then TriggerClientEvent('olu:book:read',s,slot);return end
 if it.name=='polaroid_photo' then local ph=payload(row(it.metadata.photo_id));if ph then deliver('view',s,ph,slot,1,1,false) end end
end)
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<20000 end
RegisterNetEvent('olu:film:wall',function(id,x,y,z,nx,ny,nz) local s=source;if not guard(s,'wall',1000) then return end;for _,v in ipairs({x,y,z,nx,ny,nz}) do if not finite(v) then return end end
 if not (finite(x) and finite(y) and finite(z) and finite(nx) and finite(ny) and finite(nz)) or math.abs(nz)>.35 or math.abs(nx*nx+ny*ny+nz*nz-1)>.05 then return end
 serial(s,function(w) local pos=GetEntityCoords(GetPlayerPed(s));if #(pos-vector3(x,y,z))>3 then return end;local it=hasItem(s,id);if not it then return end;local bucket=GetPlayerRoutingBucket(s)
  if not inv:RemoveItem(s,'polaroid_photo',1,it.metadata,it.slot) then return end;local ok,count=pcall(MySQL.update.await,"UPDATE olu_film_prints SET location='wall',bucket=?,x=?,y=?,z=?,nx=?,ny=?,nz=? WHERE id=? AND location='item'",{bucket,x,y,z,nx,ny,nz,id});if not ok or count~=1 then inv:AddItem(s,'polaroid_photo',1,it.metadata);return end;wallIndex.put({id=id,bucket=bucket,x=x,y=y,z=z,nx=nx,ny=ny,nz=nz});inv:PersistFilmInventory(s);TriggerClientEvent('olu:film:stow',s,id)
 end)
end)
local wallViews={}
function PolaroidSyncWalls(s)
    if not ready then return end
    local ped=GetPlayerPed(s)
    if ped==0 then return end
    local bucket=GetPlayerRoutingBucket(s)
    local rows=wallIndex.closest(bucket,GetEntityCoords(ped),12,3)
    local ids={tostring(bucket)}
    for _,wall in ipairs(rows) do ids[#ids+1]=wall.id end
    local signature=table.concat(ids,':')
    if wallViews[s]~=signature then
        wallViews[s]=signature
        TriggerClientEvent('olu:film:walls',s,rows)
    end
end
RegisterNetEvent('olu:film:walls',function()
    if guard(source,'walls',1000) then PolaroidSyncWalls(source) end
end)
RegisterNetEvent('olu:film:wallImage',function(id) local s=source;if not ready or not guard(s,'wallImage',220) then return end;local w=citizen(s);local r=row(id);if not r or r.location~='wall' or r.bucket~=GetPlayerRoutingBucket(s) then return end;local pos=GetEntityCoords(GetPlayerPed(s));if #(pos-vector3(r.x,r.y,r.z))>13 or citizen(s)~=w then return end;local ph=payload(r);if ph then deliver('wallImage',s,ph) end end)
exports('GetPhotoById',function(id) return payload(row(id)) end) -- server-only, callers are trusted resources
AddEventHandler('playerDropped',function() permits[source]=nil;nextAt[source]=nil;grips[source]=nil end)
