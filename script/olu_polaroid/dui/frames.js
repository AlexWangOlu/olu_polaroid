'use strict';
// Shared by the viewfinder NUI, proof DUI and future print surfaces. Coordinates on 800 x 971.2 paper.
const FilmFrames=(()=>{
  const styles={classic:{paper:'#f2eee4',ink:'#414540',mark:'#aa5038',label:'INSTANT COLOR',window:[44.54,45.00,710.92,710.92]},
                cream:{paper:'#f5dfbd',ink:'#533d33',mark:'#d65e4b',label:'POCKET EDITION',window:[44.54,45.00,710.92,710.92]},graphite:{paper:'#292c2b',ink:'#e0ded3',mark:'#b5ab88',label:'GRAPHITE EDITION',window:[44.54,45.00,710.92,710.92]}};
  function aperture(w,h){const size=Math.round(.86*Math.min(w,h));return {x:Math.round((w-size)/2),y:Math.round((h-size)/2),size}}
  function draw(context,image,photo){const f=styles[photo.frameId]||styles.classic,c=context;c.save();c.scale(c.canvas.width/800,c.canvas.height/971.2);
    c.fillStyle=f.paper;c.fillRect(0,0,800,971.2);c.drawImage(image,...f.window);
    const ink=photo.ink;
    const useMargin=ink && ((ink.textArea==='margin' && (ink.signature||ink.date)) || (Array.isArray(ink.strokes) && ink.strokes.some(s=>s.space==='paper')));
    if(useMargin){
      c.fillStyle=f.ink;c.font='15px monospace';c.fillText('POLAROID  /  '+photo.stock,40,946);
    }else{
    c.fillStyle=f.ink;c.fillRect(41,818,718,1);c.font='500 24px monospace';c.fillText('POLAROID  /  '+photo.stock,40,871);
    c.font='15px monospace';c.fillText(f.label,42,908);c.textAlign='right';c.fillText('EV '+(photo.ev>0?'+':'')+photo.ev+'   /   No. '+String(photo.id).slice(0,8),758,905);
    c.fillStyle=f.mark;c.fillRect(736,850,22,5);
    }
    if(ink)FilmInk.draw(c,ink,f);
    c.restore();
  }
  return {aperture,draw,styles};
})();if(typeof module!=='undefined')module.exports=FilmFrames;
