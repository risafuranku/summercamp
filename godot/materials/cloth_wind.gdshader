shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_opaque;

// Washing on a line (scripts/town/town_dressing.gd): the quad's lower edge flaps in the
// wind, the top stays pegged. In steps like the rest of the Build world (12 a second).

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.18;
// Use the very same 12 Hz poses as the field outside the village.
global uniform float wind_strength;
// wind_clock.gd: seconds and wind travel, continuous (xy) and stepped (zw).
global uniform vec4 wind_phase;

void vertex() {
	float w = clamp(wind_strength / 1.6, 0.0, 1.0);
	float free = UV.y * UV.y;
	float angle = dot(wind_phase.zw, vec2(1.3, 2.4));
	float wave = sin(angle + UV.x * 7.0 + VERTEX.x * 1.3) * 0.6 + sin(2.0 * angle + UV.x * 13.0) * 0.4;
	float amp = strength * (0.3 * smoothstep(0.0, 0.1, w) + 1.7 * w);
	VERTEX.z += wave * amp * free;
	VERTEX.y += abs(wave) * amp * 0.25 * free;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV) * tint;
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
}
