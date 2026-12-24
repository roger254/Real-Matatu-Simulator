shader_type spatial;
render_mode world_vertex_coords;
// Shop windows you can see through.
#include "bend.gdshaderinc"

void vertex() {
	bend(VERTEX, NORMAL);
}

void fragment() {
	ALBEDO = vec3(0.05, 0.06, 0.06);
	ALPHA = 0.28;
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
}
