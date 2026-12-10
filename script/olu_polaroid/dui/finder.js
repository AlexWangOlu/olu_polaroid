'use strict';
(()=>{
 const paper=new URLSearchParams(location.search).has('paper'),cv=document.createElement('canvas');document.body.append(cv);
 Object.assign(cv.style,{position:'fixed',inset:0,width:'100vw',height:'100vh',pointerEvents:'none'});
 const c=cv.getContext('2d'),post=(k,d)=>fetch('https://olu_polaroid/'+k,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(d)}).catch(()=>{});
 const decode=src=>new Promise((ok,bad)=>{const im=new Image();im.onload=()=>{im.onload=im.onerror=null;ok(im)};im.onerror=()=>{im.onload=im.onerror=null;bad(Error('image decode'))};im.src=src});
 if(paper){const surface=new URLSearchParams(location.search).get('surface')||'proof',bare=surface==='image';cv.width=bare?512:800;cv.height=bare?622:971;
   const dev=document.createElement('canvas');dev.width=dev.height=512;const dc=dev.getContext('2d');let gen=0,timer,key;
   window.addEventListener('message',async({data:m})=>{if(m.type==='sleep'){gen++;key=null;clearTimeout(timer);return}if(m.type!=='paper')return;const p=m.photo,stamp=p.id+'@'+(p.ink?.version||0);if(stamp===key)return;clearTimeout(timer);const n=++gen;key=stamp;const start=performance.now();try{const im=await decode(p.image);function draw(){if(n!==gen)return;const elapsed=p.ageMs+(performance.now()-start),progress=Math.min(1,elapsed/Math.max(1,p.durationMs));Chemistry.paint(dc,im,progress);FilmFrames.draw(c,dev,p);if(progress<1)timer=setTimeout(draw,400);else im.src=''}draw();if(n===gen&&!bare)post('paperPainted',{id:p.id})}catch{if(n===gen)key=null}});post('paperReady',{surface});return}
 let guide=null,guideId=0;let st,review=false,exposing=false,flash=false,flashTimer,flashAt=0,warningStart=0,warnTimer;
 let proof=null;
 async function proofLook(session){
   if(!session.scene||!st)return;
   const look=st.look;
   if(session.look===look)return;
   session.look=look;
   const version=++session.version,settings={...session.settings,look};
   try{
     const image=look===0?session.original:await Darkroom.print(session.scene,settings,null,true,true);
     if(proof!==session||session.version!==version)return;
     session.filtered=image;session.name=st.lookName;
     if(!session.ready){session.ready=true;post('proofReady',{id:session.id,ok:true})}
     render();
   }catch{if(proof===session&&session.version===version)post('proofReady',{id:session.id,ok:false})}
 }
 function drawProof(x,y,size,ui){
   const half=size/2;
   c.fillStyle='#141613';c.fillRect(0,0,cv.width,cv.height);
   c.drawImage(proof.original,0,0,256,512,x,y,half,size);
   c.drawImage(proof.filtered,256,0,256,512,x+half,y,half,size);
   c.fillStyle='#e9e3d3';c.fillRect(x+half-ui,y,2*ui,size);
   c.font=(18*ui)+'px sans-serif';c.textAlign='center';
   c.fillText(PolaroidText('original'),x+size*.25,y+size+25*ui);
   c.fillText(proof.name||PolaroidText('filter'),x+size*.75,y+size+25*ui);
   c.textAlign='start';
 }
 function render(){const w=innerWidth,h=innerHeight;if(cv.width!==w)cv.width=w;if(cv.height!==h)cv.height=h;c.clearRect(0,0,w,h);if(!st||exposing)return;
   const ui=Math.max(.65,Math.min(1.4,w/1600,h/900)),white='#f4f1e7';
   if(review)return;
   const {x,y,size}=FilmFrames.aperture(w,h),k=Math.round(27*ui);
   if(proof?.filtered){drawProof(x,y,size,ui);return}
   c.fillStyle='rgba(9,14,13,.32)';c.fillRect(0,0,x,h);c.fillRect(x+size,0,w-x-size,h);c.fillRect(x,0,size,y);c.fillRect(x,y+size,size,h-y-size);
   if(guide && st.model==='slr' && st.layer)c.drawImage(guide,x,y,size,size);
   if(st.split){
     const half=size/2;
     if(st.layer && guide)c.drawImage(guide,0,0,guide.width/2,guide.height,x,y,half,size);
     else {c.fillStyle='rgba(12,14,15,.58)';c.fillRect(st.layer?x:x+half,y,half,size)}
     c.fillStyle='#efe6cf';c.fillRect(x+half-ui,y,2*ui,size);
   }
   const alpha=st.low?.16:0;if(alpha||st.dial){c.fillStyle=st.dial>0&&!st.low?`rgba(249,244,225,${.018*st.dial})`:`rgba(0,0,0,${alpha+.025*Math.abs(st.dial)})`;c.fillRect(x,y,size,size)}
   c.strokeStyle=white;c.lineWidth=Math.max(1,2*ui);c.shadowColor='#111';c.shadowBlur=0;for(const [a,b,dx,dy] of [[x,y,1,1],[x+size,y,-1,1],[x,y+size,1,-1],[x+size,y+size,-1,-1]]){c.beginPath();c.moveTo(a+k*dx,b);c.lineTo(a,b);c.lineTo(a,b+k*dy);c.stroke()}
   c.beginPath();c.arc(w/2,h/2,7*ui,0,2*Math.PI);c.stroke();c.shadowBlur=0;
   if(st.model==='pocket'){
    // Colour-strip instant finder, timer lamp and oversized countdown.
    const px=x+size-170*ui,py=y+16*ui;c.fillStyle='#382b29';c.fillRect(px,py,153*ui,42*ui);
    ['#f26a53','#edab54','#e3db8b','#70ad92','#719bb9'].forEach((t,i)=>{c.fillStyle=t;c.fillRect(px+31*i*ui,py,31*ui,5*ui)});
    c.fillStyle='#fff0d6';Segments.text(c,'POCKET / '+st.remaining,px+8*ui,py+13*ui,1.55*ui);
    if(st.tile){
      const sx=x+size-123*ui, sy=y+65*ui;
      for(let i=0;i<4;i++){const xx=sx+(i%2)*48*ui, yy=sy+Math.floor(i/2)*25*ui;
        c.fillStyle=i===st.tile-1?'#f5b765':i<st.tile-1?'#92baa1':'#504743';c.fillRect(xx,yy,44*ui,22*ui);
        c.fillStyle=i<st.tile?'#292522':'#ece3cf';Segments.text(c,String(i+1),xx+17*ui,yy+4*ui,1.25*ui);
      }
    }
    if(st.timer){c.fillStyle='#ffb257';Segments.text(c,st.seconds>0?String(st.seconds):'TIMER',w/2-25*ui,h/2-90*ui,st.seconds>0?5*ui:1.6*ui)}
   }else if(st.model==='slr'){
    c.strokeStyle='rgba(222,202,154,.5)';c.lineWidth=1;for(const f of [1/3,2/3]){c.beginPath();c.moveTo(x+size*f,y);c.lineTo(x+size*f,y+size);c.moveTo(x,y+size*f);c.lineTo(x+size,y+size*f);c.stroke()}
    c.beginPath();c.arc(w/2,h/2,35*ui,0,Math.PI*2);c.moveTo(w/2-30*ui,h/2+15*ui);c.lineTo(w/2+30*ui,h/2-15*ui);c.stroke();c.fillStyle='#e4cc98';if(st.double)Segments.text(c,st.layer?'EXP 2 / 2':'EXP 1 / 2',x+size-160*ui,y+46*ui,1.6*ui);Segments.text(c,st.tele?'SLR / TELE':'SLR / WIDE',x+size-160*ui,y+19*ui,1.8*ui);
   }
   const bx=x+12*ui,by=y+12*ui,glyphSize=1.8*ui;c.fillStyle='rgba(19,25,22,.82)';c.fillRect(bx,by,165*ui,31*ui);c.fillStyle='#d3d9c8';Segments.text(c,st.stock+' / '+String(st.remaining).padStart(2,'0'),bx+10*ui,by+7*ui,glyphSize);
   const bottom=y+size-42*ui;c.fillStyle='rgba(19,25,22,.83)';c.fillRect(bx,bottom,230*ui,31*ui);c.fillStyle='#d3d9c8';Segments.text(c,'EV',bx+10*ui,bottom+7*ui,glyphSize);for(let i=-2;i<=2;i++){const xx=bx+(50+(i+2)*26)*ui;c.fillStyle=st.dial===i?'#d9dfcf':'#878e83';Segments.text(c,(i>0?'+':'')+i,xx,bottom+8*ui,1.4*ui);if(i===st.dial)c.fillRect(xx,bottom+24*ui,16*ui,2*ui)}
   c.save();c.translate(bx+202*ui,bottom+5*ui);c.scale(ui,ui);c.fillStyle=st.flash==='charging'?'#898c76':'#ced1ba';c.beginPath();[[12,0],[3,13],[10,13],[6,22],[20,8],[13,8],[17,0]].forEach(([u,v],i)=>i?c.lineTo(u,v):c.moveTo(u,v));c.fill();if(st.flash==='off'){c.beginPath();c.moveTo(0,23);c.lineTo(23,0);c.stroke()}c.restore();
   if((st.near||st.low)&&(!warningStart||performance.now()-warningStart>=1200||Math.floor((performance.now()-warningStart)/300)%2===0)){c.fillStyle='#e3c279';Segments.alerts(c,w/2-12*ui,h/2+25*ui,ui,st.low,st.near)}
   if(flash){const pct=Math.min(1,(performance.now()-flashAt)/90);c.fillStyle=`rgba(255,254,242,${.90*(1-pct)})`;c.fillRect(0,0,w,h);c.fillStyle='rgba(230,245,229,.65)';c.fillRect(x,y+size*pct,size,4*ui);if(pct<1)requestAnimationFrame(render)}
 }
 const canvas=n=>{const a=document.createElement('canvas');a.width=a.height=n;return a};
 window.addEventListener('resize',render);window.addEventListener('message',async({data:m})=>{switch(m.type){
   case 'proofOff':proof=null;break;
   case 'proofScene':{
     if(!st)return;
     const session={id:m.id,version:0,settings:{stock:st.stock,dial:st.dial,thermal:m.thermal||0,ticket:m.id,look:0}};
     proof=session;
     let im;
     try{
       im=await decode(m.data);if(proof!==session)return;
       const crop=InstantSequence.crop(im,512);
       session.original=await Darkroom.print(crop,session.settings,null,true,true);
       if(proof!==session)return;
       session.scene=crop;await proofLook(session);
     }catch{if(proof===session)post('proofReady',{id:m.id,ok:false})}
     finally{im?.removeAttribute('src')}
     return;
   }
   case 'registration':{
     const generation=++guideId;guide=null;render();if(!m.image)return;
     let im;try{im=await decode(m.image);if(guideId===generation)guide=m.split?InstantSequence.negative(im):InstantSequence.outline(im)}catch{}finally{im?.removeAttribute('src')}break;
   }
   case 'finder':if((m.state.near&&!st?.near)||(m.state.low&&!st?.low)){warningStart=performance.now();clearInterval(warnTimer);warnTimer=setInterval(()=>{render();if(performance.now()-warningStart>=1200)clearInterval(warnTimer)},300)}if(!st)Darkroom.warm().catch(()=>{});st=m.state;if(proof)proofLook(proof);break;case 'finderOff':proof=null;guideId++;guide=null;st=null;review=exposing=flash=false;clearTimeout(flashTimer);clearInterval(warnTimer);break;
   case 'reviewMode':review=m.on;break;case 'exposing':exposing=m.on;break;
   case 'tripFlash':flash=true;flashAt=performance.now();clearTimeout(flashTimer);flashTimer=setTimeout(()=>{flash=false;render()},90);break;
   case 'preparePhoto':{
    let im,first;try{im=await decode(m.data);
     if(m.strip){
       // Empty Lua tables can be serialized as {} instead of [].
       const prior=Array.isArray(m.tiles)?m.tiles:[];
       if(prior.length<3){const tile=InstantSequence.crop(im,250);await post('photoPrepared',{ticket:m.ticket,tile:tile.toDataURL('image/jpeg',.84)});return}
     }
     if(m.stash){const tile=canvas(512),a=FilmFrames.aperture(im.naturalWidth,im.naturalHeight);tile.getContext('2d').drawImage(im,a.x,a.y,a.size,a.size,0,0,512,512);await post('photoPrepared',{ticket:m.ticket,stash:true,layer:tile.toDataURL('image/jpeg',.93)});return}
     if(m.first)first=await decode(m.first);let negative=im;
     if(m.strip)negative=await InstantSequence.contact(m.tiles,im,decode);
     if(m.split)negative=InstantSequence.diptych(first,im);
     const full=await Darkroom.print(negative,m,m.split?null:first,!!(m.strip||m.split));
     const th=canvas(128);th.getContext('2d').drawImage(full,0,0,128,128);await post('photoPrepared',{ticket:m.ticket,image:full.toDataURL('image/jpeg',.86),thumb:th.toDataURL('image/jpeg',.60)});
    }catch{post('photoPrepared',{ticket:m.ticket})}finally{if(im)im.src='';if(first)first.src=''}return;
   }default:return}render()
 });render();post('finderReady',{});
})();
