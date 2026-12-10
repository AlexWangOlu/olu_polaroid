'use strict';
// LCD controller. No font engine, continuous paint loop, or clock in the observer page.
window.PolaroidLCD=(()=>{
 const $=s=>document.querySelector(s), cv=$('#hud'), ctx=cv.getContext('2d'), feed=$('#feed'), fc=feed.getContext('2d',{alpha:false});
 const q=new URLSearchParams(location.search), remote=q.has('slot'), W=512,H=384;
 const ghost=document.createElement('canvas');ghost.width=W;ghost.height=H;const gc=ghost.getContext('2d');
 const ink='#bed0b8',dim='#647660',dark='#19251f';let st=null,key='',ghostTimer,blinkTimer,phase=0,awake=false,revision=0,thumb='',pic=null,thumbSeq=0;
 const glyph={U:['101','101','101','101','111'],O:['111','101','101','101','111'],S:['111','100','111','001','111'],X:['101','101','010','101','101'],C:['111','100','100','100','111'],B:['110','101','110','101','110'],D:['110','101','101','101','110'],E:['111','100','110','100','111'],V:['101','101','101','101','010'],L:['100','100','100','100','111'],A:['010','101','111','101','101'],T:['111','010','010','010','010'],'-':['000','000','111','000','000'],'+':['000','010','111','010','000']};
 function dots(c,t,x,y,k){for(const ch of t){const g=glyph[ch];if(g)g.forEach((row,j)=>[...row].forEach((b,i)=>{if(b==='1')c.fillRect(x+i*k,y+j*k,k,k)}));x+=4*k}}
 const bars=[[2,0,8,2],[10,2,2,7],[10,11,2,7],[2,18,8,2],[0,11,2,7],[0,2,2,7],[2,9,8,2]];const masks=[63,6,91,79,102,109,125,7,127,111];
 function digit(c,n,x,y,k){bars.forEach(([a,b,w,h],i)=>{if(masks[n]&(1<<i))c.fillRect(x+a*k,y+b*k,w*k,h*k)})}
 function corners(c,x,y,w,h){for(const [a,b,dx,dy] of [[x,y,1,1],[x+w,y,-1,1],[x,y+h,1,-1],[x+w,y+h,-1,-1]]){c.fillRect(a,b,13*dx,2*dy);c.fillRect(a,b,2*dx,11*dy)}}
 function bolt(c,x,y){c.beginPath();for(const [i,[a,b]] of [[12,0],[3,13],[10,13],[6,24],[22,8],[14,8],[18,0]].entries())i?c.lineTo(x+a,y+b):c.moveTo(x+a,y+b);c.closePath();c.fill()}
 function base(){ctx.clearRect(0,0,W,H);if(!awake||!st)return;
  const c=ctx;c.fillStyle=dark;c.fillRect(0,0,W,47);c.fillRect(0,H-39,W,39);c.fillStyle=dim;c.fillRect(0,46,W,1);c.fillRect(0,345,W,1);
  c.fillStyle=ink;let x=13;for(const ch of st.stock){if(/\d/.test(ch)){digit(c,+ch,x,9,1.4);x+=21}else{dots(c,ch,x,12,4);x+=17}}
  c.strokeStyle=dim;c.lineWidth=2;c.strokeRect(322,17,30,12);c.fillStyle=dim;c.fillRect(353,20,3,6);c.fillStyle=ink;for(let i=0;i<(st.low?1:3);i++)c.fillRect(326+i*8,20,5,6);
  // Stacked paper silhouette and the mechanical number of sheets remaining.
  c.strokeStyle=ink;c.strokeRect(373,17,16,15);c.fillRect(376,35,17,2);c.fillRect(392,21,2,15);digit(c,st.remaining,411,4,1.95);
  c.fillStyle=st.flash==='charging'&&(remote||phase%2)?dim:ink;bolt(c,11,352);if(st.flash==='off'){c.fillStyle=ink;c.strokeStyle=ink;c.lineWidth=2;c.beginPath();c.moveTo(11,375);c.lineTo(35,351);c.stroke()}
  c.fillStyle=dim;dots(c,'EV',209,359,2);for(let i=-2;i<=2;i++){let a=253+(i+2)*48;const sel=st.dial===i;c.fillStyle=sel?ink:dim;if(sel){c.strokeStyle=ink;c.strokeRect(a-7,351,37,26)}if(i)dots(c,i<0?'-':'+',a-2,359,2);digit(c,Math.abs(i),a+(i?9:5),356,.8)}
  c.fillStyle='#b5c6ae';corners(c,12,57,487,277);
  if(st.near&&(remote||phase%2===0||phase>=4)){c.fillStyle=dark;c.fillRect(226,155,55,62);c.fillStyle=ink;for(const [a,b,w,h] of [[12,21,5,17],[19,9,5,28],[26,4,5,32],[33,10,5,27],[40,18,5,21],[16,32,27,14],[21,45,17,7]])c.fillRect(226+a,155+b,w,h)}
  if(st.low&&(remote||phase%2===0)){const x=st.near?294:232;c.fillStyle=dark;c.fillRect(x-4,179,52,30);c.strokeStyle=ink;c.strokeRect(x,183,36,18);c.fillStyle=ink;c.fillRect(x+38,188,4,8);c.fillRect(x+4,187,6,10)}
 }
 function stopBlink(){clearTimeout(blinkTimer);phase=0}
 function blink(){if(remote||!awake||!st)return;if(!(st.low||st.flash==='charging'||(st.near&&phase<4)))return;blinkTimer=setTimeout(()=>{phase++;base();blink()},360)}
 function state(s){if(!s)return;const k=JSON.stringify([s.stock,s.remaining,s.dial,s.low,s.near,s.flash]);if(k===key&&awake)return;
  const previous=awake&&st;gc.clearRect(0,0,W,H);if(previous)gc.drawImage(cv,0,0);clearTimeout(ghostTimer);stopBlink();key=k;st=s;awake=true;
  document.body.style.setProperty('--power',s.low?'.49':'.75');document.body.style.setProperty('--gain',String(1+s.dial*.025));base();if(previous){ctx.globalAlpha=.15;ctx.drawImage(ghost,0,0);ctx.globalAlpha=1;ghostTimer=setTimeout(base,90)}blink();
 }
 function photo(data){if(!remote||thumb===data)return;thumb=data;const id=++thumbSeq;fc.fillStyle='#27362f';fc.fillRect(0,0,320,240);if(pic){pic.onload=pic.onerror=null;pic.src='';pic=null}if(!data)return;pic=new Image();const im=pic;im.onload=()=>{if(id===thumbSeq){fc.drawImage(im,64,24,192,192)}im.onload=im.onerror=null;im.src='';if(pic===im)pic=null};im.onerror=()=>{im.onload=im.onerror=null;im.src='';if(pic===im)pic=null};im.src=data}
 function sleep(){awake=false;key='';st=null;clearTimeout(ghostTimer);stopBlink();base();photo('');revision++}
 const post=(n,data)=>fetch('https://olu_polaroid/'+n,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)}).catch(()=>{});
 window.addEventListener('message',({data:m})=>{if(m.type==='lcd'){state(m.state);if(remote)photo(m.thumb||'')}else if(m.type==='sleep')sleep();else if(m.type==='shutter'&&!remote&&awake){
   // Freeze a clean square from the feed layer, excluding every LCD segment and the scan itself.
   const c=document.createElement('canvas');c.width=c.height=128;c.getContext('2d').drawImage(feed,40,0,240,240,0,0,128,128);post('thumb',{id:m.id,data:c.toDataURL('image/jpeg',.60)});
   const el=$('#scan');el.classList.remove('trip');void el.offsetWidth;el.classList.add('trip');
 }});post('lcdReady',{slot:Number(q.get('slot')||0)});return {sleep,remote};
})();
