shader_type spatial;
render_mode shadows_disabled, cull_disabled;
// Standing water: muddy, smooth, and ringed by falling drops. COLOR.a is how deep it is.
uniform float clock = 0.0;

vec2 ring(vec2 p, float seed) {
	vec2 cell = floor(p);
	float beat = clock * 1.7 + fract(sin(dot(cell, vec2(12.9, 78.2)) + seed) * 437.5);
	vec2 at = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3))) + floor(beat)) * 437.5) * 0.5 + 0.25;
	vec2 to = fract(p) - at;
	float r = length(to);
	float age = fract(beat);
	return to / (r + 0.01) * sin((r - age * 0.5) * 60.0) * smoothstep(0.1, 0.0, abs(r - age * 0.45)) * (1.0 - age);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float edge = length(q) + 0.10 * sin(atan(q.y, q.x) * 3.0 + COLOR.r * 40.0) + 0.05 * sin(atan(q.y, q.x) * 7.0 + COLOR.g * 40.0);
	vec2 wave = ring(UV2 * 2.4, 0.0) + ring(UV2 * 3.1 + 7.3, 2.0);
	ALBEDO = mix(vec3(0.075, 0.07, 0.065), vec3(0.11, 0.085, 0.06), COLOR.a);
	ROUGHNESS = 0.06;
	SPECULAR = 0.65;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(wave.x, 0.0, wave.y, 0.0)).xyz * 0.16);
	ALPHA = (1.0 - smoothstep(0.78, 0.92, edge)) * mix(0.72, 0.9, COLOR.a);
}
