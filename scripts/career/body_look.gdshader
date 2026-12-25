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
