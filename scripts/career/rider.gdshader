shader_type spatial;
// Seated passengers. Two people who share a model get differently coloured clothes; skin is left alone.
uniform sampler2D people : source_color, filter_linear_mipmap, repeat_enable;
uniform float shift = 0.0;
uniform vec3 pale : source_color = vec3(1.0);

#include "res://shaders/people_moves.gdshaderinc"

vec3 to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-5)), d / (q.x + 1e-5), q.x);
}

vec3 to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec3 c = texture(people, UV).rgb;
	if (shift > 0.0) {
		vec3 h = to_hsv(c);
		float skin = step(0.015, h.x) * step(h.x, 0.115) * step(0.25, h.y);
		vec3 other = h.y < 0.2 && h.z > 0.3 ? c * pale : to_rgb(vec3(fract(h.x + shift), h.y, h.z));
		c = mix(other, c, skin);
	}
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
