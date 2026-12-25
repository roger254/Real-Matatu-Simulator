shader_type spatial;
// Cloth for seats and dashboards. The pattern follows the shape itself, so nothing needs its own picture.

uniform int pattern = 0;       // 0 plain, 1 leopard, 2 tartan, 3 beads, 4 quilted, 5 long fur, 6 wood, 7 circles in circles
uniform vec3 one : source_color = vec3(0.2);
uniform vec3 two : source_color = vec3(0.6);
uniform vec3 three : source_color = vec3(0.9);
uniform float rough = 0.9;
varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = abs(NORMAL);
}

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float edge(float x) {
	return clamp(x / max(fwidth(x), 0.0001) + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 p = way.y > way.x && way.y > way.z ? at.xz : way.x > way.z ? at.zy : at.xy;
	vec3 c = one;
	float shade = 1.0;
	if (pattern == 1) {
		vec2 g = p * 17.0;
		float near = 9.0;
		float who = 0.0;
		for (int i = -1; i < 2; i++) {
			for (int j = -1; j < 2; j++) {
				vec2 cell = floor(g) + vec2(float(i), float(j));
				float d = length(g - cell - 0.2 - 0.6 * vec2(rnd(cell), rnd(cell + 7.0)));
				if (d < near) {
					near = d;
					who = rnd(cell + 3.0);
				}
			}
		}
		near += 0.1 * sin(g.x * 5.0 + who * 20.0) * sin(g.y * 4.0);
		c = mix(one, two, edge(0.40 - near));
		c = mix(c, three, edge(0.21 - near));
	} else if (pattern == 2) {
		vec2 g = fract(p * 7.0);
		float a = step(g.x, 0.42) * 0.5 + step(g.y, 0.42) * 0.5;
		c = mix(one, two, a);
		c = mix(c, three, max(edge(0.03 - abs(g.x - 0.7)), edge(0.03 - abs(g.y - 0.7))) * 0.8);
	} else if (pattern == 3) {
		vec2 g = p * 34.0;
		vec2 f = fract(g) - 0.5;
		vec2 d = abs(fract(floor(g) / 8.0) - 0.5) * 8.0;
		float w = d.x + d.y;
		c = w < 2.5 ? three : w < 4.5 ? two : one;
		shade = 1.1 - 2.2 * dot(f, f);
	} else if (pattern == 4) {
		vec2 g = vec2(p.x + p.y, p.x - p.y) * 9.0;
		vec2 f = abs(fract(g) - 0.5);
		float seam = max(f.x, f.y);
		shade = 1.0 - 0.45 * smoothstep(0.38, 0.5, seam);
		c = mix(one, two, edge(seam - 0.47));
	} else if (pattern == 5) {
		float h = rnd(floor(p * vec2(420.0, 60.0))) * 0.5 + rnd(floor(p * vec2(170.0, 24.0))) * 0.5;
		shade = 0.65 + 0.6 * h;
	} else if (pattern == 6) {
		float g = p.y * 40.0 + 2.5 * sin(p.x * 7.0) + 1.2 * sin(p.x * 19.0 + p.y * 30.0);
		c = mix(one, two, 0.5 + 0.5 * sin(g));
		shade = 0.92 + 0.08 * rnd(floor(p * vec2(60.0, 700.0)));
	}
	else if (pattern == 7) {
		vec2 g = p * 6.0;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		float r = length(fract(g) - 0.5);
		c = mix(one, two, edge(0.46 - r));
		c = mix(c, one, edge(0.36 - r));
		c = mix(c, three, edge(0.26 - r));
		c = mix(c, two, edge(0.10 - r));
	}
	ALBEDO = c * shade;
	ROUGHNESS = rough;
}
