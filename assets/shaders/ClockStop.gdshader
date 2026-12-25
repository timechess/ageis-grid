shader_type canvas_item;
render_mode unshaded;
uniform sampler2D view : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 origin;
uniform vec2 kick;
uniform float wave;
uniform float mono;
uniform float recoil;
uniform float cut;
uniform float weak;
uniform float zoom;
float lum(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
float hash(float v){return fract(sin(v*134.21)*831.31);}
void fragment(){
 vec2 size=1./SCREEN_PIXEL_SIZE;
 vec2 p=SCREEN_UV*size-origin;
 float far_d=length(max(origin,size-origin));
 float r=length(p);
 vec2 axis=p/max(r,.001);
 float angle=atan(p.y,p.x);
 float dist=r-far_d*mix(-.09,1.13,wave);
 float edge=exp(-abs(dist)*.016);
 float shock=exp(-abs(r-far_d*recoil)*.017)*step(.001,recoil)*(1.-smoothstep(.7,1.,recoil));
 vec2 offset=(axis*(edge*8.+shock*13.)-kick)*weak;
 vec2 uv=(p/(1.+zoom*weak)+origin+offset)/size;
 vec3 base=texture(view,uv).rgb;
 float v=lum(base);
 float bw=(1.-smoothstep(-44.,44.,dist))*mono;
 vec3 gray=vec3(.008+.99*pow(max(v,0.),.85));
 vec3 c=mix(base,gray,bw);
 float tooth=pow(max(cos(angle*60.),0.),14.);
 float rim=exp(-abs(dist)*.62)+.5*exp(-abs(dist+11.)*.86);
 c+=vec3(.7,.88,1.)*(edge*.145+rim*.53+tooth*exp(-abs(dist+22.)*.09)*.78)*mono;
 c+=vec3(.44,.68,.95)*shock*.24*weak;
 if(cut>0.){
  vec2 px=SCREEN_PIXEL_SIZE*1.55;
  float gradient=abs(v-lum(texture(view,uv+px).rgb))+abs(v-lum(texture(view,uv-px).rgb));
  float ink=smoothstep(.25,.49,v+gradient*.86);
  float ray=hash(floor(angle*155.));
  float strokes=step(.89,ray)*smoothstep(.12+ray*.31,.94,r/far_d);
  float print_value=max(ink,strokes);
  if(cut>1.5){
    float bloom=1.-smoothstep(.08,.68,r/far_d);
    print_value=mix(print_value,1.-print_value,bloom);
  }
  c=mix(c,vec3(print_value),weak);
 }
 COLOR=vec4(c,1.);
}
