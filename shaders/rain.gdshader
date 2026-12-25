shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// All the falling rain in one draw. Each streak wraps round a box that travels with the camera, so nothing is simulated.
uniform vec3 box = vec3(26.0, 13.0, 26.0);
uniform vec3 fall = vec3(1.2, -15.0, 0.5);
uniform vec3 drive = vec3(0.0);      // how fast the camera moves, which makes the streaks lean
uniform float clear = 1.2;           // no streaks nearer than this
uniform float amount = 1.0;
uniform float clock = 0.0;
varying float fade;

void vertex() {
	// NORMAL holds where the streak starts in the box, VERTEX.x the side and VERTEX.y the end.
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 at = mod(NORMAL * box + fall * clock * (0.85 + 0.3 * fract(NORMAL.x * 37.0)) - eye, box) - box * 0.5;
	vec3 along = normalize(fall - drive);
	vec3 side = normalize(cross(along, at + vec3(0.001)));
	float away = length(at);
	vec3 p = eye + at + along * VERTEX.y * 0.55 + side * VERTEX.x * (0.004 + away * 0.0007);
	fade = smoothstep(clear, clear + 1.5, away) * (1.0 - smoothstep(9.0, 13.0, length(at.xz))) * step(fract(NORMAL.y * 91.0), amount);
	VERTEX = fade > 0.0 ? (VIEW_MATRIX * vec4(p, 1.0)).xyz : vec3(0.0, 0.0, 10.0);
}

void fragment() {
	ALBEDO = vec3(0.78, 0.82, 0.86);
	ALPHA = fade * 0.3 * UV.y;
}
