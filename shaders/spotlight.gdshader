shader_type canvas_item;
// Darkens the screen, except for one clear spot. Lengths are in the units of the screen, see coach.gd.
uniform vec2 area = vec2(1280.0, 720.0);
uniform vec4 hole = vec4(0.0);
uniform float corner = 14.0;
uniform float dark = 0.6;

void fragment() {
	float a = dark;
	if (hole.z > 0.0) {
		vec2 half_size = hole.zw * 0.5;
		vec2 q = abs(UV * area - hole.xy - half_size) - half_size + corner;
		float away = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
		a *= smoothstep(-1.0, 3.0, away);
	}
	COLOR = vec4(0.02, 0.03, 0.05, a);
}
