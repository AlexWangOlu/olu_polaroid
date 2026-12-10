// Session-only pack state; this phase does not grant inventory items or persist a photograph.
const cameras=new Map(),views=new Map(),throttles=new Map(), stocks=new Set(['600C','600B','DUO','SX70']);
const fresh=()=>({up:false,remaining:8,stock:'600C',dial:0,power:100,flashOn:true,charge:0,shotAt:0,token:0,thumb:'',revision:0,picRev:0,lastTick:Date.now()});
function entry(id){if(!cameras.has(id))cameras.set(id,fresh());return cameras.get(id)}
function state(c){return {model:c.model||'classic',stock:c.stock,remaining:c.remaining,dial:c.dial,low:c.power<=20,flash:!c.flashOn?'off':c.charge?'charging':'ready'}}
function dirty(id,c){c.revision++;emitNet('olu:camera:self',id,state(c))}
function permit(id,name,ms){if(!throttles.has(id))throttles.set(id,{});let t=throttles.get(id),n=Date.now();if(n-(t[name]||0)<ms)return false;t[name]=n;return true}
onNet('olu:camera:wear',(up,model)=>{const id=Number(global.source);if(typeof up!=='boolean'||(up&&!permit(id,'up',300)))return;const c=entry(id);if(c.up===up)return;c.up=up;if(up)c.model=['slr','pocket'].includes(model)?model:'classic';c.lastTick=Date.now();dirty(id,c)});
onNet('olu:camera:dial',n=>{const id=Number(global.source),c=cameras.get(id);if(!c?.up||!Number.isInteger(n)||Math.abs(n)>2||!permit(id,'dial',45)||c.dial===n)return;c.dial=n;dirty(id,c)});
onNet('olu:camera:flash',()=>{const id=Number(global.source),c=cameras.get(id);if(!c?.up||!permit(id,'flash',250))return;c.flashOn=!c.flashOn;dirty(id,c)});
// Server-only hooks. SQL/file commit, not a client event, authorizes the decrement and thumbnail.
global.exports('ExposureSettings',id=>{const c=cameras.get(Number(id));return c?.up&&c.power>0&&(!c.flashOn||!c.charge)&&Date.now()-c.shotAt>=1200?{ev:c.dial,flash:c.flashOn,model:c.model}:false});
global.exports('PackSync',(id,stock,remaining,thumb,shot)=>{id=Number(id);const c=entry(id);c.stock=stock;c.remaining=remaining;if(typeof thumb==='string'&&c.thumb!==thumb){c.thumb=thumb;c.picRev++}if(shot){c.shotAt=Date.now();c.charge=c.flashOn?Date.now()+2400:0;c.power=Math.max(0,c.power-(c.flashOn?4:1))}dirty(id,c)});
function players(){const a=[];for(let i=0;i<GetNumPlayerIndices();i++){const id=Number(GetPlayerFromIndex(i)),p=GetPlayerPed(String(id));if(p&&DoesEntityExist(p))a.push({id,pos:GetEntityCoords(p),bucket:GetPlayerRoutingBucket(String(id))})}return a}
setInterval(()=>{const now=Date.now();let active=false;for(const [id,c] of cameras){if(c.charge&&now>=c.charge){c.charge=0;dirty(id,c)}if(c.up){active=true;const before=c.power>20;c.power=Math.max(0,c.power-(now-c.lastTick)/90000);if(before!==(c.power>20))dirty(id,c)}c.lastTick=now}
 if (!active) {
   for (const [viewer, old] of views) for (const id of old.keys()) emitNet('olu:camera:leave',viewer,id);
   views.clear();
   return;
 }
 const all=players(),cells=new Map();
 const key=(bucket,x,y)=>bucket+':'+x+':'+y;
 for (const p of all) {
   if (!cameras.get(p.id)?.up) continue;
   const k=key(p.bucket,Math.floor(p.pos[0]/15),Math.floor(p.pos[1]/15));
   if (!cells.has(k)) cells.set(k,[]);
   cells.get(k).push(p);
 }
 for (const me of all) {
   const old=views.get(me.id),near=[];
   const x=Math.floor(me.pos[0]/15),y=Math.floor(me.pos[1]/15);
   for(let dx=-1;dx<=1;dx++) for(let dy=-1;dy<=1;dy++) {
     const cell=cells.get(key(me.bucket,x+dx,y+dy));
     if(!cell) continue;
     for(const p of cell) {
       if(p.id===me.id) continue;
       const d=(p.pos[0]-me.pos[0])**2+(p.pos[1]-me.pos[1])**2+(p.pos[2]-me.pos[2])**2;
       if(d>225) continue;
       let at=near.findIndex(n=>d<n.d || (d===n.d && p.id<n.id));
       if(at<0) at=near.length;
       if(at<3){near.splice(at,0,{id:p.id,d});if(near.length>3) near.pop();}
     }
   }
   if(old) for(const id of old.keys()) if(!near.some(p=>p.id===id)) emitNet('olu:camera:leave',me.id,id);
   if(!near.length){views.delete(me.id);continue;}
   const next=new Map();
   for(const {id} of near) {
     const c=cameras.get(id),prev=old?.get(id);
     if(prev?.rev!==c.revision) emitNet('olu:camera:observe',me.id,id,state(c),prev?.pic===c.picRev?false:c.thumb);
     next.set(id,{rev:c.revision,pic:c.picRev});
   }
   views.set(me.id,next);
 }
},350);
onNet('olu:camera:inspect',()=>{const id=Number(global.source);if(!permit(id,'inspect',1500))return;const c=entry(id);emitNet('olu:camera:inspectSelf',id,state(c),c.thumb)});
on('playerDropped',()=>{const id=Number(global.source);cameras.delete(id);views.delete(id);throttles.delete(id)});
