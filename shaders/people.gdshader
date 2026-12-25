shader_type spatial;
// People who move without skeletons, see people_moves.gdshaderinc.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;

#include "people_moves.gdshaderinc"

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
