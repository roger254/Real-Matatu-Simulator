shader_type spatial;
render_mode unshaded, shadows_disabled;
// Running lights: colours chase each other along the strip.

uniform float speed = 0.45;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float h = fract((at.z + at.y * 0.6) * 0.22 - TIME * speed);
	vec3 c = clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	float dots = 0.55 + 0.45 * step(0.3, fract(at.z * 9.0 + at.y * 9.0));
	ALBEDO = mix(vec3(1.0), c, 0.85) * dots * 1.5;
}
