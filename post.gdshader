shader_type canvas_item;

uniform bool enabled = true;
uniform float levels = 22.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (enabled) {
		ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE)) % 4;
		float d = BAYER[p.y * 4 + p.x] / 16.0 - 0.5;
		c.rgb = floor(c.rgb * levels + d + 0.5) / levels;
	}
	COLOR = vec4(c.rgb, 1.0);
}
