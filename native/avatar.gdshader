shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 fabric : source_color;
void fragment(){
	vec3 n=normalize(NORMAL);
	float light=0.52+0.45*dot(n,normalize(vec3(-0.5,0.75,0.6)));
	float rim=pow(1.0-clamp(dot(n,VIEW),0.0,1.0),3.0);
	ALBEDO=fabric*light+rim*(fabric*0.52+vec3(0.048,0.09,0.18));
}
