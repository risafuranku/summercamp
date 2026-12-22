shader_type canvas_item;
render_mode unshaded;

// The counter's top under the title's pages (scripts/ui/title/title_desk.gd): the wood and
// its blotter (assets/textury/title/counter.png) over the whole window whatever its shape,
// in the desk lamp's light. The lamp stands off to the upper left; its light falls away in
// a few steps with the game's ordered dither between them, in the picture's own pixels.
// `slide` moves the counter along sideways under the eye (screen pixels), the light stays.

uniform sampler2D wood : source_color, filter_nearest, repeat_enable;
uniform vec2 area = vec2(1280.0, 720.0);
uniform float px = 2.0;
uniform float slide = 0.0;
// The counter's far edge, over the window's top while it lies under the eye (screen px).
uniform float edge = 0.0;
// From the middle of the window, in the picture's pixels.
uniform vec2 lamp = vec2(-96.0, -74.0);
uniform float reach = 330.0;

const vec2 SIZE = vec2(640.0, 360.0);
const float STEPS = 7.0;
const float BAYER4[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

void fragment() {
	vec2 at = UV * vec2(area.x, area.y + edge) - vec2(0.0, edge);
	vec2 middle = floor(area * 0.5);
	vec2 cell = floor((at - middle) / px);
	vec2 art = floor((at - middle + vec2(slide, 0.0)) / px) + SIZE * 0.5;
	art.y = clamp(art.y, 0.0, SIZE.y - 1.0);
	vec3 c = texture(wood, (art + 0.5) / SIZE).rgb;
	float away = length((cell - lamp) * vec2(1.0, 1.2)) / reach;
	float light = clamp(1.12 - away * away * 0.95, 0.0, 1.0);
	ivec2 b = ivec2(int(cell.x) & 3, int(cell.y) & 3);
	float dither = (BAYER4[b.x + b.y * 4] + 0.5) / 16.0;
	light = clamp(floor(light * STEPS + dither) / STEPS, 0.0, 1.0);
	vec3 seen = c * mix(vec3(0.20, 0.19, 0.25), vec3(1.2, 1.08, 0.88), light);
	if (at.y < 0.0) {
		seen *= at.y < px - edge ? 1.7 : 0.45;
	}
	COLOR = vec4(seen, 1.0);
}
