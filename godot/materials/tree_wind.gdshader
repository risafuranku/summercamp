shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

// Trees in the wind. The whole tree leans with the wind, more the higher up (height²),
// breathing with slow gusts; crowns add a fast flutter. Strength and direction are
// global (weather_visuals.gd sets them): a still clear day barely moves, a storm bends
// the spruces and whips even the dead trunks. On the anomalous weather the wind stops.

// (Nearest, from a smaller picture far off where there is one: a spruce's boughs glittered
// at every step from a distance.)
uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float sway = 1.0;
uniform float flutter = 0.0;
uniform float height = 5.0;
// 1 on the crowns of the birches and the other leaf trees: they turn and fall.
uniform float seasonal = 0.0;
// Cards of leaves (a birch's crown): the picture's holes are holes.
uniform bool alpha_cut = false;
// A card lit by the normals it was made with, seen from either side (a spruce's boughs: the
// engine turns a back face's normal round, and half the boughs went black).
uniform bool own_normal = false;

global uniform float wind_strength;
// wind_clock.gd: seconds and wind travel, continuous (xy) and stepped (zw).
global uniform vec4 wind_phase;
global uniform vec2 wind_dir;
// The autumn (scripts/season_look.gd): the leaves' colour, how many are left (1 all,
// 0 bare), the snow lying on top of everything.
global uniform vec3 season_leaf_tint;
global uniform float season_leaves;
global uniform float season_snow;

const float BAYER[16] = { 0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34 };

varying vec3 v_wpos;
varying float v_up;
varying vec3 v_normal;

// The front travels over the land on the prevailing bearing. A gust can
// twist a branch, but must not spin the entire field around the camp.
float gust_front(vec2 p, vec2 clock) {
	float s = dot(p, vec2(0.94, 0.34)) * 0.16 - dot(clock, vec2(1.4, 1.6));
	s += sin(dot(p, vec2(-0.34, 0.94)) * 0.05) * 1.5;
	float band = 0.5 + 0.5 * sin(s);
	return band * band * band;
}

vec3 wind_offset(vec3 origin, vec3 wp, float y) {
	float h = clamp(y / height, 0.0, 1.6);
	float phase = origin.x * 0.37 + origin.z * 0.29;
	float gust = 0.55 + 0.45 * sin(wind_phase.x * 0.6 + phase * 0.5);
	// (Calmer from 21. 10.: the trees' play in the wind was too much; a little over half
	// the bend, slower to and fro, the crowns' flutter smaller.)
	float wave = sin(dot(wind_phase.xy, vec2(0.8, 0.5)) + phase);
	float lean = wind_strength * (0.55 + 0.45 * gust) * 0.28;
	float bend = (lean + wave * wind_strength * gust * 0.12) * h * h * sway;
	// A gust's front going through the wood: the trees it reaches bow further.
	bend += gust_front(origin.xz, wind_phase.xy) * wind_strength * 0.12 * h * h * sway;
	// Even a gale must stay inside the 2 m margin of the tree batch.
	bend = min(bend, 1.45);
	float f = flutter * wind_strength * sin(wind_phase.x * 6.0 + wp.x * 3.1 + wp.y * 2.3 + wp.z * 2.7) * 0.035 * h;
	return vec3(wind_dir.x * bend + f, -abs(bend) * 0.12, wind_dir.y * bend + f * 0.6);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wpos = wp;
	v_up = season_snow > 0.0 ? normalize(mat3(MODEL_MATRIX) * NORMAL).y : 0.0;
	v_normal = own_normal ? normalize(mat3(MODELVIEW_MATRIX) * NORMAL) : vec3(0.0);
	// No sway in the orthographic sun shadow pass (30. 10.: "the shadows must not wobble").
	if (PROJECTION_MATRIX[3][3] <= 0.5 && wind_strength != 0.0) {
		// Move this vertex's view-space translation. The engine then uses the bent
		// position for both projection and lighting, without inverting each tree's
		// basis. The autumn leaf pattern stays anchored to the unbent tree.
		vec3 off_world = wind_offset(MODEL_MATRIX[3].xyz, wp, VERTEX.y);
		MODELVIEW_MATRIX[3].xyz += mat3(VIEW_MATRIX) * off_world;
	}
}

void fragment() {
	// The lake's mirror (camp_lake.gd) looks from under the water: nothing below the water
	// is drawn for it (the ground's underside was a ceiling over everything it saw).
	if (CAMERA_POSITION_WORLD.y < -0.4 && (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y < 0.1) {
		discard;
	}
	vec4 t = texture(albedo_tex, UV * uv_scale);
	if (alpha_cut && t.a < 0.5) {
		discard;
	}
	// Right at your eye a card's picture is a wall of squares a hand wide: it comes apart in steps
	// there and you look through it, as you would hold a bough aside.
	if (alpha_cut) {
		float keep = (length(VERTEX) - 0.25) / 0.5;
		if (keep < BAYER[(int(FRAGCOORD.x) % 4) + (int(FRAGCOORD.y) % 4) * 4]) {
			discard;
		}
	}
	vec3 c = t.rgb * albedo_color.rgb;
	if (seasonal > 0.5) {
		c *= season_leaf_tint;
		// The crown thins in chunky clumps as the leaves come down.
		if (season_leaves < 1.0) {
			vec3 q = floor(v_wpos * 5.0);
			float n = fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
			if (n > season_leaves) {
				discard;
			}
		}
	}
	// Snow lies on whatever faces up.
	c = mix(c, vec3(0.88, 0.90, 0.95), clamp(season_snow * smoothstep(-0.05, 0.45, v_up) * 1.1, 0.0, 0.92));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	if (own_normal) {
		NORMAL = normalize(v_normal);
	}
}
