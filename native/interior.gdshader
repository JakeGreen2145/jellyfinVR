shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 tint : source_color;
uniform bool lounge;
uniform sampler2D screen_light : source_color, repeat_disable, filter_linear;
uniform bool reactive=false;
uniform int packing=0;
varying vec3 bounce;
varying vec3 point;
varying vec3 normal_world;

void vertex() {
	bounce=vec3(0.0);
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (reactive) {
		vec2 center=vec2(0.5+0.22*tanh(point.x),0.5-0.16*tanh(point.y-1.4));
		vec2 span=vec2(packing==1?0.5:1.0,packing==2?0.5:1.0);
		for(int i=-1;i<=1;i++){
			for(int j=-1;j<=1;j++){
				bounce+=textureLod(screen_light,(center+vec2(float(i),float(j))*0.155)*span,0.0).rgb/9.0;
			}
		}
	}
}

void fragment() {
	float shade = 0.52 + 0.22 * normal_world.y + 0.12 * normal_world.z;
	float rim = min(min(UV.x, 1.0-UV.x), min(UV.y, 1.0-UV.y));
	float bevel = smoothstep(0.0, 0.025, rim);
	float glow = 0.0;
	if (lounge) {
		vec3 d = vec3(abs(point.x)-2.6, point.y-1.59, point.z+2.55);
		glow = 1.8 / (1.0 + dot(d,d));
	}
	vec3 light = vec3(shade * (0.83 + 0.17 * bevel)) + vec3(1.0,0.56,0.29) * glow;
	light *= 0.55+0.45*smoothstep(-1.0,2.0,point.y);
	if (max(max(tint.r,tint.g),tint.b)>0.65) light=vec3(1.0);
	ALBEDO = tint.rgb * light + bounce * (0.065 + 0.28 * tint.rgb) * (0.78 + 0.22 * normal_world.z);
}
