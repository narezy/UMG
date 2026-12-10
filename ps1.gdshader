shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

global uniform float ps1_on;
global uniform float ps1_vr;
global uniform vec2 ps1_res;
global uniform float ps1_sil;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform bool use_tex = true;
uniform float tile = 4.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float flash = 0.0;
uniform float hero = 0.0;
uniform float lowpoly = 0.0;
uniform vec2 uv_scale = vec2(0.0);

varying vec2 uv_p;
varying vec3 uv_a;

float bayer4(vec2 fc) {
	vec2 p = mod(floor(fc * 0.5), 4.0);
	vec2 b0 = mod(p, 2.0);
	vec2 b1 = floor(p * 0.5);
	float d0 = abs(b0.x - b0.y) + b0.y * 2.0;
	float d1 = abs(b1.x - b1.y) + b1.y * 2.0;
	return (d0 * 4.0 + d1) / 16.0 - 0.5;
}

void vertex() {
	if (ps1_on > 0.5 && ps1_vr < 0.5 && lowpoly > 0.0) {
		VERTEX = round(VERTEX / lowpoly) * lowpoly;
	}
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv;
	if (uv_scale.x > 0.0) {
		uv = UV * uv_scale;
	} else {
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
	if (ps1_vr > 0.5 && ps1_on > 0.5) {
		float cam_d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		float w = smoothstep(1.6, 5.5, cam_d) * 0.6;
		float step_sz = mix(0.05, 0.14, smoothstep(4.0, 55.0, cam_d));
		vec3 snap_wp = round(wp / step_sz) * step_sz;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(mix(wp, snap_wp, w), 1.0);
		if (POSITION.w > 0.5) {
			vec2 g = ps1_res;
			vec2 sxy = round(POSITION.xy / POSITION.w * g) / g * POSITION.w;
			POSITION.xy = mix(POSITION.xy, sxy, 0.25 * w);
		}
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		if (ps1_on > 0.5 && POSITION.w > 0.5) {
			vec2 g = ps1_res;
			POSITION.xy = round(POSITION.xy / POSITION.w * g) / g * POSITION.w;
		}
	}
	uv_p = uv;
	uv_a = vec3(uv * POSITION.w, POSITION.w);
}

void fragment() {
	float far = smoothstep(25.0, 70.0, length(VERTEX));
	float aff = ps1_vr > 0.5 ? (ps1_on * 0.14) : (ps1_on * 0.3);
	vec2 uv = mix(uv_p, uv_a.xy / uv_a.z, aff * far);
	if (ps1_vr > 0.5 && ps1_on > 0.5 && use_tex) {
		uv = floor(uv * 32.0) / 32.0;
	}
	vec3 c = tint.rgb * COLOR.rgb;
	if (use_tex) {
		c *= texture(tex, uv).rgb;
	}
	if (ps1_vr > 0.5 && ps1_on > 0.5) {
		float b = bayer4(FRAGCOORD.xy);
		c = clamp(floor(c * 24.0 + b + 0.5) / 24.0, 0.0, 1.0);
	}
	if (ps1_on > 0.5 && ps1_vr < 0.5) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	ALBEDO = mix(c, vec3(1.0), flash);
	EMISSION = c * glow + vec3(flash * 0.8);
	ROUGHNESS = 1.0;
	if (ps1_sil > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(hero);
	}
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	if (ps1_vr > 0.5 && ps1_on > 0.5) {
		float b = bayer4(FRAGCOORD.xy);
		ndl = clamp(floor(ndl * 10.0 + b + 0.5) / 10.0, 0.0, 1.0);
	}
	if (ps1_vr < 0.5) {
		float l = ndl * ATTENUATION;
		ndl = l > 0.5 ? 1.0 : (l > 0.12 ? 0.6 : 0.3);
		DIFFUSE_LIGHT += ndl * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI;
	}
}
