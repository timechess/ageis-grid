shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float age;
uniform float span;
uniform float force;
uniform float half_width;
uniform float shot;
float hash(float i){return fract(sin(i*73.17+shot*27.0)*4375.83);}
float noise(float u){
 float t=fract(u);
 return mix(hash(floor(u)),hash(floor(u)+1.),t*t*(3.-2.*t));
}
void fragment(){
 float x=UV.x;
 float y=(UV.y-.5)*200.;
 float travel=.085*x;
 float t=age-travel;
 float rise=smoothstep(0.,.019,t);
 float fade=1.-smoothstep(.045,.172,t);
 float front=exp(-abs(t-.009)*125.);
 float pulse=exp(-abs(t-.035)*31.);
 float u=x*span-age*3650.;
 float curl=noise(u*.016)*.65+noise(u*.04)*.35;
 float radius=half_width;
 radius*=max(.001,rise*fade);
 float r=abs(y);
 float zone=r/(radius+.001);
 float core=1.-smoothstep(.72,1.,zone);
 float edge=exp(-abs(zone-1.18)*4.);
 float halo=exp(-r/(radius*(1.9+force*.4)+1.));
 float helix=sin(x*span*.018-age*71.+shot)*radius*1.8;
 float thread=exp(-abs(y-helix)*.65)*smoothstep(.23,.68,noise(u*.007));
 float filament=exp(-abs(r-radius*(1.85+.7*curl))*.45)*step(.42,noise(u*.009));
 float fracture=noise(u*.055+y*.025);
 float body=(core*(1.12+.28*pulse)+edge*.29+thread*.92+filament*.79+halo*.31);
 body*=mix(smoothstep(0.,.34,fracture),1.,fade);
 float ghost=.52*exp(-r*.37)*(1.-smoothstep(.10,.212,t))*smoothstep(.06,.09,t)*smoothstep(.18,.72,noise(x*span*.016-age*4.));
 float tip=front*exp(-r/24.)*.86;
 vec3 rgb=mix(vec3(.39,.46,1.),vec3(.72,.95,1.),core);
 COLOR=vec4(rgb*(body*rise*fade+ghost+tip*smoothstep(0.,.01,t)),1.);
}
