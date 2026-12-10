shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

global uniform float ps1_sil;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D norm_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec3 ink : source_color = vec3(0.09, 0.08, 0.13);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin(vec2 uv, mat4 inv) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 nrm(vec2 uv) {
	return texture(norm_tex, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	vec2 px = max(1.0, VIEWPORT_SIZE.y / 360.0) / VIEWPORT_SIZE;
	float d = lin(SCREEN_UV, INV_PROJECTION_MATRIX);
	float dl = lin(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float dr = lin(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float du = lin(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float dd = lin(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float lap = abs(dl + dr + du + dd - 4.0 * d) / max(d, 0.001);
	float edge_d = smoothstep(0.08, 0.2, lap);
	vec3 n = nrm(SCREEN_UV);
	float nd = 0.0;
	nd = max(nd, 1.0 - dot(n, nrm(SCREEN_UV + vec2(px.x, 0.0))));
	nd = max(nd, 1.0 - dot(n, nrm(SCREEN_UV + vec2(0.0, px.y))));
	float edge_n = smoothstep(0.35, 0.6, nd);
	float fade = 1.0 - smoothstep(180.0, 520.0, d);
	float e = max(edge_d, edge_n) * fade;
	if (d > 2000.0 || ps1_sil > 0.5) {
		e = 0.0;
	}
	ALBEDO = ink;
	ALPHA = e;
}
