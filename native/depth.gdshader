shader_type canvas_item;
render_mode unshaded;
#include "res://depth.gdshaderinc"
uniform sampler2D frame : filter_linear, repeat_disable;

float distance_rgb(vec3 c,vec2 uv) {
	return dot(abs(texture(frame,uv).rgb-c),vec3(1.0/3.0));
}
vec4 contrast(vec3 c,vec2 uv,float scale) {
	vec2 d=scale/vec2(96.0,54.0);
	float a=distance_rgb(c,uv+vec2(d.x,0.0));
	float b=distance_rgb(c,uv-vec2(d.x,0.0));
	float u=distance_rgb(c,uv+vec2(0.0,d.y));
	float v=distance_rgb(c,uv-vec2(0.0,d.y));
	return vec4((a+b+u+v)*0.25,max(max(a,b),max(u,v)),u,v);
}
void fragment(){
	vec3 c=texture(frame,UV).rgb;
	float sat=max(max(c.r,c.g),c.b)-min(min(c.r,c.g),c.b);
	float depth=infer_depth(vec4(c,sat),vec4(abs(UV.x-0.5),UV.y,abs(UV.y-0.5),c.b-c.r),
		vec4(contrast(c,UV,1.0).xy,contrast(c,UV,4.0).xy),contrast(c,UV,12.0));
	COLOR=vec4(vec3(depth),1.0);
}
