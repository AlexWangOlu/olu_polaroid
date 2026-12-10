precision highp float;
varying vec2 uv;
uniform sampler2D src;
uniform int pass, stock, look;
uniform float ev, thermal, seed;
vec3 sampleRGB(vec2 p){return texture2D(src,clamp(p,vec2(.001),vec2(.999))).rgb;}
float luma(vec3 c){return dot(c,vec3(.299,.587,.114));}
float hash(vec2 p){return fract(sin(dot(mod(p,256.),vec2(12.9898,78.233))+seed)*43758.5453);}
void main(){vec2 d=uv-.5;float r2=dot(d,d)*2.;vec3 c=sampleRGB(uv);
 if(pass==0){ // Barrel mapping, then lateral colour separation in lens coordinates.
   vec2 p=.5+d*(1.+.042*r2)/1.042, ca=.0028*r2*d;
   c=vec3(sampleRGB(p+ca).r,sampleRGB(p).g,sampleRGB(p-ca).b)*exp2(ev*.37);
   c=.046+.90*smoothstep(vec3(-.035),vec3(1.04),c); // Toe lifts blacks, shoulder limits white.
   c=mix(vec3(luma(c)),c,.83);if(stock==1)c=vec3(luma(c));if(stock==2)c=mix(vec3(.10,.085,.12),vec3(.95,.73,.45),luma(c));
   // Channel-selective filtration, not a global brightness preset. A red filter
   // changes the relative response of monochrome film before its final rolloff.
   float Y=luma(c);float shadow=1.-smoothstep(.12,.60,Y),high=smoothstep(.45,.92,Y);
   if(look==1)c=mix(vec3(Y),c,.90)+vec3(.043,.009,-.046)*(.4+.6*high);
   if(look==2)c=c*vec3(.90,.99,1.085)+vec3(-.014,.006,.046)*shadow;
   if(look==4)c=vec3(smoothstep(.025,.96,dot(sampleRGB(p),vec3(.66,.29,.05))*exp2(ev*.37)))*.89+.052;
   if(look==5)c=vec3(smoothstep(.055,.95,c.r),pow(max(c.g,0.),.86),.09+.78*smoothstep(.035,.96,c.b))+vec3(-.016,.034,.022)*shadow;
   if(look==6)c=vec3(.025+.94*smoothstep(.10,.89,Y));
   if(look==7){ // Pigment density fades from Prussian blue to warm paper.
     float density=smoothstep(.06,.94,Y);
     c=mix(vec3(.035,.115,.24),vec3(.37,.62,.72),density);
     c=mix(c,vec3(.95,.93,.84),smoothstep(.47,.98,density));
   }
   if(look==8){ // Retained-silver look: steep density curve and subdued dyes.
     float silver=smoothstep(.095,.88,Y);
     c=vec3(silver)+(c-Y)*.46+vec3(-.025,.002,.02)*shadow;
   }
   if(look==9){
     float redDose=dot(c,vec3(.54,.34,.12));
     c=mix(vec3(.10,.033,.024),vec3(.89,.30,.085),smoothstep(.04,.73,redDose));
     c=mix(c,vec3(.99,.81,.48),smoothstep(.40,.95,redDose));
   }
   if(look==10){ // Visible green dominance is a creative proxy for foliage.
     float foliage=smoothstep(.012,.16,c.g-max(c.r*.92,c.b));
     c=mix(c*vec3(.94,.97,1.04),vec3(.16+.98*Y,.07+.58*Y,.22+.88*Y),foliage);
   }
   if(look==12){
     float red=smoothstep(.045,.22,c.r-max(c.g,c.b));
     c=mix(vec3(Y)*vec3(.94,.96,1.),c,red);
   }
   c=(c-.5)*(1.+thermal*.07)+.5+vec3(.022,0.,-.024)*thermal;
 }else if(pass==1){ // Halation: blur bright neighbours only, red layer scatters further.
   float halo=0.;for(int i=0;i<8;i++){float a=float(i)*.7854;vec2 v=vec2(cos(a),sin(a))/512.;halo+=smoothstep(.66,.92,luma(sampleRGB(uv+v*2.5)))+smoothstep(.72,.94,luma(sampleRGB(uv+v*5.)));}if(look==3)c=mix(c,vec3(luma(c)),.10)+vec3(.024,.020,.018);c+=halo/16.*(look==3?2.65:1.)*(stock==1?vec3(.048):vec3(.085,.034,.015));
   if(look==11){ // Cross-screen flare from compact highlights, on two angled axes.
     vec3 streak=vec3(0.);
     for(int j=1;j<=12;j++){
       float stepPx=float(j)*1.6/512., weight=1.-float(j)/13.;
       vec2 a=vec2(.94,.342)*stepPx,b=vec2(-.342,.94)*stepPx;
       vec3 l=sampleRGB(uv+a),r=sampleRGB(uv-a),u=sampleRGB(uv+b),v=sampleRGB(uv-b);
       streak+=weight*(l*smoothstep(.71,.91,luma(l))+r*smoothstep(.71,.91,luma(r))+u*smoothstep(.71,.91,luma(u))+v*smoothstep(.71,.91,luma(v)));
     }
     c+=streak*.073*(1.-smoothstep(.53,.89,luma(c)));
   }
 }else if(pass==2){ // Radial edge defocus; keep central subject sharp.
   vec2 k=vec2((look==3?4.8:2.1)/512.)*smoothstep(.16,.92,r2);c=.40*c+.15*(sampleRGB(uv+vec2(k.x,0))+sampleRGB(uv-vec2(k.x,0))+sampleRGB(uv+vec2(0,k.y))+sampleRGB(uv-vec2(0,k.y)));
 }else{ // At output resolution only: fine grain + coarse correlated dye clouds, then cos^4 falloff.
   vec2 px=floor(uv*512.);float n=(hash(px)-.5)*.75+(hash(floor(px/2.))-.5)*.25;c+=n*(look==6?1.6:look==3?.62:1.)*(.012+.058*sin(clamp(luma(c),0.,1.)*3.14159));c*=pow(inversesqrt(1.+.155*r2),4.);
 }if(stock==1||look==4||look==6)c=vec3(luma(c));gl_FragColor=vec4(clamp(c,0.,1.),1.);}
