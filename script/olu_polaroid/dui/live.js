'use strict';
const feed=document.querySelector('#feed').getContext('2d',{alpha:false});
const hud=document.querySelector('#hud').getContext('2d');
let freezeUntil=0,session=0, stopped=0, pending=null, busy=false, lastSeq=0, drops=0, painted=0, received=0, lastReport=0, hudOn;
// Two private frame buffers, not two more DOM layers. Settle the LCD response after 90 ms.
const buffers=window.PolaroidLCD&&!window.PolaroidLCD.remote?[0,1].map(()=>{const c=document.createElement('canvas');c.width=320;c.height=240;return c.getContext('2d')}):null;
let front=0,hasPrev=false,settle;
function expose(img,sx,sy,sw,sh){
  if(!buffers){feed.drawImage(img,sx,sy,sw,sh,0,0,320,240);return}
  clearTimeout(settle);const old=buffers[front].canvas;front=1-front;const dest=buffers[front];dest.drawImage(img,sx,sy,sw,sh,0,0,320,240);feed.drawImage(dest.canvas,0,0);
  if(hasPrev){feed.globalAlpha=.10;feed.drawImage(old,0,0);feed.globalAlpha=1;settle=setTimeout(()=>feed.drawImage(dest.canvas,0,0),90)}hasPrev=true;
}
function drawHud(on){
  if(hudOn===on)return;hudOn=on;if(!window.PolaroidLCD)hud.clearRect(0,0,512,384);
}
function drain(){
  if(busy||!pending)return;busy=true;const f=pending;pending=null;
  const img=new Image();const release=()=>{img.onload=img.onerror=null;img.src='';busy=false;drain()};
  img.onerror=release;
  img.onload=()=>{try{
    if(f.session!==session||pending||performance.now()<freezeUntil){drops++;return}
    const w=img.naturalWidth,h=img.naturalHeight,sh=Math.min(h*f.crop,w*.82*.75),sw=sh*4/3;
    expose(img,(w-sw)/2,h*.025,sw,sh);painted++;
    const now=performance.now();if(now-lastReport>=1000){lastReport=now;
      fetch('https://olu_polaroid/feedSample',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({session,stamp:f.stamp,seq:f.seq,received,painted,drops,w,h,heap:performance.memory?.usedJSHeapSize||0})}).catch(()=>{});
    }
  }finally{release()}};img.src=f.data;
}
window.addEventListener('message',({data:m})=>{
  if(window.PolaroidLCD?.remote)return;
  if(m.type==='shutter'){clearTimeout(settle);pending=null;freezeUntil=performance.now()+300;return}
  if(m.type==='sleep'){stopped=Math.max(stopped,m.session);if(m.session>=session){clearTimeout(settle);hasPrev=false;session=0;pending=null;drawHud(false);feed.fillRect(0,0,320,240)}return}
  if(m.type!=='frame'||m.session<=stopped||m.session<session)return;
  if(session!==m.session){session=m.session;lastSeq=0;received=painted=drops=0;drawHud(true)}
  if(m.seq<=lastSeq)return;lastSeq=m.seq;received++;if(pending)drops++;pending=m;drain();
});
