shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Small rings where drops hit the road around the car.
uniform vec3 middle;                 // a point on the road
uniform vec3 rise;                   // height gained per metre in x and z
uniform float amount = 1.0;
uniform float clock = 0.0;
varying float age;

void vertex() {
	float beat = clock * 2.6 + NORMAL.y * 7.0;
	age = fract(beat);
	vec2 jump = fract(vec2(NORMAL.x + floor(beat) * 0.618, NORMAL.z + floor(beat) * 0.414));
	vec3 p = vec3(0.0);
	p.xz = middle.xz + (jump - 0.5) * 24.0 + VERTEX.xz * (0.03 + 0.11 * age);
	p.y = middle.y + dot(p.xz - middle.xz, rise.xz) + 0.03;
	age = fract(NORMAL.y * 91.0) < amount ? age : 1.0;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.8, 0.84, 0.88);
	ALPHA = smoothstep(0.55, 0.8, r) * (1.0 - smoothstep(0.85, 1.0, r)) * (1.0 - age) * 0.5;
}
