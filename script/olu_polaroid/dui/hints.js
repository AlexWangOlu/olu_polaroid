'use strict';
(() => {
  if(location.search)return;
  const cards={
    shop:[PolaroidText('camera_shop'),[[PolaroidText('view_products'),'@shop']]],
    place:[PolaroidText('place_frame'),[[PolaroidText('rotate_frame'),'@up','/','@down'],[PolaroidText('set_down'),'@use'],[PolaroidText('cancel'),'@back']]],
    aim:[PolaroidText('aim_at_a_flat_table_or_floor'),[[PolaroidText('rotate_frame'),'@up','/','@down'],[PolaroidText('cancel'),'@back']]],
    frameOwner:[PolaroidText('frame'),[[PolaroidText('arrange_photos'),'@frame']]],
    frameGuest:[PolaroidText('frame'),[[PolaroidText('inspect'),'@frame']]],
    framePick:[PolaroidText('arrange_prints'),[[PolaroidText('drag_a_print_to_the_frame'),PolaroidText('click_and_drag')],[PolaroidText('back'),'ESC']]],
    frameSelect:[PolaroidText('arrange_prints'),[[PolaroidText('select_original'),PolaroidText('left_click')],[PolaroidText('back'),'ESC']]],
    frameEmpty:[PolaroidText('no_photos_in_the_frame_yet'),[[PolaroidText('back'),'ESC']]],
    framePlace:[PolaroidText('choose_a_spot'),[[PolaroidText('mount_here'),PolaroidText('left_click')],[PolaroidText('rotate'),PolaroidText('scroll')],[PolaroidText('fine_rotation'),'SHIFT',PolaroidText('scroll')],[PolaroidText('resize'),'CTRL',PolaroidText('scroll')],[PolaroidText('nudge_position'),PolaroidText('arrow_keys')],[PolaroidText('back'),'ESC']]],
    frameDrop:[PolaroidText('place_print'),[[PolaroidText('mount_here'),PolaroidText('release_left_button')],[PolaroidText('rotate'),PolaroidText('scroll')],[PolaroidText('fine_rotation'),'SHIFT',PolaroidText('scroll')],[PolaroidText('resize'),'CTRL',PolaroidText('scroll')]]],
    frameBlocked:[PolaroidText('no_room_here'),[[PolaroidText('choose_an_open_spot'),PolaroidText('move_mouse')],[PolaroidText('adjust_angle'),PolaroidText('scroll')],[PolaroidText('resize'),'CTRL',PolaroidText('scroll')]]],
    frameMounted:[PolaroidText('adjust_print'),[[PolaroidText('move'),PolaroidText('click_and_drag')],[PolaroidText('rotate'),PolaroidText('scroll')],[PolaroidText('fine_rotation'),'SHIFT',PolaroidText('scroll')],[PolaroidText('resize'),'CTRL',PolaroidText('scroll')],[PolaroidText('nudge_position'),PolaroidText('arrow_keys')],[PolaroidText('back'),'ESC']]],
    frameSaving:[PolaroidText('saving'),[]],
    visitor:[PolaroidText('view_frame'),[[PolaroidText('view_original'),PolaroidText('left_click')],[PolaroidText('back'),'ESC']]],
    hand:[PolaroidText('holding_a_print'),[[PolaroidText('enlarge'),'@near'],[PolaroidText('write_on_the_print'),'@write'],[PolaroidText('look_around'),PolaroidText('mouse')],[PolaroidText('put_away'),'@use']]],
    zoom:[PolaroidText('view_original'),[[PolaroidText('write_on_the_print'),'@write'],[PolaroidText('return_to_hand_alt'),'@near','/','@back'],[PolaroidText('put_away'),'@use']]],
    ink:[PolaroidText('write_on_the_print'),[[PolaroidText('draw'),PolaroidText('click_and_drag')],[PolaroidText('undo_stroke'),'CTRL','Z'],[PolaroidText('cancel'),'ESC']]],
    review:[PolaroidText('photo_review'),[[PolaroidText('return_to_finder'),'@review','/','@back']]],
    loadingProof:[PolaroidText('developing_proof'),[[PolaroidText('return_to_finder'),'@proof','/','@back']]],
    proof:[PolaroidText('filter_proof'),[[PolaroidText('change_filter'),'@filter'],[PolaroidText('return_to_finder'),'@proof','/','@back']]],
    bookHand:[PolaroidText('holding_the_album'),[[PolaroidText('look_closer'),'@near'],[PolaroidText('put_away'),'@back']]],
    bookNear:[PolaroidText('inspect_album'),[[PolaroidText('enter_edit_mode'),'@cursor'],[PolaroidText('turn_page'),'@prev','/','@next'],[PolaroidText('return_to_hand'),'@near'],[PolaroidText('put_away'),'@back']]],
    bookMouse:[PolaroidText('edit_pages'),[[PolaroidText('exit_edit_mode'),'@cursor'],[PolaroidText('drag_page_edge'),'@shutter'],[PolaroidText('drag_print'),'@shutter'],[PolaroidText('rotate_print'),'@up','/','@down']]],
    bookWrite:[PolaroidText('write_in_the_album'),[[PolaroidText('done'),'ENTER'],[PolaroidText('new_line'),'SHIFT','ENTER'],[PolaroidText('cancel_typing'),'ESC']]],
    album:[PolaroidText('read_album'),[[PolaroidText('turn_page'),'@prev','/','@next'],[PolaroidText('close_book'),'@back']]],
    blocked:[PolaroidText('free_an_inventory_slot'),[[PolaroidText('collect_print'),'@use']]],
    eject:[PolaroidText('ejecting_catching_print'),[]]
  };
  cards.raising=[PolaroidText('raising_camera'),[]];
  cards.countdown=[PolaroidText('self_timer_countdown'),[[PolaroidText('lower_camera_to_cancel'),'@back']]],
  cards.processing=[PolaroidText('processing'),[]];
  cards.loadingReview=[PolaroidText('retrieving_print'),[[PolaroidText('return_to_finder'),'@back']]];
  for(const [id,title,feature,sequence] of [
    ['classic','600 Classic',PolaroidText('flash'),PolaroidText('side_by_side')],['pocket','Pocket Instant',PolaroidText('self_timer'),PolaroidText('four_panel_story')],['slr','Analog SLR',PolaroidText('change_focal_length'),PolaroidText('double_exposure')]
  ]){
    const controls=[[PolaroidText('shutter'),'@shutter'],[PolaroidText('exposure'),'@up','/','@down'],[PolaroidText('filter'),'@filter'],[PolaroidText('proof'),'@proof'],[feature,'@feature'],[sequence,'@sequence']];
    cards['finder_'+id]=[title,[...controls,[PolaroidText('lower_camera'),'@back']]];
    cards['finder_'+id+'_review']=[title,[...controls,[PolaroidText('review'),'@review'],[PolaroidText('lower_camera'),'@back']]];
  }
  const rail=document.createElement('aside');rail.id='camera-hints';rail.setAttribute('aria-label',PolaroidText('instant_camera_controls'));rail.hidden=true;
  const notice=document.createElement('div');notice.id='camera-notice';notice.setAttribute('role','status');notice.hidden=true;
  document.body.append(rail,notice);
  let mode,detail,editMode,displayed,noticeTimer;
  let bindings={};
  function render(){
    const active=editMode||mode,caption=editMode?'':detail,stamp=(active||'')+'|'+(caption||'');
    if(stamp===displayed)return;
    displayed=stamp;rail.replaceChildren();const card=cards[active];rail.hidden=!card;
    if(!card)return;
    const title=document.createElement('div');title.className='ch-title';title.textContent=card[0]+(caption && !['frameOwner','frameGuest'].includes(active)?' · '+caption:'');rail.append(title);
    for(const [label,...keys] of card[1]){
      const row=document.createElement('div');row.className='ch-row';
      const action=document.createElement('span');action.className='ch-action';action.textContent=label;
      const group=document.createElement('span');group.className='ch-keys';
      for(let i=0;i<keys.length;i++){
        if(i>0&&keys[i]!=='/'&&keys[i-1]!=='/')group.append(separator('+'));
        if(keys[i]==='/'){group.append(separator('/'));continue}
        const cap=document.createElement('kbd');cap.textContent=keys[i].startsWith('@')?(bindings[keys[i].slice(1)]||PolaroidText('unbound')):keys[i];group.append(cap);
      }
      row.append(action,group);rail.append(row);
    }
  }
  function separator(t){const s=document.createElement('span');s.className='ch-join';s.textContent=t;return s}
  function alert(msg){
    clearTimeout(noticeTimer);notice.textContent=msg;notice.hidden=false;
    noticeTimer=setTimeout(()=>{notice.hidden=true},3100);
  }
  window.addEventListener('message',({data:m})=>{
    if(m.type==='polaroidBindings'){bindings=m.keys;displayed=null;render()}
    if(m.type==='polaroidHint'){mode=m.mode;detail=m.detail;render()}
    if(m.type==='frameClose'){editMode=null;render()}
    if(m.type==='polaroidNotice'&&m.message)alert(m.message);
    if(m.type==='exposing'){rail.style.visibility=m.on?'hidden':'';notice.style.visibility=m.on?'hidden':''}
    if(m.type==='finderOff'){rail.style.visibility='';notice.style.visibility=''}
  });
  if(typeof GetParentResourceName==='function')fetch('https://'+GetParentResourceName()+'/polaroidHintsReady',{method:'POST',body:'{}'}).catch(()=>{});
  window.addEventListener('polaroidFrameStep',e=>{editMode=e.detail;render()});
})();
