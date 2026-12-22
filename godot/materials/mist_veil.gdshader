shader_type canvas_item;

// Standing in a bank of fog (scripts/ambient/fog_walk.gd): mist across the whole view in the
// game's own pixels (it is drawn in the world's small view), thin overhead and thick at your
// feet, two layers sliding past each other as you turn and walk. A few flat steps, as
// everything see-through in the game. It was the bank's little picture stretched over two
// screens: blocks as big as a head, and its edge a straight line down the view.

uniform sampler2D cover : hint_default_black, filter_linear, repeat_enable;
uniform vec4 tint : source_color = vec4(0.7, 0.72, 0.75, 1.0);
// How deep in the bank (0..1).
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// The view's turn and the mist's own drift, in heights of the screen.
uniform float slide = 0.0;
uniform float drift = 0.0;

const float STEPS = 7.0;

void fragment() {
	vec2 at = FRAGCOORD.xy * SCREEN_PIXEL_SIZE.y;
	// Long and low, as mist lies.
	float near = texture(cover, vec2((at.x + slide) * 0.20 + drift, at.y * 0.55)).r;
	float far = texture(cover, vec2((at.x + slide * 0.6) * 0.34 - drift * 0.6, at.y * 0.9 + 0.37)).r;
	float body = near * 0.6 + far * 0.4;
	float low = smoothstep(0.05, 0.95, at.y);
	float a = amount * clamp(0.20 + (body - 0.35) * 1.1 + low * 0.35, 0.0, 0.85);
	a = floor(a * STEPS + 0.5) / STEPS;
	COLOR = vec4(tint.rgb, a);
}
