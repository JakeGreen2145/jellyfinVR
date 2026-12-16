shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;

// Broad, low-intensity bounced light. Sample the video on the GPU only.
// Both eyes see the same lighting, including with packed stereo video.
uniform sampler2D panel_texture : source_color, filter_linear, repeat_disable;
uniform int stereo;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	vec2 outside = max(abs(p) - 0.5, vec2(0.0));
	float falloff = 1.0 - smoothstep(0.0, 0.5, length(outside));
	vec2 uv = 0.5 + clamp(p, vec2(-0.32), vec2(0.32));
	vec2 span = vec2(stereo == 1 ? 0.5 : 1.0, stereo == 2 ? 0.5 : 1.0);
	vec3 light = vec3(0.0);
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			light += texture(panel_texture, (uv + 0.15 * vec2(float(i), float(j))) * span).rgb;
		}
	}
	ALBEDO = vec3(0.0007, 0.0009, 0.0019) + light / 9.0 * 0.09 * falloff * falloff;
}
