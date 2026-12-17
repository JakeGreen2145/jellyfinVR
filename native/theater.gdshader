shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D panel_texture : source_color, filter_linear, repeat_disable;
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform float brightness=1.0;
uniform int stereo = 0;
uniform float strength = 0.014;
uniform int preview_eye = -1;

float smooth_depth(vec2 uv) {
	vec2 px=vec2(0.008,0.014);
	return 0.4*texture(depth_map,uv).r+0.15*(
		texture(depth_map,uv+px).r+texture(depth_map,uv-px).r+
		texture(depth_map,uv+vec2(px.x,-px.y)).r+texture(depth_map,uv-vec2(px.x,-px.y)).r);
}
void fragment() {
	vec2 uv=UV;
	float eye=preview_eye<0 ? float(VIEW_INDEX) : float(preview_eye);
	if (stereo==1) uv.x=0.5*(uv.x+eye);
	if (stereo==2) uv.y=0.5*(uv.y+eye);
	if (stereo==3) {
		// Inverse warp for each eye. Taper disparity to zero at the frame.
		float offset=(eye-0.5)*strength*smoothstep(0.0,0.05,min(uv.x,1.0-uv.x));
		float z=smooth_depth(uv)-0.48;
		uv.x+=offset*(smooth_depth(uv+vec2(offset*z,0.0))-0.48);
	}
	ALBEDO=brightness*texture(panel_texture,uv).rgb;
}
