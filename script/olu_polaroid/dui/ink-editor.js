'use strict';
(() => {
  if(location.search)return;
  const host=document.createElement('section');host.id='ink-editor';host.hidden=true;
  host.innerHTML=`<div class="ink-layout"><div class="ink-paper"><canvas width="640" height="777" aria-label="${PolaroidMarkup('draw_anywhere_on_the_print')}"></canvas></div>
  <form class="ink-tools"><h2>${PolaroidMarkup('write_on_the_print')}</h2><label>${PolaroidMarkup('signature')}<input name="signature" maxlength="24" placeholder="${PolaroidMarkup('your_signature')}" autocomplete="off"></label>
  <label>${PolaroidMarkup('date')}<span class="ink-date"><input name="date" type="date"><button type="button" data-tool="today">${PolaroidMarkup('today')}</button></span></label>
  <fieldset><legend>${PolaroidMarkup('signature_and_date_position')}</legend><button type="button" data-area="margin">${PolaroidMarkup('bottom_margin')}</button><button type="button" data-area="image">${PolaroidMarkup('inside_photo')}</button></fieldset>
  <fieldset><legend>${PolaroidMarkup('drawing_pen')}</legend><button type="button" data-pen="black" aria-pressed="true">${PolaroidMarkup('black_ink')}</button><button type="button" data-pen="white" aria-pressed="false">${PolaroidMarkup('white_ink')}</button>
  <button type="button" data-tool="undo">${PolaroidMarkup('undo_stroke_alt')}</button></fieldset><p role="status"></p>
  <footer><button type="button" data-tool="cancel">${PolaroidMarkup('cancel')}</button><button type="submit">${PolaroidMarkup('save_ink')}</button></footer></form></div>`;
  document.body.append(host);
  const cv=host.querySelector('canvas'),ctx=cv.getContext('2d'),form=host.querySelector('form');
  const sign=form.elements.signature,date=form.elements.date,status=form.querySelector('[role=status]');
  const tool=k=>form.querySelector('[data-tool="'+k+'"]');
  const post=async(name,payload={})=>(await fetch('https://'+GetParentResourceName()+'/'+name,{
    method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)
  })).json();
  let state,stroke,timer;
  function render(){
    const s=state;if(!s)return;
    FilmFrames.draw(ctx,s.base,{...s.ph,ink:s.ink});
    for(const el of form.querySelectorAll('[data-area]'))el.setAttribute('aria-pressed',String(el.dataset.area===s.ink.textArea));
    tool('undo').disabled=s.saving||!s.ink.strokes.length;
  }
  function close(){clearTimeout(timer);state=null;stroke=null;host.hidden=true;ctx.clearRect(0,0,cv.width,cv.height);}
  async function open(ph){
    close();const original=ph.ink||{},base=document.createElement('canvas');base.width=base.height=512;
    const ink={signature:original.signature||'',date:original.date||'',textArea:original.textArea||(original.signature||original.date?'image':'margin'),strokes:Array.isArray(original.strokes)?structuredClone(original.strokes):[]};
    const s={ph,ink,base,started:performance.now(),pen:'black',saving:false};state=s;
    for(const el of form.elements)el.disabled=false;
    sign.value=ink.signature;date.value=ink.date;status.textContent='';host.hidden=false;host.tabIndex=-1;host.focus({preventScroll:true});
    host.querySelector('.ink-paper').dataset.frame=ph.frameId||'classic';
    for(const el of host.querySelectorAll('[data-pen]'))el.setAttribute('aria-pressed',String(el.dataset.pen===s.pen));
    render();const img=new Image();img.src=ph.image;
    try{await img.decode();}catch{if(state===s)status.textContent=PolaroidText('photo_failed_to_load_open_it_again');return;}
    function develop(){
      if(state!==s)return;
      const progress=Math.min(1,(ph.ageMs+performance.now()-s.started)/Math.max(1,ph.durationMs));
      Chemistry.paint(base.getContext('2d'),img,progress);s.ready=true;render();
      if(progress<1)timer=setTimeout(develop,900);
    }
    develop();
  }
  sign.oninput=()=>{if(state){state.ink.signature=sign.value;render();}};
  date.oninput=()=>{if(state){state.ink.date=date.value;render();}};
  for(const el of form.querySelectorAll('[data-area]'))el.onclick=()=>{state.ink.textArea=el.dataset.area;render();};
  tool('today').onclick=()=>{
    const now=new Date();date.value=[now.getFullYear(),String(now.getMonth()+1).padStart(2,'0'),String(now.getDate()).padStart(2,'0')].join('-');date.oninput();
  };
  for(const el of host.querySelectorAll('[data-pen]'))el.onclick=()=>{
    state.pen=el.dataset.pen;
    for(const p of host.querySelectorAll('[data-pen]'))p.setAttribute('aria-pressed',String(el===p));
  };
  function undo(){if(state&&!state.saving&&!stroke){state.ink.strokes.pop();status.textContent='';render();}}
  tool('undo').onclick=undo;
  function append(e){
    if(!stroke || stroke.pointer!==e.pointerId)return;
    const rect=cv.getBoundingClientRect();
    const coord=v=>Math.round(Math.min(1,Math.max(0,v))*1023);
    const x=coord((e.clientX-rect.left)/rect.width),y=coord((e.clientY-rect.top)/rect.height),xy=stroke.line.xy;
    if(xy.length && Math.hypot(x-xy.at(-2),y-xy.at(-1))<5)return;
    if(xy.length>=280||stroke.count>=900){status.textContent=PolaroidText('stroke_limit_reached_undo_it_and_try_again');return;}
    xy.push(x,y);stroke.count++;render();
  }
  cv.onpointerdown=e=>{
    if(!state?.ready||state.saving||stroke||e.button!==0)return;
    const lines=state.ink.strokes,count=lines.reduce((sum,l)=>sum+l.xy.length/2,0);
    if(lines.length>=24||count>=900){status.textContent=PolaroidText('ink_limit_reached_undo_a_stroke_to_keep_drawing');return;}
    e.preventDefault();cv.setPointerCapture(e.pointerId);const line={pen:state.pen,space:'paper',xy:[]};
    lines.push(line);stroke={pointer:e.pointerId,line,count};append(e);status.textContent='';
  };
  cv.onpointermove=append;
  cv.onpointerup=e=>{if(stroke?.pointer===e.pointerId){append(e);stroke=null;}};
  cv.onlostpointercapture=cv.onpointercancel=()=>{stroke=null;};
  function cancel(){if(state&&!state.saving)post('inkExit').catch(()=>{status.textContent=PolaroidText('cannot_exit_right_now_try_again');});}
  tool('cancel').onclick=cancel;
  form.onsubmit=async e=>{
    e.preventDefault();const s=state;if(!s?.ready||s.saving||stroke)return;
    s.saving=true;for(const el of form.elements)el.disabled=true;status.textContent=PolaroidText('saving');
    try{
      const r=await post('inkSave',{id:s.ph.id,version:s.ph.ink?.version||0,ink:s.ink});
      if(state===s && !r?.ok)status.textContent=r?.message||PolaroidText('save_failed_try_again');
    }catch{if(state===s)status.textContent=PolaroidText('save_has_not_been_confirmed_try_again');}
    finally{if(state===s){s.saving=false;for(const el of form.elements)el.disabled=false;render();}}
  };
  host.addEventListener('keydown',e=>{
    if(!state||e.isComposing)return;
    if(e.key==='Escape'){e.preventDefault();cancel();}
    if(e.ctrlKey&&e.key.toLowerCase()==='z'&&!['INPUT','TEXTAREA'].includes(e.target.tagName)){e.preventDefault();undo();}
  });
  window.addEventListener('message',({data})=>{if(data.type==='inkOpen')open(data.photo);if(data.type==='inkClose')close();});
})();
