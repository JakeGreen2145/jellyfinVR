uniform float color_shift=1.0;
uniform vec4 wand_a;
uniform vec4 wand_b;
vec3 bend(vec3 p,vec4 wand){
	vec3 delta=p-wand.xyz;
	return delta*(wand.w*1.3/(0.3+dot(delta,delta)));
}
vec3 conduct(vec3 p){
	return p+bend(p,wand_a)+bend(p,wand_b);
}
