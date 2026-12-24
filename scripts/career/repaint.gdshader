shader_type spatial;
// Swaps the red body colour of the matatu livery for another one and leaves the stripes, letters and windows alone.

uniform sampler2D livery : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 body : source_color = vec3(0.1, 0.2, 0.5);
const vec3 RED = vec3(0.296, 0.0033, 0.0044);

void fragment() {
	vec3 c = texture(livery, UV).rgb;
	float k = max(c.r - max(c.g, c.b), 0.0) / 0.292;
	k *= 1.0 - smoothstep(0.08, 0.16, (c.g - c.b) / max(c.r, 0.001));
	k = min(k, 1.1);
	ALBEDO = max(c + k * (body - RED), vec3(0.0)) * vec3(0.64, 0.6, 0.57);
	METALLIC = 0.12;
	ROUGHNESS = 0.3;
	CLEARCOAT = 0.7;
	CLEARCOAT_ROUGHNESS = 0.08;
}
