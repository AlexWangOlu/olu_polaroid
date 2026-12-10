'use strict';
(() => {
  if (location.search) return;
  const host = document.createElement('section');
  host.id = 'frame-editor';
  host.hidden = true;
  host.innerHTML = `<canvas class="fe-print" width="768" height="864" aria-label="${PolaroidMarkup('frame_backing')}" tabindex="0"></canvas>
    <section class="fe-tray"><header class="fe-head"><i class="fe-stack" aria-hidden="true"></i>
      <h2 class="fe-label"></h2><span class="fe-count"></span><div class="fe-actions">
      <button data-act="move">${PolaroidMarkup('move_frame')}</button><button data-act="pack">${PolaroidMarkup('pack_empty_frame')}</button><button data-act="take">${PolaroidMarkup('retrieve_original')}</button><button data-act="exit" aria-label="${PolaroidMarkup('return_to_game')}" title="${PolaroidMarkup('return_to_game')}">×</button></div></header>
      <div class="fe-cards" aria-label="${PolaroidMarkup('select_a_loose_print')}"></div><p class="fe-status" role="status"></p></section>`;
  document.body.append(host);
  const cv = host.querySelector('canvas'), tray = host.querySelector('.fe-cards');
  const status = host.querySelector('.fe-status'), button = name => host.querySelector('[data-act="'+name+'"]');
  const post = async (name, data={}) => (await fetch('https://'+GetParentResourceName()+'/'+name,{
    method:'POST', headers:{'Content-Type':'application/json'}, body:JSON.stringify(data)
  })).json();
  let state, drag, detailTicket=0, developTimer, adjustTimer, nextWrite=0;
  function layout() {
    if (!state) return;
    const r=state.rect;
    Object.assign(cv.style,{left:r.left*innerWidth+'px',top:r.top*innerHeight+'px',
      width:(r.right-r.left)*innerWidth+'px',height:(r.bottom-r.top)*innerHeight+'px'});
  }
  function point(e) {
    const r=cv.getBoundingClientRect();
    return {x:((e.clientX-r.left)/r.width-.5)*FrameBoard.width,y:(.5-(e.clientY-r.top)/r.height)*FrameBoard.height};
  }
  const inside=p=>Math.abs(p.x)<=FrameBoard.width/2 && Math.abs(p.y)<=FrameBoard.height/2;
  function render() {
    if (!state) return;
    const s=state, c=s.selected;
    const cards=s.board.map(v=>v.id===c?.id?c:v);
    if (c && !c.mounted && s.over) cards.push(c);
    const invalid=c && !FrameBoard.fits(c.pose,s.board,c.id);
    FrameBoard.draw(cv,cards,s.images,s.mine?c?.id:null,invalid);
    button('take').hidden=!s.mine || !c?.mounted;
    button('move').hidden=!s.mine;
    button('pack').hidden=!s.mine || s.board.length>0;
    for (const action of ['take','move','pack']) button(action).disabled=!!s.saving;
    for (const el of tray.children) el.setAttribute('aria-pressed',String(el.dataset.id===c?.id));
    const step=!s.mine?'visitor':s.saving?'frameSaving':s.over && invalid?'frameBlocked':drag && s.over?'frameDrop':
      c?.mounted?'frameMounted':c?'framePlace':s.hand.length?'framePick':s.board.length?'frameSelect':'frameEmpty';
    if (s.step!==step) {
      s.step=step;
      window.dispatchEvent(new CustomEvent('polaroidFrameStep',{detail:step}));
    }
  }
  function select(card) {
    const s=state;
    s.selected={...card,pose:{...(card.pose||FrameBoard.defaults)}};
    s.over=false;status.textContent='';render();
    const ticket=++detailTicket;
    clearTimeout(developTimer);
    if (!s.images.has(card.id)) FrameBoard.paper(card).then(image=>{
      if (state===s && !s.images.has(card.id)) {s.images.set(card.id,image);render();}
    }).catch(()=>{});
    post('frameDetail',{id:card.id}).then(async ph=>{
      if (!ph || state!==s || ticket!==detailTicket) return;
      const start=performance.now(),age=ph.ageMs;
      async function paint() {
        if (state!==s || ticket!==detailTicket) return;
        ph.ageMs=age+performance.now()-start;
        const image=await FrameBoard.paper(card,ph);
        if (state!==s || ticket!==detailTicket) return;
        s.images.set(card.id,image);render();
        if (ph.ageMs<ph.durationMs) developTimer=setTimeout(()=>paint().catch(()=>{}),1200);
      }
      await paint();
    }).catch(()=>{});
  }
  function restore() {
    const s=state,c=s.selected,original=s.board.find(v=>v.id===c?.id);
    if (original) c.pose={...original.pose};
    s.over=false;render();
  }
  function changed() {
    const c=state?.selected,old=state?.board.find(v=>v.id===c?.id);
    return old && ['x','y','angle','scale'].some(k=>old.pose[k]!==c.pose[k]);
  }
  async function save(take=false) {
    const s=state,c=s?.selected;
    if (!s?.mine || s.saving || !c) return false;
    clearTimeout(adjustTimer);
    if (!take && !FrameBoard.fits(c.pose,s.board,c.id)) {
      restore();status.textContent=PolaroidText('no_room_here_try_an_empty_spot');return false;
    }
    if (!take && c.mounted && !changed()) return true;
    const payload={take,id:c.id,slot:c.slot,pose:{...c.pose}};
    s.saving=true;render();
    try {
      // Space completed actions to match the server's edit cooldown.
      const delay=nextWrite-performance.now();
      if (delay>0) await new Promise(resolve=>setTimeout(resolve,delay));
      if (state!==s) return false;
      const result=await post('frameSave',payload);
      nextWrite=performance.now()+310;
      if (state!==s) return false;
      if (!result?.ok) {
        restore();status.textContent=result?.message||PolaroidText('save_failed_reopen_the_frame');return false;
      }
      if (take) {
        s.board=s.board.filter(v=>v.id!==c.id);
        s.hand.push({...c,slot:result.slot,mounted:false,pose:null});s.selected=null;
      } else {
        const placed={...c,pose:payload.pose,mounted:true},index=s.board.findIndex(v=>v.id===c.id);
        if (index<0) s.board.push(placed); else s.board[index]=placed;
        s.selected={...placed,pose:{...placed.pose}};
        s.hand=s.hand.filter(v=>v.id!==c.id);
      }
      s.over=false;
      if (take || !c.mounted) fillTray();
      status.textContent=take?PolaroidText('returned_to_inventory'):c.mounted?PolaroidText('position_saved'):PolaroidText('mounted');
      return true;
    } catch {
      if (state===s) { restore();status.textContent=PolaroidText('could_not_confirm_reopen_the_frame'); }
      return false;
    } finally {
      if (state===s) {s.saving=false;render();}
    }
  }
  function begin(e,card,source) {
    if (e.button!==0 || !state || state.saving || drag) return;
    if (changed() && state.selected.id!==card.id) {
      // Preserve the new gesture while the previous photo's final wheel adjustment is saved.
      const s=state,p=point(e);
      const queued={id:e.pointerId,source,pending:true,last:e,dx:card.mounted?card.pose.x-p.x:0,dy:card.mounted?card.pose.y-p.y:0};
      drag=queued;e.preventDefault();e.currentTarget.setPointerCapture(e.pointerId);
      save().then(ok=>{
        if (state!==s || drag!==queued) return;
        if (!ok) {drag=null;render();return;}
        select(card);queued.pending=false;
        if (queued.released) finish(queued.last);else move(queued.last);
      });
      return;
    }
    clearTimeout(adjustTimer);
    if (state.selected?.id!==card.id) select(card);
    if (!state.mine) return;
    e.preventDefault();
    const p=point(e),c=state.selected;
    drag={id:e.pointerId,source,dx:c.mounted?c.pose.x-p.x:0,dy:c.mounted?c.pose.y-p.y:0};
    e.currentTarget.setPointerCapture(e.pointerId);
    if (source==='board') {cv.focus();move(e);}
    render();
  }
  function move(e) {
    if (drag?.pending && e.pointerId===drag.id) {drag.last=e;return;}
    if (!state?.mine || state.saving || !state.selected || (drag && drag.id!==e.pointerId)) return;
    if (!drag && (state.selected.mounted || e.target!==cv)) return;
    const p=point(e);state.over=inside(p);
    if (state.over) Object.assign(state.selected.pose,{x:p.x+(drag?.dx||0),y:p.y+(drag?.dy||0)});
    render();
  }
  function finish(e) {
    if (!drag || drag.id!==e.pointerId || !state) return;
    if (drag.pending) {drag.last=e;drag.released=true;return;}
    move(e);
    const over=state.over;
    drag=null;
    if (over) save(); else restore();
    render();
  }
  function cancel(e) {
    if (drag?.id!==e.pointerId || !state) return;
    drag=null;restore();
  }
  function fillTray() {
    const s=state;
    tray.replaceChildren();
    const count=s.mine?s.hand.length:s.board.length;
    host.querySelector('.fe-count').textContent=count+PolaroidText('prints');
    if (!s.mine) return;
    for (const card of s.hand) {
      const el=document.createElement('button'),img=document.createElement('img'),label=document.createElement('span');
      el.type='button';el.className='fe-card';el.dataset.id=card.id;
      el.title=PolaroidText('inventory_slot')+card.slot+PolaroidText('slot');el.setAttribute('aria-label',el.title+PolaroidText('photo'));
      img.src=card.thumb;img.draggable=false;img.alt='';
      if(card.ink) FrameBoard.paper(card).then(tile=>{
        if(state===s && el.isConnected){img.src=tile.toDataURL();img.classList.add('annotated');}
      }).catch(()=>{});
      label.textContent=({classic:'600',pocket:'Pocket',slr:'SLR'}[card.model]||'Film')+' · '+String(card.slot).padStart(2,'0');
      el.append(img,label);tray.append(el);
      el.onpointerdown=e=>begin(e,card,'tray');
      el.onclick=e=>{if (e.detail===0 && !s.saving) {if(changed()) save().then(ok=>{if(ok && state===s) select(card)});else select(card);}};
    }
  }
  function close() {
    clearTimeout(adjustTimer);clearTimeout(developTimer);detailTicket++;
    state=null;drag=null;host.hidden=true;tray.replaceChildren();cv.getContext('2d').clearRect(0,0,cv.width,cv.height);
  }
  function open(data,rect) {
    close();
    const s={mine:data.mine,rect,board:Array.isArray(data.mounted)?data.mounted:[],
      hand:Array.isArray(data.cards)?data.cards:[],images:new Map()};
    state=s;host.hidden=false;host.tabIndex=-1;host.focus({preventScroll:true});
    host.querySelector('.fe-label').textContent=s.mine?PolaroidText('loose_prints'):PolaroidText('framed_photos');
    tray.hidden=!s.mine;status.textContent=s.mine&&!s.hand.length?PolaroidText('no_loose_prints_in_inventory'):'';
    cv.classList.toggle('editable',!!s.mine);layout();fillTray();render();
    for (const c of s.board) FrameBoard.paper(c).then(img=>{if(state===s && !s.images.has(c.id)){s.images.set(c.id,img);render();}}).catch(()=>{});
  }
  cv.onpointerdown=e=>{
    if (!state || state.saving) return;
    const p=point(e),draft=state.selected;
    const card=draft && !draft.mounted?draft:[...state.board].reverse().find(c=>FrameBoard.hit(c,p.x,p.y));
    if (card) begin(e,card,'board');
  };
  host.addEventListener('pointermove',move);
  host.addEventListener('pointerup',finish);
  host.addEventListener('pointercancel',cancel);
  host.addEventListener('lostpointercapture',e=>{if (!drag?.released) cancel(e);});
  cv.onpointerleave=()=>{if (!drag && state?.over && !state.selected?.mounted){state.over=false;render();}};
  function adjusted() {
    render();clearTimeout(adjustTimer);
    if (!drag && state.selected.mounted) adjustTimer=setTimeout(()=>save(),440);
  }
  host.addEventListener('wheel',e=>{
    if (!state?.mine || !state.selected || state.saving || !e.deltaY || (!drag && e.target!==cv)) return;
    e.preventDefault();
    const p=state.selected.pose;
    if (e.ctrlKey) {
      p.scale=Math.min(.64,Math.max(.20,Math.round((p.scale-Math.sign(e.deltaY)*.02)*100)/100));
      status.textContent=PolaroidText('size')+Math.round(p.scale/FrameBoard.defaults.scale*100)+'%';
    } else {
      p.angle=FrameBoard.rotate(p.angle,e.deltaY,e.shiftKey);
      status.textContent=p.angle+'°';
    }
    adjusted();
  },{passive:false});
  tray.addEventListener('wheel',e=>{
    if (drag || tray.scrollWidth<=tray.clientWidth || Math.abs(e.deltaX)>Math.abs(e.deltaY)) return;
    e.preventDefault();tray.scrollLeft+=e.deltaY;
  },{passive:false});
  async function exit() {
    if (!state || state.saving) return;
    if (drag) {drag=null;restore();}
    if (changed() && !await save()) return;
    if (state) post('frameExit');
  }
  async function manage(action) {
    const s=state;
    if (!s?.mine || s.saving || drag || (changed() && !await save()) || state!==s) return;
    s.saving=true;render();
    try {
      const result=await post('frameManage',{action});
      if(state===s && !result?.ok) status.textContent=result?.message||PolaroidText('cannot_edit_the_frame_right_now');
    } catch {if(state===s) status.textContent=PolaroidText('cannot_edit_the_frame_right_now');}
    finally {if(state===s){s.saving=false;render();}}
  }
  for(const action of ['move','pack']) button(action).onclick=()=>manage(action);
  button('take').onclick=()=>save(true);
  button('exit').onclick=exit;
  host.addEventListener('keydown',e=>{
    if (!state || state.saving) return;
    if (e.key==='Escape') {e.preventDefault();exit();return;}
    const c=state.selected;
    if (!state.mine || !c) return;
    if (e.key==='Enter' && e.target===cv && !c.mounted) {e.preventDefault();save();return;}
    const delta={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,1],ArrowDown:[0,-1]}[e.key];
    if (!delta) return;
    e.preventDefault();const step=e.shiftKey?.004:.001;
    c.pose.x+=delta[0]*step;c.pose.y+=delta[1]*step;state.over=true;cv.focus();adjusted();
  });
  window.addEventListener('resize',layout);
  window.addEventListener('message',({data:m})=>{if(m.type==='frameOpen')open(m.data,m.rect);if(m.type==='frameClose')close();});
})();
