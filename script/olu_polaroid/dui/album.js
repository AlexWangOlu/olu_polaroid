'use strict';
(() => {
  const token=new URLSearchParams(location.search).get('book');
  if(!token)return;
  const root=document.createElement('section');
  root.id='memory-book';root.hidden=true;root.setAttribute('aria-label',PolaroidText('memory_album'));
  root.innerHTML=`<nav class="mb-bar"><strong>${PolaroidMarkup('memory_album')}</strong><div><button data-book="style">${PolaroidMarkup('book_design')}</button><button data-book="exit">${PolaroidMarkup('close_book')}</button></div></nav>
    <main class="mb-stage"><button class="mb-cover" data-book="open" aria-label="${PolaroidMarkup('open_album')}"><span class="mb-spine"></span><span class="mb-front-photo" hidden></span><span class="mb-lettering">
    <strong class="mb-title"></strong><i class="mb-by"></i></span><span class="mb-ribbon"></span></button>
    <div class="mb-spread" hidden></div></main>
    <nav class="mb-pager"><button data-book="prev" aria-label="${PolaroidMarkup('previous_spread')}">‹</button><span></span><button data-book="next" aria-label="${PolaroidMarkup('next_spread')}">›</button></nav>
    <div class="mb-shade" hidden><section class="mb-panel" role="dialog" aria-modal="true" aria-label="${PolaroidMarkup('album_editor')}"></section></div>
    <p class="mb-msg" role="status" hidden></p>`;
  document.body.append(root);
  const $=s=>root.querySelector(s),cover=$('.mb-cover'),spread=$('.mb-spread'),panel=$('.mb-panel'),shade=$('.mb-shade'),msg=$('.mb-msg');
  const bindings={linen:PolaroidText('pine_green'),leather:PolaroidText('chestnut'),indigo:PolaroidText('indigo'),clay:PolaroidText('clay_pink'),cream:PolaroidText('cream'),graphite:PolaroidText('charcoal'),lilac:PolaroidText('dusty_mauve'),ochre:PolaroidText('ochre')},papers={ivory:PolaroidText('ivory'),ruled:PolaroidText('ruled_paper'),kraft:PolaroidText('kraft_paper')};
  let openGeneration=0,state,page=0,saving=false,display=0,dialog=null,cache=new Map(),timer;
  function node(tag,cls,text){const el=document.createElement(tag);if(cls)el.className=cls;if(text!=null)el.textContent=text;return el;}
  function button(label,action){const b=node('button','',label);b.type='button';b.onclick=action;return b;}
  async function post(name,data={}){
    const res=await fetch('https://'+(location.hostname.startsWith('cfx-nui-')?location.hostname.slice(8):GetParentResourceName())+'/'+name,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({...data,token})});
    if(!res.ok)throw Error('callback failed');return res.json();
  }
  function notice(text){clearTimeout(timer);msg.hidden=false;msg.textContent=text;timer=setTimeout(()=>{msg.hidden=true;},3500);}
  function readState(data){
    return {...data,mounted:Array.isArray(data.mounted)?data.mounted:[],hand:Array.isArray(data.hand)?data.hand:[]};
  }
  function applyStyle(s){
    root.dataset.binding=s.binding;root.dataset.paper=s.paper;
    cover.dataset.align=s.align||'middle';
    $('.mb-title').textContent=s.title||'';$('.mb-by').textContent=s.byline||'';
    const photo=$('.mb-front-photo'),id=s.coverPhoto||'';
    if(photo.dataset.photo===id)return;
    photo.dataset.photo=id;photo.replaceChildren();photo.hidden=true;
    if(!id)return;
    const active=state?.key;
    loadPhotos([id]).then(()=>{
      if(state?.key!==active || photo.dataset.photo!==id || !cache.has(id))return;
      photo.replaceChildren(thumbnail(id));photo.hidden=false;
    }).catch(()=>{});
  }
  function dismiss(){
    if(saving)return;
    const returnPage=dialog?.returnPage;
    shade.hidden=true;panel.replaceChildren();dialog=null;
    delete root.dataset.styling;
    if(state){if(returnPage!=null){page=returnPage;render();}else applyStyle(state);}
  }
  function modal(kind,title){
    const from=document.activeElement;panel.replaceChildren();dialog={kind,from};shade.hidden=false;
    const head=node('header');head.append(node('h2','',title),button(PolaroidText('back'),()=>{dismiss();if(from?.isConnected)from.focus();}));panel.append(head);head.lastChild.focus();
  }
  function footer(label,action){const foot=node('footer');foot.append(button(label,action));panel.append(foot);}
  async function edit(payload){
    if(saving || !state)return;
    const s=state,session=openGeneration;saving=true;root.setAttribute('aria-busy','true');panel.inert=true;
    try{
      const r=await post('bookEdit',{...payload,revision:s.revision});
      if(state!==s)return;
      if(!r?.ok || !r.data){notice(r?.message||PolaroidText('save_failed_try_again'));return;}
      clearTimeout(timer);msg.hidden=true;state=readState(r.data);saving=false;dismiss();render();
    }catch{if(state===s)notice(PolaroidText('save_unconfirmed_reopen_the_album_to_check'));}
    finally{if(openGeneration===session){saving=false;panel.inert=false;root.removeAttribute('aria-busy');}}
  }
  function field(label,el){const row=node('label','mb-field');row.append(node('span','',label),el);panel.append(row);}
  function style(){
    if(!state || flip || dialog)return;
    modal('style',PolaroidText('book_design'));dialog.returnPage=page;page=0;render();root.dataset.styling='true';
    const draft={...state,align:state.align||'middle',coverPhoto:state.coverPhoto||''};
    for(const [key,label,len] of [['title',PolaroidText('book_title'),32],['byline',PolaroidText('cover_lettering'),36]]){
      const el=node('input');el.maxLength=len;el.value=draft[key]||'';el.oninput=()=>{draft[key]=el.value;applyStyle(draft);};field(label,el);
    }
    function options(label,key,choices){
      const group=node('fieldset');group.append(node('legend','',label));const row=node('div','mb-options');row.dataset.option=key;
      for(const [value,text] of Object.entries(choices)){const b=button(text,()=>{
        draft[key]=value;for(const child of row.children)child.setAttribute('aria-pressed',String(child===b));applyStyle(draft);
      });b.dataset.swatch=value;b.setAttribute('aria-pressed',String(value===draft[key]));row.append(b);}
      group.append(row);panel.append(group);
    }
    options(PolaroidText('cover_color'),'binding',bindings);
    options(PolaroidText('lettering_position'),'align',{top:PolaroidText('top'),middle:PolaroidText('center'),bottom:PolaroidText('bottom')});
    const select=node('select');
    select.add(new Option(PolaroidText('blank'),''));
    for(const c of [...state.mounted].sort((a,b)=>a.slot-b.slot))
      select.add(new Option(PolaroidText('no')+Math.ceil(c.slot/2)+PolaroidText('page')+(c.slot%2?PolaroidText('left'):PolaroidText('right'))+PolaroidText('side_photo'),c.id));
    select.size=Math.min(3,select.options.length+1);select.value=draft.coverPhoto;select.onchange=()=>{draft.coverPhoto=select.value;applyStyle(draft);};
    field(PolaroidText('cover_photo'),select);options(PolaroidText('pages'),'paper',papers);
    footer(PolaroidText('save_cover'),()=>edit({action:'cover',title:draft.title,byline:draft.byline,binding:draft.binding,paper:draft.paper,align:draft.align,coverPhoto:draft.coverPhoto}));
  }
  function note(n){
    modal('note',PolaroidText('no')+n+PolaroidText('page_journal'));const input=node('textarea');input.maxLength=300;input.rows=6;input.value=state.notes?.['p'+n]||'';
    input.placeholder=PolaroidText('write_about_this_day');input.setAttribute('aria-label',PolaroidText('page_note_alt'));panel.append(input);input.focus();
    footer(PolaroidText('save_note'),()=>edit({action:'note',page:n,text:input.value}));
  }
  function photoButton(c,position,click){
    const b=button('',click);b.className='mb-mount';b.setAttribute('aria-label',c?PolaroidText('view_original'):PolaroidText('mount_a_photo_here'));
    if(c){b.dataset.photo=c.id;b.dataset.position=position;b.append(node('span','mb-loading',PolaroidText('developing')));}
    else{b.classList.add('empty');b.append(node('span','','＋'),node('small','',PolaroidText('mount_photo')));}
    return b;
  }
  const pendingImages=new Map();
  async function loadPhotos(ids){
    const target=cache;
    const missing=ids.filter(id=>!target.has(id) && !pendingImages.has(id));
    if(missing.length){
      const batch=post('bookImages',{ids:missing}).then(async data=>{
        await Promise.all(missing.map(async id=>{
          if(!data?.[id]?.thumb)return;
          const paper=await FrameBoard.paper(data[id]);
          if(cache===target){
            const small=node('canvas');small.width=240;small.height=292;
            small.getContext('2d').drawImage(paper,0,0,small.width,small.height);
            target.set(id,small.toDataURL('image/jpeg',.88));
          }
        }));
      }).finally(()=>{if(target===cache)for(const id of missing)pendingImages.delete(id);});
      for(const id of missing)pendingImages.set(id,batch);
    }
    await Promise.all(ids.map(id=>pendingImages.get(id)));
  }
  function thumbnail(id){const im=node('img');im.src=cache.get(id);im.alt='';im.draggable=false;return im;}
  async function images(cards,parent,valid){
    try{await loadPhotos([...new Set(cards.map(c=>c.id))]);}catch{}
    if(!valid())return;
    for(const b of parent.querySelectorAll('.mb-mount[data-photo]')){
      if(cache.has(b.dataset.photo)){if(!b.querySelector('img'))b.replaceChildren(thumbnail(b.dataset.photo));}
      else b.replaceChildren(node('small','',PolaroidText('original_unavailable')));
    }
  }
  function pick(position,offset=0){
    modal('pick',PolaroidText('select_a_loose_print'));const d=dialog,grid=node('div','mb-picks'),cards=state.hand.slice(offset,offset+8);panel.append(grid);
    if(!cards.length)grid.append(node('p','',PolaroidText('there_are_no_loose_prints_in_your_inventory')));
    for(const c of cards){const b=photoButton(c,position,()=>edit({action:'paste',id:c.id,from:c.slot,position}));b.setAttribute('aria-label',PolaroidText('mount_print_from_inventory_slot')+c.slot+PolaroidText('slot_print'));grid.append(b);}
    if(state.hand.length>8){
      const bar=node('footer','mb-range'),prev=button(PolaroidText('previous_group'),()=>pick(position,offset-8)),next=button(PolaroidText('next_group'),()=>pick(position,offset+8));
      prev.disabled=offset===0;next.disabled=offset+8>=state.hand.length;bar.append(prev,node('span','',(offset+1)+'–'+(offset+cards.length)),next);panel.append(bar);
    }
    images(cards,grid,()=>dialog===d);
  }
  async function inspect(c){
    modal('photo',PolaroidText('original'));const d=dialog,box=node('div','mb-detail');panel.append(box);
    const cached=cache.get(c.id);if(cached)box.append(thumbnail(c.id));
    footer(PolaroidText('return_to_inventory'),()=>edit({action:'take',id:c.id,position:c.slot}));
    try{const r=await post('bookImages',{ids:[c.id],full:true});if(!r?.[c.id] || dialog!==d)return;
      const cv=await FrameBoard.paper(c,r[c.id]);if(dialog===d)box.replaceChildren(cv);
    }catch{if(dialog===d)notice(PolaroidText('cannot_enlarge_this_print_right_now'));}
  }
  const stage=$('.mb-stage');
  let flip=null,moving=null,textEntry=null,sequence=0;
  function place(mount,p){
    mount.style.left=(100*p.x)+'%';mount.style.top=(100*p.y)+'%';
    mount.style.setProperty('--angle',p.angle+'deg');
  }
  function clamp(v,margin){return Math.max(margin,Math.min(1-margin,v));}
  function updatePosition(d,x,y){
    const a=d.pose.angle*Math.PI/180,b=d.rect;
    const halfX=(Math.abs(Math.cos(a))*d.width+Math.abs(Math.sin(a))*d.height)/(2*b.width)+.012;
    const halfY=(Math.abs(Math.sin(a))*d.width+Math.abs(Math.cos(a))*d.height)/(2*b.height)+.012;
    d.pose.x=clamp((x-b.left)/b.width-d.grabX,halfX);
    d.pose.y=clamp((y-b.top)/b.height-d.grabY,halfY);
    place(d.el,d.pose);
  }
  function cancelMove(){
    if(!moving)return;
    const d=moving;moving=null;
    place(d.el,d.original);d.el.classList.remove('moving');
    if(d.el.hasPointerCapture(d.pointer))d.el.releasePointerCapture(d.pointer);
  }
  stage.addEventListener('pointerdown',e=>{
    const el=e.target.closest('.mb-spread .mb-mount[data-photo]');
    if(!el || e.button!==0 || saving || dialog || flip || !root.dataset.pointer)return;
    const rect=el.closest('.mb-leaf').getBoundingClientRect();
    const x=parseFloat(el.style.left)/100,y=parseFloat(el.style.top)/100,angle=parseFloat(el.style.getPropertyValue('--angle'));
    moving={el,rect,original:{x,y,angle},pose:{x,y,angle},pointer:e.pointerId,width:el.offsetWidth,height:el.offsetHeight,
      startX:e.clientX,startY:e.clientY,grabX:(e.clientX-rect.left)/rect.width-x,grabY:(e.clientY-rect.top)/rect.height-y};
    el.setPointerCapture(e.pointerId);
  });
  stage.addEventListener('pointermove',e=>{
    const d=moving;if(!d || d.pointer!==e.pointerId)return;
    if(!d.changed && Math.hypot(e.clientX-d.startX,e.clientY-d.startY)<5)return;
    d.changed=true;d.el.classList.add('moving');updatePosition(d,e.clientX,e.clientY);
  });
  stage.addEventListener('wheel',e=>{
    const d=moving;if(!d)return;e.preventDefault();
    d.changed=true;d.pose.angle=((d.pose.angle+(e.deltaY<0?5:-5)+540)%360)-180;
    updatePosition(d,e.clientX,e.clientY);
  },{passive:false});
  stage.addEventListener('pointerup',e=>{
    const d=moving;if(!d || d.pointer!==e.pointerId)return;
    moving=null;d.el.releasePointerCapture(e.pointerId);d.el.classList.remove('moving');
    if(!d.changed)return;
    d.el.onclick=e=>e.preventDefault();
    // Display the last confirmed pose again if the save fails.
    edit({action:'layout',id:d.el.dataset.photo,position:Number(d.el.dataset.position),pose:d.pose}).finally(()=>{
      if(d.el.isConnected && state)render();
    });
  });
  stage.addEventListener('pointercancel',cancelMove);
  stage.addEventListener('lostpointercapture',e=>{if(moving?.pointer===e.pointerId)cancelMove();});
  root.addEventListener('click',e=>{
    if(!root.dataset.pointer && e.detail){e.preventDefault();e.stopImmediatePropagation();}
  },true);
  panel.addEventListener('click',e=>{
    const el=e.target.closest('input,textarea');if(!el || !root.dataset.pointer)return;
    const write=++sequence;textEntry={write,el,original:el.value};
    post('bookWrite',{write,value:el.value,limit:el.maxLength,start:el.selectionStart,end:el.selectionEnd}).catch(()=>{});
  });
  function makeLeaf(n){
      const leaf=node('article','mb-leaf'),header=node('header');
      header.append(node('span','',PolaroidText('journal')),node('span','',String(n).padStart(2,'0')));leaf.append(header);
      const mounts=node('div','mb-photos');
      for(const position of [2*n-1,2*n]){
        const c=state.mounted.find(c=>c.slot===position);
        const mount=photoButton(c,position,()=>c?inspect(c):pick(position));
        const layout=c?.pose || {x:position%2?.29:.72,y:position%2?.33:.37,angle:position%2?-4:4};
        place(mount,layout);
        if(c && cache.has(c.id))mount.replaceChildren(thumbnail(c.id));
        mounts.append(mount);
      }
      leaf.append(mounts);const writing=button('',()=>note(n));writing.className='mb-writing';
      writing.setAttribute('aria-label',PolaroidText('edit_page')+n+PolaroidText('page_note'));
      const content=state.notes?.['p'+n];writing.append(node('span',content?'':'mb-placeholder',content||PolaroidText('add_journal_note')));leaf.append(writing);
    leaf.dataset.side=n%2?'left':'right';
    const dest=n%2?(n===1?0:n-2):n+1;
    if(dest<=11){
      const edge=node('button','mb-edge');edge.dataset.turn=String(dest);
      edge.setAttribute('aria-label',n%2?PolaroidText('drag_the_left_edge_to_turn_back'):PolaroidText('drag_the_right_edge_to_turn_forward'));
      edge.onclick=e=>{if(e.detail===0)turn(dest);};leaf.append(edge);
    }
    return leaf;
  }
  function render(){
    root.dataset.cover=String(!page);
    const ticket=++display;applyStyle(state);cover.hidden=page!==0;spread.hidden=page===0;
    spread.replaceChildren();
    $('.mb-pager span').textContent=page?page+' — '+(page+1)+' / 12':PolaroidText('open_album');
    $('[data-book=prev]').disabled=!page;$('[data-book=next]').disabled=page===11;
    if(page){
      spread.append(makeLeaf(page),makeLeaf(page+1));
      images(state.mounted.filter(c=>Math.ceil(c.slot/2)>=page && Math.ceil(c.slot/2)<=page+1),spread,()=>display===ticket && !!state);
    }
  }
  function resetFlip(){
    if(!flip)return;
    const f=flip;flip=null;cancelAnimationFrame(f.raf);
    if(f.pointer!=null && stage.hasPointerCapture(f.pointer))stage.releasePointerCapture(f.pointer);
    f.layer.remove();spread.style.transform='';spread.style.clipPath='';spread.inert=false;
    cover.style.visibility='';delete root.dataset.turning;
  }
  function startFlip(target){
    if(flip || !state || saving || dialog || target===page || target<0 || target>11)return;
    const forward=target>page,board=!page || !target;
    const current=page||1,next=target||1;
    cover.hidden=false;cover.style.visibility='hidden';spread.hidden=false;spread.inert=true;
    const left=makeLeaf(forward?current:next),right=makeLeaf(forward?next+1:current+1);
    spread.replaceChildren(left,right);
    const layer=node('div','mb-turn-layer');layer.setAttribute('aria-hidden','true');layer.inert=true;stage.append(layer);
    const box=right.getBoundingClientRect(),stageBox=stage.getBoundingClientRect();
    const w=box.width,h=box.height;
    layer.style.left=(box.left-stageBox.left)+'px';layer.style.top=(box.top-stageBox.top)+'px';
    const front=board?(forward?cover.cloneNode(true):makeLeaf(1)):makeLeaf(forward?page+1:page);
    const back=board?(forward?makeLeaf(1):cover.cloneNode(true)):makeLeaf(forward?target:target+1);
    for(const surface of [front,back]){
      surface.hidden=false;surface.style.visibility='visible';surface.removeAttribute('data-book');
      surface.querySelector('.mb-edge')?.remove();
      Object.assign(surface.style,{width:w+'px',height:h+'px',transform:'none'});
      if(surface.matches('.mb-leaf'))surface.style.padding=getComputedStyle(right).padding;
    }
    const sign=forward?1:-1,count=board?1:14,step=w/count,strips=[];
    for(let i=0;i<count;i++){
      const strip=node('div','mb-strip');
      strip.style.width=(step+(i<count-1 ? .6 : 0))+'px';strip.style.height=h+'px';
      strip.style.transformOrigin=forward?'left center':'right center';
      for(const [side,source] of [['front',front],['back',back]]){
        const face=node('div','mb-face '+side),sheet=source.cloneNode(true);
        const index=((side==='front')===forward)?i:count-1-i;
        sheet.style.left=(-index*step)+'px';
        // Reverse the back around the segment centre, so adjacent strips form one legible page.
        face.append(sheet);strip.append(face);
      }
      layer.append(strip);strips.push(strip);
    }
    root.dataset.turning='true';
    flip={target,forward,sign,board,w,step,strips,layer,progress:0,raf:0};
    if(board)flip.ready=post('bookCoverStart',{open:forward}).catch(()=>false);
    const ticket=++display;
    const cards=state.mounted.filter(c=>[current,current+1,next,next+1].includes(Math.ceil(c.slot/2)));
    images(cards,stage,()=>!!flip && display===ticket);
    paintFlip(0);return flip;
  }
  function paintFlip(t){
    const f=flip;if(!f)return;
    f.progress=Math.max(0,Math.min(1,t));
    t=f.progress;
    const lift=Math.sin(Math.PI*t),opened=f.forward?t:1-t;
    const offset=f.board?-.5*f.w*(1-opened):0;
    if(f.board){
      spread.style.transform='translateX('+offset+'px)';
      spread.style.clipPath='inset(0 0 0 '+(50*Math.min(1,1+Math.cos(Math.PI*opened)))+'%)';
    }
    let x=offset,z=0;
    for(let i=0;i<f.strips.length;i++){
      const u=(i+.5)/f.strips.length;
      // The outer edge leads. The tangent at the sewn edge stays flatter until mid-turn.
      const a=Math.PI*t+(f.board?0:(u-.5)*1.34*lift);
      const strip=f.strips[i],start=x+(f.forward?0:-f.step);
      strip.style.transform='translate3d('+start+'px,0,'+z+'px) rotateY('+(-f.sign*a)+'rad)';
      const shadeStart=lift*(.06+.16*(1-i/f.strips.length)),shadeEnd=lift*(.06+.16*(1-(i+1)/f.strips.length));
      strip.style.setProperty('--near-shade',String(f.forward?shadeStart:shadeEnd));
      strip.style.setProperty('--far-shade',String(f.forward?shadeEnd:shadeStart));
      x+=f.sign*f.step*Math.cos(a);z+=f.step*Math.sin(a);
    }
  }
  async function settle(commit){
    const f=flip;if(!f)return;
    if(f.board && !await f.ready){if(flip===f){resetFlip();render();}return;}
    if(flip!==f)return;
    const start=f.progress,end=commit?1:0,startTime=performance.now();
    const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
    if(commit)post('bookSound',{cue:f.board?'bookCover':'page',opening:f.board && f.forward}).catch(()=>{});
    const duration=reduce?0:(f.board?680:620)*Math.pow(Math.abs(end-start),.7);
    const step=now=>{
      if(flip!==f)return;
      const fraction=duration?Math.min(1,(now-startTime)/duration):1;
      paintFlip(start+(end-start)*fraction*fraction*(3-2*fraction));
      if(fraction<1){f.raf=requestAnimationFrame(step);return;}
      resetFlip();if(commit)page=f.target;render();
      if(commit || f.board)post('bookTurn',{open:!!page}).catch(()=>{});
    };
    f.raf=requestAnimationFrame(step);
  }
  function turn(target){if(startFlip(target))settle(true);}
  stage.addEventListener('pointerdown',e=>{
    const edge=e.target.closest('.mb-edge');if(!edge || e.button!==0)return;
    e.preventDefault();
    const f=startFlip(Number(edge.dataset.turn));if(!f)return;
    f.pointer=e.pointerId;f.startX=e.clientX;stage.setPointerCapture(e.pointerId);
  });
  stage.addEventListener('pointermove',e=>{
    const f=flip;if(!f || f.pointer!==e.pointerId)return;
    paintFlip((f.startX-e.clientX)*f.sign/(f.w*1.5));
  });
  function release(e,cancel){
    const f=flip;if(!f || f.pointer!==e.pointerId)return;
    f.pointer=null;
    if(stage.hasPointerCapture(e.pointerId))stage.releasePointerCapture(e.pointerId);
    settle(!cancel && (f.progress>.35 || Math.abs(f.startX-e.clientX)<4));
  }
  stage.addEventListener('pointerup',e=>release(e,false));
  stage.addEventListener('pointercancel',e=>release(e,true));
  stage.addEventListener('lostpointercapture',e=>release(e,true));
  window.addEventListener('resize',()=>{if(flip){const board=flip.board;resetFlip();render();if(board)post('bookTurn',{open:!!page}).catch(()=>{});}});
  function exit(){if(!saving)post('bookExit').catch(()=>notice(PolaroidText('cannot_close_the_album_right_now')));}
  $('[data-book=open]').onclick=()=>turn(1);$('[data-book=next]').onclick=()=>turn(page?page+2:1);
  $('[data-book=prev]').onclick=()=>turn(page===1?0:page-2);$('[data-book=style]').onclick=style;$('[data-book=exit]').onclick=exit;
  panel.addEventListener('keydown',e=>{
    if(!state || e.isComposing)return;
    if(dialog && e.key==='Tab'){
      const els=[...panel.querySelectorAll('button:not(:disabled),input,textarea,select')],first=els[0],last=els.at(-1);
      if(e.shiftKey && document.activeElement===first){last.focus();e.preventDefault();}
      else if(!e.shiftKey && document.activeElement===last){first.focus();e.preventDefault();}
    }
  });
  window.addEventListener('message',({data:m})=>{
    if(m.type==='bookPage' && !dialog){if(m.direction==='next')turn(page?page+2:1);else if(m.direction==='prev')turn(page===1?0:page-2);}
    if(m.type==='bookBack'){if(dialog)dismiss();else exit();}
    if(m.type==='bookPointer'){
      if(m.active)root.dataset.pointer='true';
      else{
        delete root.dataset.pointer;cancelMove();
        if(flip?.pointer!=null){const id=flip.pointer;release({pointerId:id},true);}
      }
    }
    if(m.type==='bookText' && textEntry?.write===m.write){
      const {el,original}=textEntry;
      if(el.isConnected){el.value=m.cancel?original:m.value;el.dispatchEvent(new Event('input'));}
      if(m.done)textEntry=null;
    }
    if(m.type==='bookClose'){openGeneration++;root.removeAttribute('aria-busy');resetFlip();delete root.dataset.styling;delete $('.mb-front-photo').dataset.photo;pendingImages.clear();display++;state=null;dialog=null;root.hidden=true;shade.hidden=true;panel.replaceChildren();spread.replaceChildren();cache.clear();clearTimeout(timer);}
    if(m.type==='bookOpen'){
      openGeneration++;root.removeAttribute('aria-busy');resetFlip();delete root.dataset.styling;delete $('.mb-front-photo').dataset.photo;pendingImages.clear();state=readState(m.data);page=0;saving=false;dialog=null;cache=new Map();root.hidden=false;shade.hidden=true;msg.hidden=true;panel.inert=false;render();cover.focus();
      loadPhotos(state.mounted.filter(c=>c.slot<=4).map(c=>c.id)).catch(()=>{});
    }
  });
  post('bookHello').then(data=>{
    if(data && data.key)window.postMessage({type:'bookOpen',data},'*');
  }).catch(()=>{});
})();
