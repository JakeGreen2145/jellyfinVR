shader_type canvas_item;
uniform vec4 base : source_color;
uniform vec4 tint : source_color;
uniform vec4 violet : source_color;
void fragment(){
	vec2 p=UV;
	float x=p.x;
	vec3 col=base.rgb;
	col+=0.19*violet.rgb*exp(-6.0*distance(p,vec2(0.13,0.35)));
	col+=0.14*tint.rgb*exp(-5.0*distance(p,vec2(0.39,0.72)));
	float a=0.0;
	for(int i=0;i<36;i++){
		float n=float(i)/35.0;
		float curve=0.73+0.16*sin(x*7.0+n*1.8-1.4)-0.13*x+n*0.16;
		float d=abs(p.y-curve);
		a+=0.055*exp(-d*530.0)+0.005*exp(-d*21.0);
	}
	col+=a*mix(violet.rgb,tint.rgb,smoothstep(0.0,0.45,x))*(1.0-smoothstep(0.28,0.73,x));
	COLOR=vec4(col,1.0);
}