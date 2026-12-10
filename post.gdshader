shader_type canvas_item;

uniform bool enabled = true;
uniform float levels = 32.0;
uniform float speed = 0.0;
uniform float aberr = 0.0;
uniform float impact = 0.0;
uniform vec4 flash = vec4(0.0);
uniform float desat = 0.0;
uniform float halftone = 1.0;
uniform float halftone_px = 7.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d);
	float ca = (aberr * 0.012 + speed * 0.006) * r;
	vec3 c = vec3(0.0);
	float blur = speed * 0.06 * smoothstep(0.15, 0.7, r);
	for (int i = 0; i < 5; i++) {
		float k = 1.0 - blur * float(i) / 4.0;
		vec2 uv = 0.5 + d * k;
		c.r += texture(TEXTURE, 0.5 + d * (k + ca)).r;
		c.g += texture(TEXTURE, uv).g;
		c.b += texture(TEXTURE, 0.5 + d * (k - ca)).b;
	}
	c /= 5.0;
	if (enabled) {
		ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE)) % 4;
		float b = BAYER[p.y * 4 + p.x] / 16.0 - 0.5;
		c = floor(c * levels + b + 0.5) / levels;
	}
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec2 cell = FRAGCOORD.xy / halftone_px;
	vec2 fc = fract(vec2(cell.x + floor(cell.y) * 0.5, cell.y)) - 0.5;
	float shade = 1.0 - smoothstep(0.18, 0.5, g);
	float dotm = 1.0 - smoothstep(shade * 0.48 - 0.06, shade * 0.48 + 0.06, length(fc));
	c = mix(c, c * 0.5 + vec3(0.09, 0.08, 0.13) * 0.25, dotm * halftone * shade);
	c = mix(c, vec3(g) * vec3(1.05, 0.85, 0.85), desat);
	c = mix(c, flash.rgb, flash.a);
	c *= 1.0 - smoothstep(0.45, 0.85, r) * 0.35;
	if (impact > 0.0) {
		float bw = step(0.42, g);
		c = mix(c, vec3(1.0 - bw), impact);
	}
	COLOR = vec4(c, 1.0);
}
