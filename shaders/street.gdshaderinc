// Street surfaces: photographed texture, painted wear, and light baked in Blender for everything except direct sun.
// With PLAIN defined it is the simple version for weak phones: three pictures for each dot instead of seven.
#include "bend.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform sampler2D grunge_tex : filter_linear_mipmap, repeat_enable;
uniform float normal_depth = 1.0;
uniform float grime = 0.5;
uniform float rough = 0.0;      // 0 = from the texture
uniform float metal = 0.0;
uniform float glass = 0.0;      // tilts each pane a little so reflections break up
uniform float glow = 0.0;
uniform float gain = 1.0;
uniform vec3 light_gain = vec3(1.75);
global uniform float wet;
global uniform float night;
uniform float lamps = 1.0;  // 1 where street lamps stand along the middle of the road
uniform float soak = 1.0; // grass drinks the rain instead of shining
varying vec3 wpos;
varying float level;
varying vec3 pane;
varying vec3 up;

void vertex() {
	wpos = VERTEX;
	up = NORMAL;
#ifndef PLAIN
	vec3 unused = VERTEX;
	bend(unused, TANGENT);
#endif
	bend(VERTEX, NORMAL);
#ifndef PLAIN
	BINORMAL = cross(NORMAL, TANGENT);
#endif
	level = smoothstep(0.8, 0.95, NORMAL.y);
	pane = fract(COLOR.rgb * vec3(911.0, 1733.0, 2711.0)) - 0.5;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * COLOR.rgb * gain;
	vec3 g = texture(grunge_tex, UV * 0.31).rgb;
#ifdef PLAIN
	float streak = 0.57;
#else
	float streak = texture(grunge_tex, vec2((wpos.x + wpos.z) * 0.11, wpos.y * 0.035)).g;
#endif
	a *= mix(1.0, mix(0.55, 1.18, g.r) * mix(0.62, 1.12, streak), grime);
	a = mix(a, a * vec3(1.0, 0.93, 0.84), grime * (1.0 - g.b));
	vec3 l = texture(light_tex, UV2).rgb;
	l = l * l * 2.0;
	// Lift the shade a little, as an eye or a camera would; the deepest corners stay dark.
	l = pow(l, vec3(0.78)) * light_gain;
	ALBEDO = a;
	EMISSION = a * glow;
#ifdef PLAIN
	ROUGHNESS = rough > 0.0 ? rough : 0.85;
#else
	ROUGHNESS = rough > 0.0 ? rough : clamp(texture(orm_tex, UV).g * mix(1.0, 0.8 + 0.4 * g.b, grime), 0.05, 1.0);
#endif
	METALLIC = metal;
	SPECULAR = 0.5 * clamp(dot(l, vec3(0.6, 1.2, 0.6)), 0.08, 1.0);
#ifndef PLAIN
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
#endif
	if (wet > 0.0) {
		float soaked = level * soak;
		// Rain darkens everything a little, and lies in the low parts of anything flat.
		float film = wet * soaked * smoothstep(0.75, 0.3, g.r);
		ALBEDO *= mix(1.0, 0.62, wet * (0.4 + 0.6 * soaked));
		ROUGHNESS = mix(ROUGHNESS, mix(0.5, 0.2, film), wet * soaked);
		SPECULAR *= mix(1.0, mix(0.35, 0.6, film), wet * soaked);
#ifndef PLAIN
		NORMAL_MAP_DEPTH *= 1.0 - 0.8 * film;
#endif
		l *= mix(1.0, 0.8, wet);
	}
	if (glass > 0.0) {
		NORMAL = normalize(NORMAL + (pane + (g - 0.5) * 0.35) * glass);
		SPECULAR = 0.75;
	}
	if (night > 0.0) {
		// Moonlight, then the two lamps over this place: a pool on the ground and a fading wash up the walls.
		l *= mix(vec3(1.0), vec3(0.085, 0.11, 0.17), night);
		vec3 to = vec3(sign(wpos.x) * 2.6 - wpos.x, 9.2 - wpos.y, (round(wpos.z / 40.0) * 40.0) - wpos.z);
		float r = length(to);
		float hit = max(dot(normalize(up), to / r), 0.0) * smoothstep(-0.3, 1.0, to.y);
		l += vec3(1.0, 0.62, 0.3) * night * lamps * hit * 190.0 / (r * r + 60.0);
		EMISSION *= mix(1.0, 1.5, night);
		if (glass > 0.0) {
			// Somebody is still up behind one window in four.
			float home = fract((pane.x + pane.y + pane.z) * 7.31);
			EMISSION += night * step(0.75, home) * mix(vec3(0.42, 0.29, 0.13), vec3(0.28, 0.32, 0.34), step(0.92, home));
		}
	}
	IRRADIANCE = vec4(l, 1.0);
}
