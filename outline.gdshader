shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

global uniform float ps1_sil;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 ink : source_color = vec3(0.09, 0.08, 0.13);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin(vec2 uv, mat4 inv) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return -v.z / v.w;
}

void fragment() {
	vec2 px = max(1.0, VIEWPORT_SIZE.y / 900.0) / VIEWPORT_SIZE;
	float d = lin(SCREEN_UV, INV_PROJECTION_MATRIX);
	float dl = lin(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float dr = lin(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float du = lin(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float dd = lin(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float far = max(max(dl, dr), max(du, dd));
	float inv = 1.0 / d;
	float lx = abs(1.0 / dl + 1.0 / dr - 2.0 * inv);
	float ly = abs(1.0 / du + 1.0 / dd - 2.0 * inv);
	float curve = max(lx, ly) / inv;
	float e = step(0.12, curve) * step(max(0.9, d * 0.06), far - d);
	e *= 1.0 - smoothstep(35.0, 110.0, d);
	if (ps1_sil > 0.5) {
		e = 0.0;
	}
	ALBEDO = ink;
	ALPHA = e;
}
