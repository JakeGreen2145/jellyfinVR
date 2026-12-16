shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D panel_texture : source_color, filter_linear, repeat_disable;
uniform int stereo = 0;
void fragment() {
	vec2 uv = UV;
	float eye = float(VIEW_INDEX);
	if (stereo == 1) uv.x = 0.5 * (uv.x + eye);
	if (stereo == 2) uv.y = 0.5 * (uv.y + eye);
	ALBEDO = texture(panel_texture, uv).rgb;
}