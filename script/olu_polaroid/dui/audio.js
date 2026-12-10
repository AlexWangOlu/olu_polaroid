'use strict';
(() => {
  if(new URLSearchParams(location.search).has('paper'))return;
  let ctx;
  const buffers=new Map(), voices=new Set();
  function report(){
    fetch('https://olu_polaroid/cameraAudio',{method:'POST',headers:{'Content-Type':'application/json'},
      body:JSON.stringify({ready:ctx?.state==='running'})}).catch(()=>{});
  }
  function warm(){
    if(!ctx){
      ctx=new AudioContext();
      ctx.addEventListener('statechange',report);
      report();
    }
    if(ctx.state==='suspended')ctx.resume().catch(()=>{});
  }
  const common = new Set(['ratchet','pull','selector','advance','timer','timerLast','page','bookCover','pressPaper']);
  const models = new Set(['classic','pocket','slr']);
  function sample(name) {
    if (!buffers.has(name)) {
      const url = 'https://cfx-nui-oulu_camera_assets/audio/wav/' + name + '.wav';
      const pending = fetch(url).then(response => {
        if (!response.ok) throw new Error('Missing sample ' + name);
        return response.arrayBuffer();
      }).then(bytes => ctx.decodeAudioData(bytes)).catch(error => {
        buffers.delete(name);
        throw error;
      });
      buffers.set(name, pending);
    }
    return buffers.get(name);
  }
  async function play(m) {
    const cue = m.type === 'ratchet' ? 'ratchet' : m.sound;
    const model = models.has(m.model) ? m.model : 'classic';
    const name = cue === 'shutter' || cue === 'motor' ? model + '-' + cue : cue;
    if (name === cue && !common.has(cue)) return;
    warm();
    if (ctx.state !== 'running' || voices.size >= 12) return;
    const buffer = await sample(name);
    if (voices.size >= 12 || ctx.state !== 'running') return;
    const src = ctx.createBufferSource();
    src.buffer = buffer;
    let pan;
    if(m.type==='ratchet'){
      pan=ctx.createPanner();pan.panningModel='HRTF';pan.refDistance=.35;pan.maxDistance=15;
      pan.setPosition(m.x,m.z,-m.y);src.connect(pan).connect(ctx.destination);
    }else src.connect(ctx.destination);
    voices.add(src);src.onended=()=>{voices.delete(src);src.disconnect();pan?.disconnect()};
    src.start();
  }
  window.addEventListener('message',({data:m})=>{
    if(m.type==='finder'){if(!ctx||ctx.state==='suspended')warm();return}
    if(m.type==='ratchet'||m.type==='filmSound')play(m).catch(error => console.warn('[olu_polaroid] Audio:', error.message));
  });
})();
