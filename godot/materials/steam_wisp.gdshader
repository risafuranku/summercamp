shader_type spatial;
// Steam off hot water (scripts/business/station_steam.gd: the corn stand's pot...): one
// upright picture over the pot, turned to the camera round its upright, the wisps in it
// torn off a noise that climbs. In the room's own pixels (`cells` across and up, 91 to the
// metre) and twelve steps a second, see-through in two of Build's levels, so it is part of
// the picture (puffs of one small sprite read as grey balls floating off the pot). Lit by
// the place it is in: white by day, dark at night but for the lamp over it.
// `amount` 0 none, 1 a rolling boil, more for a moment as something goes in.
render_mode blend_mix, cull_disabled, shadows_disabled, specular_disabled, depth_draw_never, diffuse_lambert_wrap;

uniform float amount = 1.0;
uniform vec2 cells = vec2(34.0, 56.0);
uniform vec4 color : source_color = vec4(0.93, 0.95, 0.94, 1.0);
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float t = floor(TIME * 12.0) / 12.0 + seed * 7.3;
	vec2 cell = floor(UV * cells) + 0.5;
	vec2 uv = cell / cells;
	float up = 1.0 - uv.y;
	// It sways more the higher it is, and spreads.
	float sway = (noise(vec2(up * 2.0 - t * 0.55, seed)) - 0.5) * 0.55 * up;
	float x = (uv.x - 0.5 - sway) / (0.55 + up * 0.6);
	float body = smoothstep(0.5, 0.05, abs(x));
	vec2 p = vec2(x * 5.0 + noise(vec2(up * 3.0 - t * 0.9, 3.3 + seed)) * 1.2, up * 2.6 - t * 0.95);
	float n = noise(p) * 0.65 + noise(vec2(p.x * 2.1 + 9.1, p.y * 2.1 - t * 0.4)) * 0.35;
	// Strands: the ridges of the noise. Whole over the water, in rags at the top.
	float strand = smoothstep(0.55, 0.98, 1.0 - abs(2.0 * n - 1.0));
	float thin = smoothstep(0.0, 0.1, up) * (1.0 - smoothstep(0.3, 1.0, up));
	float d = body * (0.25 + 0.75 * thin) * pow(thin, 0.3) * clamp(amount, 0.0, 2.0) * strand;
	float level = d > 0.5 ? 0.36 : (d > 0.2 ? 0.17 : 0.0);
	if (level <= 0.0) {
		discard;
	}
	ALBEDO = color.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = level;
}
