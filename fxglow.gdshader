shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;

void fragment() {
	ALBEDO = tint.rgb * (1.0 + glow * 0.35);
	ALPHA = tint.a;
}
