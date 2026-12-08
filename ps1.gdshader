shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

global uniform float ps1_on;
global uniform vec2 ps1_res;
global uniform float ps1_sil;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform bool use_tex = true;
uniform float tile = 4.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float glow = 0.0;
instance uniform float flash = 0.0;
instance uniform float hero = 0.0;
instance uniform vec2 uv_scale = vec2(0.0);

varying vec2 uv_p;
varying vec3 uv_a;

void vertex() {
	vec2 uv;
	if (uv_scale.x > 0.0) {
		uv = UV * uv_scale;
	} else {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 wn = abs(normalize(mat3(MODEL_MATRIX) * NORMAL));
		if (wn.y >= wn.x && wn.y >= wn.z) {
			uv = wp.xz;
		} else if (wn.x >= wn.z) {
			uv = wp.zy;
		} else {
			uv = wp.xy;
		}
		uv /= tile;
	}
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (ps1_on > 0.5 && POSITION.w > 0.5) {
		vec2 g = ps1_res;
		POSITION.xy = round(POSITION.xy / POSITION.w * g) / g * POSITION.w;
	}
	uv_p = uv;
	uv_a = vec3(uv * POSITION.w, POSITION.w);
}

void fragment() {
	float far = smoothstep(25.0, 70.0, length(VERTEX));
	vec2 uv = mix(uv_p, uv_a.xy / uv_a.z, ps1_on * 0.3 * far);
	vec3 c = tint.rgb * COLOR.rgb;
	if (use_tex) {
		c *= texture(tex, uv).rgb;
	}
	ALBEDO = mix(c, vec3(1.0), flash);
	EMISSION = c * glow + vec3(flash * 0.8);
	ROUGHNESS = 1.0;
	if (ps1_sil > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(hero);
	}
}
