shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, depth_draw_never;

uniform sampler2D movie : source_color, filter_linear, repeat_disable;
uniform float brightness=1.0;
uniform int stereo;
uniform bool hemisphere;
varying vec3 ray;

void vertex() {
	ray = VERTEX;
}

void fragment() {
	vec3 d = normalize(ray);
	float longitude = atan(d.x, -d.z);
	float latitude = asin(clamp(d.y, -1.0, 1.0));
	vec2 uv = vec2(0.5 + longitude / (hemisphere ? PI : TAU), 0.5 - latitude / PI);
	float edge = hemisphere ? smoothstep(0.0, 0.015, min(uv.x, 1.0 - uv.x)) : 1.0;
	if (stereo == 1) uv.x = (uv.x + float(VIEW_INDEX)) * 0.5;
	if (stereo == 2) uv.y = (uv.y + float(VIEW_INDEX)) * 0.5;
	ALBEDO = brightness * edge * texture(movie, uv).rgb;
}
