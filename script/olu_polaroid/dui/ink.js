'use strict';
const FilmInk={
  draw(ctx,ink,frame){
    if(!ink)return;
    const [x,y,w,h]=frame.window;
    for(const line of Array.isArray(ink.strokes)?ink.strokes:[]){
      const xy=line.xy,paper=line.space==='paper';
      ctx.save();ctx.translate(paper?0:x,paper?0:y);
      const width=paper?800:w,height=paper?971.2:h;
      ctx.beginPath();ctx.rect(0,0,width,height);ctx.clip();
      const px=i=>xy[i]*width/1023,py=i=>xy[i]*height/1023;
      ctx.lineJoin='round';ctx.lineCap='round';ctx.lineWidth=7*w/1023;
      ctx.strokeStyle=ctx.fillStyle=line.pen==='white'?'#fffdf4':'#191917';
      ctx.beginPath();
      if(xy.length===2){ctx.arc(px(0),py(1),ctx.lineWidth/2,0,Math.PI*2);ctx.fill();}
      else {ctx.moveTo(px(0),py(1));for(let i=2;i<xy.length;i+=2)ctx.lineTo(px(i),py(i+1));ctx.stroke();}
      ctx.restore();
    }
    const margin=ink.textArea==='margin';
    ctx.save();ctx.translate(x,margin?771:y);ctx.scale(w/1023,h/1023);
    if(!margin){ctx.beginPath();ctx.rect(0,0,1023,1023);ctx.clip();}
    ctx.lineJoin='round';ctx.fillStyle=margin?frame.ink:'#fffdf4';ctx.strokeStyle='rgba(22,20,19,.83)';ctx.lineWidth=4;
    ctx.textAlign='left';ctx.textBaseline='bottom';ctx.font='italic 50px Georgia,"KaiTi","Microsoft YaHei",serif';
    if(ink.signature){
      const limit=ink.date?590:940;if(!margin)ctx.strokeText(ink.signature,38,988,limit);
      ctx.fillText(ink.signature,margin?0:38,margin?165:988,limit);
    }
    if(ink.date){
      ctx.textAlign='right';ctx.font='32px "Courier New",monospace';const stamp=ink.date.replace(/-/g,'.');
      if(!margin)ctx.strokeText(stamp,986,984);ctx.fillText(stamp,margin?1023:986,margin?161:984);
    }
    ctx.restore();
  }
};
