shader_type spatial;
// Paint for the player's own cars: any colour and finish, and designs laid over the body by where each point is,
// so one shader fits every model.

uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_bumps = false;
uniform int art = 0;                 // the factory picture: 0 takes a tint, 1 has a red body to swap, 2 is left as it is
uniform bool blank = false;          // the picture has artwork of its own that a new design must cover
uniform bool matatu = false;         // the picture also holds the back window and the number plate
uniform bool repaint = false;
uniform vec3 main_c : source_color = vec3(1.0);
uniform vec3 accent : source_color = vec3(1.0, 0.7, 0.0);
uniform vec3 third : source_color = vec3(1.0);
uniform int design = 0;              // 0 factory, 1 plain, then as in CarLook.DESIGNS
uniform vec3 low;                    // the corner and size of the body
uniform vec3 span = vec3(1.0);
uniform float gain = 0.78;
uniform float rough = 0.3;
uniform float metal = 0.12;
uniform float coat = 0.7;
uniform float flake = 0.0;
uniform float pearl = 0.0;
const vec3 RED = vec3(0.296, 0.0033, 0.0044);

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX - low;
	way = NORMAL;
}

float edge(float x) {
	return clamp(x / max(fwidth(x), 0.0001) + 0.5, 0.0, 1.0);
}

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rnd(i), rnd(i + vec2(1.0, 0.0)), f.x), mix(rnd(i + vec2(0.0, 1.0)), rnd(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How much of the second and third colour lies here.
vec2 laid(vec3 p, vec3 n) {
	float z = p.z / span.z;            // 0 at the nose, 1 at the tail
	float y = p.y / span.y;
	float x = abs(p.x / span.x - 0.5) * 2.0;
	float beside = smoothstep(0.55, 0.75, abs(n.x));
	if (design == 2) {
		float on = 1.0 - beside;
		return vec2(edge(0.10 - abs(x - 0.24)) * on, edge(0.012 - abs(x - 0.38)) * on);
	}
	if (design == 3) {
		return vec2(edge(0.055 - abs(y - 0.44)), edge(0.010 - abs(abs(y - 0.44) - 0.075)));
	}
	if (design == 4) {
		float c = 0.16 + 0.52 * smoothstep(0.1, 1.0, z);
		return vec2(edge(c - y), edge(0.016 - abs(y - c - 0.05)));
	}
	if (design == 5) {
		return vec2(edge(0.42 - y), edge(0.012 - abs(y - 0.435)));
	}
	if (design == 6) {
		float row = y * 7.0 + 0.35 * sin(p.z * 2.6);
		float reach = (0.2 + 0.42 * rnd(vec2(floor(row), 3.0))) * (1.0 - pow(abs(fract(row) * 2.0 - 1.0), 1.6) * 0.85);
		return vec2(edge(reach - z), edge(reach * 0.62 - z));
	}
	if (design == 7) {
		float v = sin(p.z * 9.0 + 2.6 * sin(p.y * 2.3 + p.x * 1.5) + 1.8 * cloud(p.zy * 1.7));
		return vec2(edge(v * 0.2 - 0.02), 0.0);
	}
	if (design == 8) {
		vec2 g = vec2(p.z, p.y) * 3.4;
		float d = abs(fract(g.x) - 0.5) + abs(fract(g.y) - 0.5);
		float in_row = edge(0.16 - abs(y - 0.40)) * beside;
		return vec2(edge(0.44 - d), edge(0.20 - d) + edge(0.03 - abs(d - 0.33))) * in_row;
	}
	if (design == 9) {
		vec2 g = floor(vec2(p.z, p.y) / 0.13);
		float many = smoothstep(0.25, 1.0, z);
		return vec2(step(rnd(g), many * 0.75), step(rnd(g + 9.0), many * 0.25)) * smoothstep(0.2, 0.4, max(beside, n.y));
	}
	if (design == 10) {
		float zig = abs(fract(z * 3.0) - 0.5) * 2.0;
		float c = 0.5 - 0.16 * z + 0.11 * (zig - 0.5);
		float w = 0.045 * (1.0 - 0.7 * abs(z * 2.0 - 1.0));
		return vec2(edge(w + 0.018 - abs(y - c)), edge(w - 0.012 - abs(y - c))) * beside;
	}
	if (design == 11) {
		float v = cloud(p.zy * 2.2 + p.x) * 0.6 + cloud(p.zy * 6.0) * 0.4 + 0.45 * (z + y) - 0.85;
		float w = cloud(p.zy * 2.6 + 20.0 + p.x) * 0.6 + cloud(p.zy * 7.0 + 9.0) * 0.4 + 0.4 * (z + y) - 0.95;
		return vec2(edge(v), edge(w));
	}
	if (design == 12) {
		// Towers against a round sun, low along the side.
		float col = floor(p.z / 0.17);
		float tall = 0.16 + 0.20 * rnd(vec2(col, 1.0)) + 0.08 * step(0.8, rnd(vec2(col, 4.0)));
		float town = edge(tall - y) * beside;
		vec2 w = fract(vec2(p.z / 0.17, p.y / 0.075) * vec2(3.0, 1.0));
		float lit = step(0.35, w.x) * step(0.45, w.y) * step(0.55, rnd(floor(vec2(p.z / 0.17 * 3.0, p.y / 0.075)))) * step(y, tall - 0.02);
		vec2 c = vec2(p.z - span.z * 0.66, p.y - span.y * 0.36);
		float r = length(c);
		float sun = edge(0.42 - r) * step(0.35, fract(p.y * 13.0) + smoothstep(0.0, 0.4, c.y)) * beside * (1.0 - town);
		return vec2(sun, town * (1.0 - lit * 0.9));
	}
	if (design == 13) {
		vec2 c = vec2(p.z - span.z * 0.5, p.y - span.y * 0.12);
		float ray = abs(fract(atan(c.y, c.x) * 4.7746) - 0.5) * 2.0;
		return vec2(edge(ray - 0.5) * step(0.5, length(c)), edge(0.44 - length(c)) + edge(0.03 - abs(length(c) - 0.52))) * mix(0.0, 1.0, beside);
	}
	if (design == 14) {
		vec2 g = p.zy * 4.2 + vec2(0.0, p.x * 2.0);
		float near = 9.0;
		float who = 0.0;
		for (int i = -1; i < 2; i++) {
			for (int j = -1; j < 2; j++) {
				vec2 cell = floor(g) + vec2(float(i), float(j));
				float d = length((g - cell - 0.2 - 0.6 * vec2(rnd(cell), rnd(cell + 7.0))) * vec2(0.8, 1.0));
				if (d < near) {
					near = d;
					who = rnd(cell + 3.0);
				}
			}
		}
		float fade = smoothstep(0.02, 0.45, z);
		near += 0.07 * sin(g.x * 6.0 + who * 20.0) * sin(g.y * 5.0);
		return vec2(edge(0.24 * fade - near), edge(0.40 * fade - near) * (1.0 - edge(0.26 * fade - near)) * step(0.25, fract(atan(g.y - floor(g.y) - 0.5, g.x - floor(g.x) - 0.5) * 0.48 + who)));
	}
	if (design == 15) {
		// A cloth border: two lines, big rounds between them and small dots outside.
		float b = y - 0.40;
		vec2 g = vec2(fract(p.z / 0.52) - 0.5, b * span.y / 0.52);
		float r = length(g);
		float lines = edge(0.010 - abs(abs(b) - 0.135)) + edge(0.005 - abs(abs(b) - 0.165));
		vec2 s = vec2(fract(p.z / 0.13) - 0.5, (abs(b) - 0.205) * span.y / 0.13);
		vec2 q = vec2(fract(p.z / 0.52 + 0.5) - 0.5, g.y);
		float leaf = edge(0.16 - abs(q.x) * 1.9 - abs(q.y) * 0.62) * edge(0.135 - abs(b));
		return vec2(edge(0.34 - r) - edge(0.25 - r) + edge(0.17 - r) + leaf + lines, edge(0.25 - r) - edge(0.17 - r) + edge(0.24 - length(s)) + edge(0.05 - r) * 2.0) * beside;
	}
	if (design == 16) {
		vec2 g = p.zy / 0.44;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		float who = rnd(floor(g));
		float r = length(fract(g) - 0.5);
		float ray = step(0.0, sin(atan(fract(g.y) - 0.5, fract(g.x) - 0.5) * 14.0));
		float ring = edge(0.46 - r) - edge(0.38 - r) + (edge(0.33 - r) - edge(0.2 - r)) * ray + edge(0.07 - r);
		return vec2(ring, edge(0.18 - r) - edge(0.07 - r) + (edge(0.38 - r) - edge(0.35 - r)) * step(0.5, who)) * mix(0.0, 1.0, max(beside, smoothstep(0.7, 0.9, n.y)));
	}
	if (design == 17) {
		// The bars of a music player, standing on the sill.
		float col = floor(p.z / 0.115);
		float tall = 0.20 + 0.17 * sin(col * 0.55) * sin(col * 0.21 + 1.0) + 0.16 * rnd(vec2(col, 2.0));
		vec2 f = vec2(fract(p.z / 0.115), fract(y / 0.038));
		float block = step(0.16, f.x) * step(0.22, f.y) * step(0.07, y) * beside;
		float up = floor(y / 0.038) * 0.038;
		return vec2(step(up, tall - 0.05), step(tall - 0.05, up) * step(up, tall)) * block;
	}
	if (design == 18) {
		// Fine lines that part round a crown.
		vec2 c = vec2(p.z - span.z * 0.46, (y - 0.325) * span.y) / 1.15;
		float part = 0.21 * exp(-c.x * c.x * 5.0);
		float line = edge(0.011 - abs(abs(c.y) - 0.075 - part)) + edge(0.005 - abs(abs(c.y) - 0.115 - part));
		float peak = 0.03 + 0.12 * abs(fract(c.x / 0.18 + 0.5) - 0.5) * 2.0 * (1.0 - 0.5 * abs(c.x) / 0.27);
		peak = 0.17 - peak;
		float crown = edge(0.27 - abs(c.x)) * edge(c.y + 0.12) * edge(peak - 0.02 - c.y + 0.02);
		float gems = edge(0.02 - length(vec2(mod(c.x + 0.09, 0.18) - 0.09, c.y + 0.075))) * edge(0.25 - abs(c.x));
		float balls = edge(0.024 - length(vec2(mod(c.x + 0.09, 0.18) - 0.09, c.y - 0.155))) * edge(0.24 - abs(c.x));
		return vec2(line + crown + balls, gems) * beside;
	}
	if (design == 19) {
		// Three stripes that run low, then climb behind the back wheel.
		float c = 0.20 + 0.52 * smoothstep(0.52, 0.93, z);
		float d = y - c;
		return vec2(edge(0.024 - abs(d)) + edge(0.024 - abs(d - 0.13)), edge(0.024 - abs(d - 0.065))) * beside;
	}
	return vec2(0.0);
}

void fragment() {
	vec3 t = texture(pic, UV).rgb;
	bool fixed_part = matatu && UV.x > 0.748 && UV.y > 0.585;
	vec3 c = t;
	if (!fixed_part) {
		if (design > 0) {
			float shade = blank ? 1.0 : clamp(dot(t, vec3(0.3, 0.5, 0.2)) * 1.15, 0.25, 1.0);
			vec2 lay = laid(at, normalize(way));
			c = main_c;
			c = mix(c, accent, clamp(lay.x, 0.0, 1.0));
			c = mix(c, third, clamp(lay.y, 0.0, 1.0));
			if (matatu) {
				// The door gaps are only in the picture, so they are drawn again here.
				float u = UV.x < 0.5 ? UV.x : 1.0 - UV.x;
				float gap = min(min(abs(u - 0.1685), abs(u - 0.2735)), abs(u - 0.4703));
				shade *= UV.y < 0.42 && UV.y > 0.11 ? 1.0 - 0.75 * edge(0.0009 - gap) : 1.0;
			}
			c *= shade;
			// Road dust along the sills.
			c = mix(c, vec3(0.16, 0.10, 0.065), smoothstep(0.16, 0.0, at.y / span.y) * 0.55);
		} else if (repaint && art == 1) {
			float k = max(t.r - max(t.g, t.b), 0.0) / 0.292;
			k *= 1.0 - smoothstep(0.08, 0.16, (t.g - t.b) / max(t.r, 0.001));
			c = max(t + min(k, 1.1) * (main_c - RED), vec3(0.0));
		} else if (art != 2) {
			c = t * main_c;
		}
		float slant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
		c = mix(c, accent, pearl * slant);
		c *= 1.0 + flake * (rnd(floor(at.zy * 260.0) + floor(at.x * 260.0)) - 0.4);
	}
	ALBEDO = c * gain * (matatu ? vec3(1.0) : COLOR.rgb);
	METALLIC = fixed_part ? 0.12 : metal;
	ROUGHNESS = fixed_part ? 0.3 : rough;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.08;
	if (has_bumps) {
		NORMAL_MAP = texture(bumps, UV).rgb;
	}
}
