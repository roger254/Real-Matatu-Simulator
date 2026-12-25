shader_type spatial;
// People who move without skeletons: a picture holds where each joint is at every moment of every clip.
// Made by art_source/moves.py. Each corner's colour says which two joints move it and the share of the first.

const float JOINTS = 20.0;
const float ROWS = 187.0; // for one person

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform highp sampler2D moves : filter_linear, repeat_disable;
// First row of the clip, its length in rows, times per second, and where in the clip to start (below zero: by place).
instance uniform vec4 act = vec4(0.0, 32.0, 0.12, -1.0);

void vertex() {
	vec2 cell = floor(UV * vec2(4.0, 3.0));
	float who = cell.y * 4.0 + cell.x;
	float start = act.w < 0.0 ? fract(dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.73))) : act.w;
	vec2 size = vec2(textureSize(moves, 0));
	float row = mod(who, 6.0) * ROWS + act.x + fract(TIME * act.z + start) * act.y + 0.5;
	float left = floor(who / 6.0) * JOINTS * 3.0 + 0.5;
	vec2 bone = floor(COLOR.rg * 255.0 / 8.0) * 3.0 + left;
	vec4 r[3];
	for (int i = 0; i < 3; i++) {
		r[i] = mix(textureLod(moves, vec2(bone.y + float(i), row) / size, 0.0), textureLod(moves, vec2(bone.x + float(i), row) / size, 0.0), COLOR.b);
	}
	vec4 p = vec4(VERTEX, 1.0);
	VERTEX = vec3(dot(r[0], p), dot(r[1], p), dot(r[2], p));
	NORMAL = normalize(vec3(dot(r[0].xyz, NORMAL), dot(r[1].xyz, NORMAL), dot(r[2].xyz, NORMAL)));
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
