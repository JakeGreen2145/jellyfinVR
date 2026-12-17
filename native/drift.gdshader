shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform vec3 energy;
#include "res://touch.gdshaderinc"
uniform float phase;
varying vec3 tint;
varying float opacity;
void vertex(){
	float id=float(INSTANCE_ID);
	float a=TAU*fract(id*0.618034)+phase*0.029;
	float distance_to_center=2.25+fract(id*0.3167)*10.0;
	float y=(fract(id*0.73863+0.552)-0.5)*7.5+sin(phase*0.58+id)*0.52;
	float scale=0.44+0.57*fract(id*0.526+0.21);
	float beat=sin(phase*2.6+id*1.9);
	float angle=UV.x*TAU;
	float h=UV.y;
	float radius=(0.76+0.12*beat+energy.x*0.25)*sin(h*1.84);
	float v=0.64*cos(h*1.84);
	float fold=cos(angle*12.0+phase*0.36);
	radius*=1.0+0.05*fold*h;
	vec3 p=vec3(radius*cos(angle),v+0.08*fold*pow(h,5.0),radius*sin(angle));
	float lines=pow(0.5+0.5*fold,12.0);
	opacity=0.075+0.21*lines+0.68*pow(h,14.0)+0.5*pow(1.0-h,6.0);
	if(UV2.x>0.5){
		float strand=UV2.y;
		float twist=angle+0.4*sin(3.0*h+phase+strand);
		float width=0.013+0.011*energy.z;
		float offset=VERTEX.x*width;
		float rad=0.18+0.36*fract(strand*0.37)+0.13*sin(h*8.0+id+phase+strand);
		p=vec3(rad*cos(twist)+offset,-0.12-h*(1.4+fract(strand*0.711)),rad*sin(twist)+offset);
		p.x+=h*0.36*sin(phase*1.8+h*6.0+id);
		opacity=0.82*(1.0-h);
	}
	float tilt=0.32*cos(2.0*a+phase*0.3);
	p.xy=mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*p.xy;
	VERTEX=p*scale+vec3(distance_to_center*sin(a),y,-distance_to_center*cos(a));
	tint=mix(vec3(0.03,0.9,1.0),vec3(0.94,0.11,0.79),fract(id*0.41))*(0.9+energy.y);
	VERTEX=conduct(VERTEX);
}
void fragment(){ALBEDO=vec3(color_shift,1.0,2.1-color_shift)*tint;ALPHA=opacity;}
