'use strict';
(() => {
  if (location.search) return;
  const root = document.createElement('section');
  root.id = 'film-studio';
  root.hidden = true;
  root.setAttribute('role','dialog');
  root.setAttribute('aria-modal','true');
  root.setAttribute('aria-labelledby','film-studio-title');
  document.body.append(root);
  let mode, data, tab, draft, confirmation, busy, feedback, generation = 0;
  const models = [['mp_m_shopkeep_01',PolaroidText('general_store_clerk')],['s_f_y_shop_mid',PolaroidText('boutique_clerk')],['a_m_y_business_02',PolaroidText('suited_clerk')]];
  const money = n => '$' + Number(n).toLocaleString();
  const node = (tag, text, cls) => {
    const el = document.createElement(tag);
    if (text != null) el.textContent = text;
    if (cls) el.className = cls;
    return el;
  };
  function button(label, fn, primary) {
    const b=node('button',label,primary?'fs-primary':'');
    b.type='button'; b.onclick=fn; return b;
  }
  async function post(endpoint,payload) {
    const r = await fetch('https://'+GetParentResourceName()+'/'+endpoint,{
      method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)
    });
    if (!r.ok) throw new Error(PolaroidText('connection_interrupted_try_again'));
    return r.json();
  }
  function normalize(snapshot) {
    if (snapshot.frames) {
      snapshot.frames.rows=Object.values(snapshot.frames.rows || {});
      snapshot.vendors=Object.values(snapshot.vendors || {});
    }
    snapshot.catalog=Object.values(snapshot.catalog || {});
    return snapshot;
  }
  function close() { post('studioExit',{}).catch(()=>{}); hide(); }
  function hide() { generation++; root.hidden=true; root.replaceChildren(); }
  function announce(message) {
    feedback=message;
    const status=root.querySelector('[role=status]');
    if (status) status.textContent=message;
  }
  async function act(payload, message) {
    if (busy) return;
    const current=generation;
    busy=true; root.setAttribute('aria-busy','true');
    try {
      if (mode==='admin') payload.page ??= data.frames.page;
      const r=await post('studioAction',payload);
      if (current!==generation) return;
      if (!r.ok) { announce(r.message||PolaroidText('action_incomplete')); return; }
      if (r.frames || r.vendor) data=normalize(r);
      draft=null; confirmation=null; feedback=message || r.message || '';
      if (payload.action==='teleport') { close(); return; }
      render();
    } catch (err) { if (current===generation) announce(err.message); }
    finally { if (current===generation) { busy=false; root.removeAttribute('aria-busy'); } }
  }
  function vendorForm(v) {
    draft=v?{...v,prices:{...v.prices}}:{
      name:PolaroidText('camera_shop'), model:models[0][0], prices:Object.fromEntries(data.catalog.map(i=>[i.id,i.price]))
    };
    confirmation=null; feedback=''; render();
  }
  function labeled(text,input) {
    const field=node('label',null,'fs-field');field.append(node('span',text),input);return field;
  }
  function row(title, subtitle) {
    const r=node('div',null,'fs-row'), info=node('div',null,'fs-info');
    info.append(node('strong',title),node('small',subtitle)); r.append(info); return r;
  }
  function coords(v) { return [v.x,v.y,v.z].map(n=>Number(n).toFixed(1)).join(', ')+PolaroidText('world')+v.bucket; }
  function confirm(text,payload) { confirmation={text,payload}; feedback='';render(); }
  function edit(body) {
    const f=node('form');
    const name=node('input'); name.required=true; name.maxLength=40; name.value=draft.name;
    name.oninput=()=>{draft.name=name.value;};
    const model=node('select');
    for (const [id,title] of models) {const o=node('option',title);o.value=id;model.append(o);}
    model.value=draft.model; model.onchange=()=>{draft.model=model.value;};
    const fields=node('div',null,'fs-fields');
    fields.append(labeled(PolaroidText('shop_name'),name),labeled(PolaroidText('clerk_appearance'),model)); f.append(fields);
    for (const i of data.catalog) {
      const r=node('div',null,'fs-row'), l=node('label',null,'fs-check'), check=node('input');
      check.type='checkbox'; check.checked=Object.hasOwn(draft.prices,i.id); l.append(check,node('span',i.label));
      const price=node('input');price.type='number';price.min=1;price.max=1000000;price.required=true;
      price.value=draft.prices[i.id]??i.price;price.disabled=!check.checked;price.setAttribute('aria-label',i.label+PolaroidText('unit_price'));
      check.onchange=()=>{price.disabled=!check.checked;if(check.checked)draft.prices[i.id]=price.valueAsNumber;else delete draft.prices[i.id];};
      price.oninput=()=>{draft.prices[i.id]=price.valueAsNumber;};
      r.append(l,price);f.append(r);
    }
    const actions=node('div',null,'fs-actions');
    const save=node('button',draft.id?PolaroidText('save_shop'):PolaroidText('place_clerk_here'),'fs-primary');save.type='submit';
    actions.append(button(PolaroidText('back'),()=>{draft=null;render();}),save);f.append(actions);
    f.onsubmit=e=>{e.preventDefault();act({...draft,action:'vendorSave'},PolaroidText('shop_saved'));};
    body.append(f);
  }
  function frames(body) {
    const f=data.frames;
    if (!f.rows.length) body.append(node('p',PolaroidText('no_frames_have_been_placed'),'fs-empty'));
    for (const v of f.rows) {
      const r=row(PolaroidText('frame_alt')+v.id, v.owner+'　·　'+coords(v));
      r.append(button(PolaroidText('teleport'),()=>act({action:'teleport',id:v.id})),
        button(PolaroidText('delete'),()=>confirm(PolaroidText('delete_frame')+v.id+PolaroidText('the_owner_can_retrieve_prints_with_polaroid_recover'),{action:'archive',id:v.id})));
      body.append(r);
    }
    const pager=node('div',null,'fs-actions'), pages=Math.max(1,Math.ceil(f.total/25));
    const prev=button(PolaroidText('previous_page'),()=>act({action:'list',page:f.page-1})),next=button(PolaroidText('next_page'),()=>act({action:'list',page:f.page+1}));
    prev.disabled=f.page<=1;next.disabled=f.page>=pages;pager.append(prev,node('small',f.page+' / '+pages),next);body.append(pager);
  }
  function vendors(body) {
    body.append(button(PolaroidText('place_shop_here'),()=>vendorForm(null),true));
    if (!data.vendors.length) body.append(node('p',PolaroidText('stand_behind_the_counter_and_face_customers_before_placing_the_clerk'),'fs-empty'));
    for(const v of data.vendors) {
      const r=row(v.name,Object.keys(v.prices).length+PolaroidText('products')+coords(v));
      r.append(button(PolaroidText('edit'),()=>vendorForm(v)),button(PolaroidText('remove_shop'),()=>confirm(PolaroidText('remove_the_clerk_from')+v.name+PolaroidText('and_its_stock'),{action:'vendorRemove',id:v.id,revision:v.revision}))); body.append(r);
    }
  }
  function shop(body) {
    for(const i of data.catalog) {
      const price=data.vendor.prices[i.id];
      if (price==null) continue;
      const r=row(i.label,PolaroidText('unit_price_alt')+money(price));
      const pic=node('img');pic.src='https://cfx-nui-ox_inventory/web/images/'+i.id+'.png';pic.alt='';r.prepend(pic);
      const qty=node('select');qty.setAttribute('aria-label',i.label+PolaroidText('quantity'));
      for(let n=1;n<=10;n++){const o=node('option',n+PolaroidText('items'));o.value=n;qty.append(o);}
      const buy=button(PolaroidText('buy')+money(price),()=>act({action:'buy',item:i.id,count:Number(qty.value),revision:data.vendor.revision}),true);
      qty.onchange=()=>{buy.textContent=PolaroidText('buy')+money(price*Number(qty.value));};
      r.append(qty,buy);body.append(r);
    }
  }
  function render() {
    root.replaceChildren();
    const panel=node('div',null,'fs-panel'), header=node('header');
    const heading=node('h2',mode==='shop'?data.vendor.name:draft?(draft.id?PolaroidText('edit_shop'):PolaroidText('place_clerk')):PolaroidText('camera_administration'));
    heading.id='film-studio-title';const exit=button(PolaroidText('close'),close);
    header.append(heading,exit);panel.append(header);
    if (!draft) {
      const nav=node('nav');
      if(mode==='admin') {
        for(const [key,label] of [['frames',PolaroidText('world_frames')+data.frames.total],['vendors',PolaroidText('shops')+data.vendors.length]]) {
          const b=button(label,()=>{tab=key;confirmation=null;feedback='';render();},tab===key);nav.append(b);
        }
      } else nav.append(node('span',data.account==='bank'?PolaroidText('pay_from_bank'):PolaroidText('pay_with_cash')));
      nav.append(button(PolaroidText('refresh'),()=>act({action:'list'},PolaroidText('refreshed'))));panel.append(nav);
    }
    const body=node('main');
    if (confirmation) {
      body.append(node('p',confirmation.text));
      const actions=node('div',null,'fs-actions');
      actions.append(button(PolaroidText('cancel'),()=>{confirmation=null;render();}),button(PolaroidText('confirm_deletion'),()=>act(confirmation.payload,PolaroidText('deleted')),true));body.append(actions);
    } else if (draft) edit(body);
    else if (mode==='shop') shop(body);
    else if (tab==='frames') frames(body);
    else vendors(body);
    const status=node('footer',feedback);status.setAttribute('role','status');
    panel.append(body,status);root.append(panel);
  }
  window.addEventListener('message',({data:m})=>{
    if (m.type==='studioClose') hide();
    if (m.type!=='studioOpen') return;
    generation++; mode=m.mode; data=normalize(m.data); tab='frames'; draft=null; confirmation=null;busy=false;feedback='';
    root.removeAttribute('aria-busy');root.hidden=false;render();root.querySelector('button').focus();
  });
  window.addEventListener('keydown',e=>{if(!root.hidden && e.key==='Escape'){e.preventDefault();close();}});
})();
