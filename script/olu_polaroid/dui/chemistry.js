'use strict';
// Time only; no motion/input influences chemistry. Interpolate optical density, saturation and dye cast independently.
const Chemistry=(()=>{const stops=[[0,.015,0,8,12,12],[.08,.07,.03,2,17,16],[.25,.30,.24,-8,17,22],[.55,.70,1.18,15,-15,20],[.85,.94,.91,3,1,2],[1,1,1,0,0,0]];
 function profile(p){p=Math.max(0,Math.min(1,p));const i=stops.findIndex((k,n)=>n>0&&p<=k[0]);const a=stops[i-1],b=stops[i];let t=(p-a[0])/(b[0]-a[0]);t=t*t*(3-2*t);return a.slice(1).map((v,n)=>v+(b[n+1]-v)*t)}
 function paint(c,img,p){const [density,sat,r,g,b]=profile(p);c.fillStyle='#f4f1e9';c.fillRect(0,0,512,512);c.save();c.globalAlpha=density;c.filter=`saturate(${sat}) contrast(${.45+.55*density})`;c.drawImage(img,0,0,512,512);c.restore();if(p<1){c.fillStyle=`rgba(${128+r*5},${128+g*5},${128+b*5},${(1-density)*.16})`;c.fillRect(0,0,512,512)}}return {profile,paint}})();if(typeof module!=='undefined')module.exports=Chemistry;
