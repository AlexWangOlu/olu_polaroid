'use strict';
(() => {
  if(location.search)return;
  const field=document.createElement('textarea');
  field.style.cssText='position:fixed;width:1px;height:1px;opacity:0;pointer-events:none';
  field.hidden=true;document.body.append(field);
  let entry,requests=Promise.resolve();
  function send(done,cancel=false){
    if(!entry)return;
    const data={...entry,value:field.value,end:done,cancel};
    requests=requests.then(()=>fetch('https://'+GetParentResourceName()+'/bookTextInput',{
      method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)
    })).catch(()=>{});
    if(done){entry=null;field.hidden=true;field.blur();}
  }
  field.oninput=()=>send(false);
  field.onblur=()=>send(true);
  field.onkeydown=e=>{
    if(e.isComposing || e.keyCode===229)return;
    if(e.key==='Escape' || (e.key==='Enter' && !e.shiftKey)){
      e.preventDefault();send(true,e.key==='Escape');
    }
  };
  window.addEventListener('message',({data:m})=>{
    if(m.type==='bookTypingClose' && entry?.token===m.token){
      entry=null;field.hidden=true;field.blur();
    }
    if(m.type!=='bookTyping')return;
    entry={token:m.token,write:m.write};field.value=m.value;field.maxLength=m.limit;
    field.hidden=false;field.focus();field.setSelectionRange(m.start??field.value.length,m.end??field.value.length);
  });
})();
