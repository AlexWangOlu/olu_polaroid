'use strict';
// Stash only square viewfinder crops. Apply the chosen emulsion once to the assembled negative.
const InstantSequence = (() => {
  function canvas(size) {
    const cv = document.createElement('canvas'); cv.width = cv.height = size; return cv;
  }
  function crop(im, size) {
    const cv = canvas(size), ctx = cv.getContext('2d');
    const a = FilmFrames.aperture(im.naturalWidth, im.naturalHeight);
    ctx.imageSmoothingQuality = 'high'; ctx.drawImage(im,a.x,a.y,a.size,a.size,0,0,size,size);
    return cv;
  }
  async function contact(previous, current, decode) {
    if (!Array.isArray(previous) || previous.length !== 3) throw Error('three negatives required');
    const cv = canvas(512), ctx = cv.getContext('2d');
    ctx.fillStyle = '#ede6d4'; ctx.fillRect(0,0,512,512);
    for (let i=0; i<4; i++) {
      const im = i===3 ? crop(current,250) : await decode(previous[i]);
      try { ctx.drawImage(im,3+(i%2)*256,3+Math.floor(i/2)*256,250,250); }
      finally { if(i<3) im.removeAttribute('src'); }
    }
    return cv;
  }
  function outline(im) {
    const cv=canvas(192),ctx=cv.getContext('2d');ctx.drawImage(im,0,0,192,192);
    const pix=ctx.getImageData(0,0,192,192), p=pix.data, values=new Float32Array(192*192);
    for(let i=0;i<values.length;i++) values[i]=.2126*p[i*4]+.7152*p[i*4+1]+.0722*p[i*4+2];
    p.fill(0);
    for(let y=1;y<191;y++) for(let x=1;x<191;x++) {
      const i=y*192+x, gradient=Math.abs(values[i+1]-values[i-1])+Math.abs(values[i+192]-values[i-192]);
      p.set([255,214,143,Math.min(160,Math.max(0,(gradient-26)*2))],i*4);
    }
    ctx.putImageData(pix,0,0);return cv;
  }
  function negative(im) {
    const cv=canvas(512);
    cv.getContext('2d').drawImage(im,0,0,512,512);
    return cv;
  }
  function diptych(first,current) {
    if(!first)throw Error('missing left exposure');
    const cv=crop(current,512), ctx=cv.getContext('2d');
    ctx.drawImage(first,0,0,256,512,0,0,256,512);
    return cv;
  }
  return {crop,contact,outline,negative,diptych};
})();
