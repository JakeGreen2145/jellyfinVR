shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform vec3 energy;
#include "res://touch.gdshaderinc"
uniform float phase;
varying vec3 glow;
varying float top;
varying float facet;
varying float haze;

void vertex() {
	float id=float(INSTANCE_ID);
	float a=TAU*fract(id*0.61803398875);
	float radius=1.45+sqrt(id/1180.0)*15.0;
	float upper=mod(id,2.0)*2.0-1.0;
	float pulse=0.5+0.5*sin(1.9*radius-3.1*phase+3.0*sin(a*4.0+phase));
	float spike=pow(fract(id*0.45127),3.0);
	float height=0.85+0.65*radius+(1.7+energy.x*2.8)*pulse+spike*2.7;
	float level=max(0.38+0.64*abs(sin(a*3.0+phase*0.08)),4.1+radius*0.46-height*0.65);
	level+=max(0.0,3.0-radius)*0.45;
	vec2 axis=vec2(sin(a),cos(a));
	vec2 center=radius*axis;
	float scale=0.42+0.43*fract(id*0.3763);
	vec2 lateral=VERTEX.xz*scale;
	top=VERTEX.y*0.5+0.5;
	if(NORMAL.y>0.8)level-=0.26*(1.0-length(VERTEX.xz));
	VERTEX=vec3(center.x+lateral.x,upper*(level+(1.0-top)*height),center.y+lateral.y);
	float c=0.5+0.5*sin(a*3.0+radius*0.26+phase*0.24);
	glow=mix(vec3(0.04,0.87,1.0),vec3(1.0,0.02,0.37),c);
	glow=mix(glow,vec3(1.0,0.48,0.04),pow(c,8.0));
	facet=0.35+0.65*abs(dot(normalize(NORMAL.xz+vec2(0.001)),vec2(0.8,0.6)));
	haze=smoothstep(3.0,17.0,radius);
	VERTEX=conduct(VERTEX);
}
void fragment() {
	float edge=pow(abs(fract(UV.x*6.0)*2.0-1.0),18.0);
	float lit=pow(top,4.0)*facet*0.34+edge*top*0.42+pow(top,32.0)*0.55;
	vec3 color=glow*lit*(0.6+energy.y)+vec3(0.62,0.8,1.0)*pow(top,90.0)*0.6;
	ALBEDO=vec3(color_shift,1.0,2.1-color_shift)*mix(color,vec3(0.16,0.036,0.25),haze*0.9);
}
