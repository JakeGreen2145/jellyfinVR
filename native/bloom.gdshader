shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform vec3 energy;
#include "res://touch.gdshaderinc"
uniform float phase;
uniform float layer;
varying float hue;
varying float distance_fade;

void vertex() {
	float angle=UV.x*TAU;
	float orbit=UV.y;
	float q=phase+layer*2.0944;
	float t=orbit*TAU;
	float braid=sin(5.0*angle+t*3.0+q);
	float petals=cos(7.0*angle-t*2.0+q*0.72);
	float r=2.0+0.44*petals+0.26*braid+energy.x*0.8;
	float d=0.28*sin(3.0*angle+t*4.0-q)+energy.z*0.15*braid;
	float longitude=t+d+phase*0.055;
	float height=r*sin(angle)+0.42*braid*(1.0+energy.y);
	float radial=4.3+r*cos(angle);
	VERTEX=vec3(radial*sin(longitude),height,-radial*cos(longitude));
	hue=0.17*braid+0.09*petals+orbit*2.0+phase*0.06+layer*0.33;
	distance_fade=(0.5+0.5*cos(angle+PI))*smoothstep(0.32,0.78,length(normalize(VERTEX).xy));
	if(layer>2.5){
		float s=angle+phase*0.09;
		float fold=sin(s*8.0+phase*0.44);
		float lobe=cos(s*16.0+phase*0.88);
		float petal=0.6+0.48*fold+0.11*lobe;
		float radius=0.28+orbit*(2.9+energy.x*0.8)*(1.0+0.3*petal)+petal*0.41;
		float a=s+orbit*0.49+0.12*sin(t+phase);
		VERTEX=vec3(radius*cos(a),radius*sin(a),-3.7-0.44*fold-0.82*cos(t+phase*0.62)-0.36*energy.y);
		hue=orbit*1.47+0.14*fold+phase*0.085;
		distance_fade=0.95;
	}
	VERTEX=conduct(VERTEX);
}
void fragment() {
	float line=1.0-abs(2.0*UV2.x-1.0);
	vec3 rgb=0.5+0.5*cos(TAU*(hue+vec3(0.0,0.32,0.64)));
	float core=pow(line,15.0);
	ALBEDO=vec3(color_shift,1.0,2.1-color_shift)*rgb*rgb*(0.38+energy.y)+vec3(core*0.5);
	ALPHA=(0.06*line+0.25*pow(line,4.0)+0.65*core)*(layer>2.5 ? 1.0 : 0.05+0.90*distance_fade);
}
