shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform vec3 energy;
#include "res://touch.gdshaderinc"
uniform float phase;
varying vec3 tint;
float hash(float x){return fract(sin(x*1.31)*4375.543);}
void vertex(){
	float id=float(INSTANCE_ID);
	float r=hash(id+45.8);
	float t=hash(id+7.1);
	float z=hash(id+91.0)-0.5;
	float a=mod(id,3.0)*TAU/3.0+6.8*sqrt(r)+t*t*1.6+phase*0.16;
	float radius=0.23+r*8.7;
	float dust=hash(id+144.91);
	float pulse=0.5+0.5*cos(phase*3.0-r*13.0);
	vec3 p=vec3(radius*cos(a),z*(0.18+t*t*1.3+energy.x*0.8),radius*sin(a));
	p.y+=0.6*sin(a*2.0+phase*0.28)*r;
	p.yz=mat2(vec2(0.84,0.543),vec2(-0.543,0.84))*p.yz;
	p.xy=mat2(vec2(0.94,0.342),vec2(-0.342,0.94))*p.xy;
	p.z-=4.1;
	if(mod(id,5.0)<1.0) p=-p;
	float size=(0.013+pow(dust,6.0)*0.049)*(0.9+pulse*energy.z*2.4);
	// The dust is distributed through space. Each particle faces the eye.
	VERTEX=p+transpose(mat3(MODELVIEW_MATRIX))*VERTEX*(size*2.8);
	vec3 hot=vec3(1.0,0.52,0.12);
	vec3 cool=mix(vec3(0.085,0.36,1.0),vec3(0.61,0.09,1.0),t);
	tint=mix(hot,cool,smoothstep(0.02,0.5,r))*(0.4+dust+energy.y*pulse);
	tint+=vec3(1.0,0.8,0.53)*pow(1.0-r,15.0);
	VERTEX=conduct(VERTEX);
}
void fragment(){
	float r=length(UV*2.0-1.0);
	ALBEDO=vec3(color_shift,1.0,2.1-color_shift)*tint;
	ALPHA=exp(-14.0*r*r)+0.09*exp(-3.0*r*r);
}
