shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 tint : source_color;
uniform bool lounge;
varying vec3 point;
varying vec3 normal_world;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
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
	ALBEDO = tint.rgb * light;
}
