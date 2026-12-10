'use strict';
const FrameBoard=(()=>{
  const width=.256,height=.288,printW=.158,printH=.192;
  const defaults={x:0,y:0,angle:0,scale:.32};
  function axes(p){const a=p.angle*Math.PI/180;return [[Math.cos(a),Math.sin(a)],[-Math.sin(a),Math.cos(a)]]}
  function radius(p,b,a){return p.scale*(printW/2*Math.abs(a[0]*b[0][0]+a[1]*b[0][1])+printH/2*Math.abs(a[0]*b[1][0]+a[1]*b[1][1]))}
  function fits(p,cards,id){
    const b=axes(p);
    if(Math.abs(p.x)+radius(p,b,[1,0])>width/2||Math.abs(p.y)+radius(p,b,[0,1])>height/2)return false;
    return cards.every(c=>{
      if(c.id===id)return true;
      const q=c.pose,k=axes(q);
      return [...b,...k].some(a=>Math.abs((p.x-q.x)*a[0]+(p.y-q.y)*a[1])>=(radius(p,b,a)+radius(q,k,a))*.88);
    });
  }
  function empty(cards){
    if(fits(defaults,cards))return {...defaults};
    for(let y=14;y>=-14;y--)for(let x=-12;x<=12;x++){
      const p={...defaults,x:x*.008,y:y*.008};
      if(fits(p,cards))return p;
    }
    return {...defaults};
  }
  function hit(c,x,y){
    const p=c.pose,b=axes(p),dx=x-p.x,dy=y-p.y;
    return Math.abs(dx*b[0][0]+dy*b[0][1])<=printW*p.scale/2&&Math.abs(dx*b[1][0]+dy*b[1][1])<=printH*p.scale/2;
  }
  async function paper(card,detail){
    const cv=document.createElement('canvas');cv.width=480;cv.height=583;
    const ctx=cv.getContext('2d');ctx.fillStyle='#ede7d8';ctx.fillRect(0,0,cv.width,cv.height);
    const src=detail?.image||card.thumb;if(!src)return cv;
    const img=new Image();img.src=src;await img.decode();
    const frameId={classic:'classic',pocket:'cream',slr:'graphite'}[card.model];
    let developed=img;
    if(detail){const t=Math.min(1,(detail.ageMs||0)/Math.max(1,detail.durationMs));if(t<1){
      developed=document.createElement('canvas');developed.width=developed.height=512;
      Chemistry.paint(developed.getContext('2d'),img,t);
    }}
    FilmFrames.draw(ctx,developed,detail||{id:card.id,stock:card.stock||'',ev:0,frameId,ink:card.ink});return cv;
  }
  function draw(cv,cards,images,mark,invalid){
    const ctx=cv.getContext('2d');ctx.clearRect(0,0,cv.width,cv.height);
    const px=cv.width/width,py=cv.height/height;
    for(const c of cards){
      const p=c.pose,w=printW*p.scale,h=printH*p.scale;ctx.save();
      ctx.translate(cv.width/2+p.x*px,cv.height/2-p.y*py);ctx.scale(px,py);ctx.rotate(-p.angle*Math.PI/180);
      const image=images.get(c.id);
      if(image)ctx.drawImage(image,-w/2,-h/2,w,h);
      else{ctx.fillStyle='#e9e4d8';ctx.fillRect(-w/2,-h/2,w,h)}
      if(c.id===mark){
        ctx.strokeStyle='#212121';ctx.lineWidth=.0015;ctx.strokeRect(-w/2,-h/2,w,h);
        ctx.strokeStyle='#fff';ctx.lineWidth=.00085;if(invalid)ctx.setLineDash([.002,.002]);
        ctx.strokeRect(-w/2,-h/2,w,h);
      }
      ctx.restore();
    }
  }
  function rotate(angle,direction,fine){
    return ((angle-Math.sign(direction)*(fine?1:5)+540)%360)-180;
  }
  return {width,height,defaults,axes,fits,empty,hit,paper,draw,rotate};
})();
if(typeof module!=='undefined')module.exports=FrameBoard;
if(typeof window!=='undefined'&&!location.search){
  // The existing resource NUI paints on demand, then hands the bitmap to a static game texture.
  const queue=new Map();let busy=false;
  async function bake(){
    if(busy)return;busy=true;
    try{
      while(queue.size){
        const [id,job]=queue.entries().next().value;queue.delete(id);
        const cards=Array.isArray(job.cards)?job.cards:[],images=new Map();
        const cv=document.createElement('canvas');cv.width=512;cv.height=576;
        try{
          for(const card of cards)images.set(card.id,await FrameBoard.paper(card));
          if(queue.has(id))continue;
          FrameBoard.draw(cv,cards,images);
          const png=cv.toDataURL('image/png');
          await fetch('https://olu_polaroid/frameBaked',{method:'POST',headers:{'Content-Type':'application/json'},
            body:JSON.stringify({id,revision:job.revision,ticket:job.ticket,png})});
        }catch{}finally{cv.width=cv.height=0}
      }
    }finally{busy=false}
  }
  window.addEventListener('message',({data})=>{if(data.type==='bakeFrame'){queue.set(data.id,data);bake()}});
}
