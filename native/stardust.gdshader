shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
#include "res://touch.gdshaderinc"
uniform float phase;
uniform vec3 energy;
varying vec3 tint;
void vertex(){
	float id=float(INSTANCE_ID);
	float a=fract(id*0.61803399)*TAU+phase*0.073;
	float b=fract(id*0.375114)*2.0-1.0;
	float r=1.4+fract(id*0.71377)*7.0;
	vec3 dir=vec3(cos(a)*sqrt(1.0-b*b),b,sin(a)*sqrt(1.0-b*b));
	VERTEX=dir*r+VERTEX*(0.009+energy.z*0.028+0.006*sin(phase*2.0+id));
	tint=0.5+0.5*cos(a+vec3(0.0,2.0,4.0)+phase*0.28);
	VERTEX=conduct(VERTEX);
}
void fragment(){
	ALBEDO=vec3(color_shift,1.0,2.1-color_shift)*tint*1.35;
	ALPHA=0.8;
}
