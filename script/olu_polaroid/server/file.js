// Never serve a user-supplied URL or use a user-supplied filename. Strip metadata by decoding and re-encoding.
const fs=require('fs'),path=require('path'),crypto=require('crypto');const root=GetResourcePath(GetCurrentResourceName()),jpeg=require(path.join(root,'server/jpeg/index.js'));
fs.mkdirSync(path.join(root,'prints'), {recursive:true});
const uuid=/^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/;const prefix='data:image/jpeg;base64,';
function clean(input,size){if(typeof input!=='string'||input.length>(size===128?24600:365000)||!input.startsWith(prefix))throw Error('size/type');const raw=input.slice(prefix.length);if(!/^[A-Za-z0-9+/]+={0,2}$/.test(raw))throw Error('encoding');const b=Buffer.from(raw,'base64');if(b.length<100||b.readUInt16BE(0)!==65496||b.readUInt16BE(b.length-2)!==65497)throw Error('container');
 let sized=false;for(let i=2;i+4<=b.length;){const m=b[i+1],n=b.readUInt16BE(i+2);if(b[i]!==255||n<2||i+n+2>b.length)throw Error('marker');if(m===192){if(sized||n!==17||b[i+4]!==8||b.readUInt16BE(i+5)!==size||b.readUInt16BE(i+7)!==size||b[i+9]!==3)throw Error('dimensions');sized=true}if(m===218)break;if(![224,226,219,192,196,221].includes(m))throw Error('unsupported');i+=2+n}if(!sized)throw Error('missing frame');const im=jpeg.decode(b,{useTArray:true,tolerantDecoding:false,maxResolutionInMP:.27,maxMemoryUsageInMB:24});if(im.width!==size||im.height!==size)throw Error('decode');return im}
function file(id,thumb){if(!uuid.test(id))throw Error('invalid id');return path.join(root,'prints',id+(thumb?'.thumb':'')+'.jpg')}
function remove(id){for(const thumb of [true,false])try{fs.unlinkSync(file(id,thumb))}catch{}}
global.exports('FilmWrite',(image,thumb)=>{const id=crypto.randomUUID();try{const im=clean(image,512);const full=jpeg.encode(im,86).data;
// Derive the public thumbnail from the accepted print, never from another client-provided image.
const pixels=Buffer.alloc(128*128*4);for(let y=0;y<128;y++)for(let x=0;x<128;x++){const a=4*(y*128+x),b=4*(4*y*512+4*x);for(let k=0;k<3;k++)pixels[a+k]=(im.data[b+k]+im.data[b+8+k]+im.data[b+4096+k]+im.data[b+4104+k])>>2;pixels[a+3]=255}const small=jpeg.encode({data:pixels,width:128,height:128},65).data;fs.writeFileSync(file(id,false),full,{flag:'wx'});fs.writeFileSync(file(id,true),small,{flag:'wx'});return id}catch{remove(id);return false}});
global.exports('FilmRead',(id,thumb)=>{try{return prefix+fs.readFileSync(file(id,thumb===true)).toString('base64')}catch{return false}});
global.exports('FilmRollback',id=>{
  remove(id);
  if(typeof id==='string'&&uuid.test(id)){fs.rmSync(inkPath(id),{force:true});inkCache.delete(id);}
});

// Ink lives alongside the original JPEG. An empty cache entry also avoids disk reads for older prints.
const inkCache=new Map();
function remember(id,ink){
  inkCache.delete(id);inkCache.set(id,ink);
  if(inkCache.size>256)inkCache.delete(inkCache.keys().next().value);
  return ink;
}
function inkPath(id){return file(id,false).replace(/\.jpg$/,'.ink.json')}
function readInk(id){
  if(inkCache.has(id))return inkCache.get(id);
  try{return remember(id,JSON.parse(fs.readFileSync(inkPath(id),'utf8')))}
  catch(e){if(e.code==='ENOENT')return remember(id,false);throw e}
}
global.exports('FilmInk',(id,versionOnly)=>{
  if(typeof id!=='string'||!uuid.test(id))return versionOnly?0:false;
  const ink=readInk(id);return versionOnly?(ink.version||0):ink;
});
global.exports('FilmWriteInk',(id,expected,ink)=>{
  const previous=readInk(id);
  if((previous.version||0)!==expected || !fs.existsSync(file(id,false)))return false;
  const saved={...ink,version:expected+1},target=inkPath(id),tmp=target+'.tmp';
  try{fs.writeFileSync(tmp,JSON.stringify(saved));fs.renameSync(tmp,target);}
  finally{if(fs.existsSync(tmp))fs.unlinkSync(tmp)}
  return remember(id,saved);
});
