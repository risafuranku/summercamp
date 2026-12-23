#!/usr/bin/env python3
"""The water of the corn stand's pot as a picture of its own (godot/assets/textury/corn/pot_water.png).

    python tools/artgen/pot_water.py

Cut from prop_pot.png, its own pixels, in the same frame: laid half see-through over the cobs
in the pot (scripts/corn/counter_station.gd), so that they lie in the water and not on it. Run
it again when the pot's picture changes.
"""
import os

from PIL import Image

CORN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "textury", "corn")
CENTRE = (47.5, 36.0)   # the water's oval in the picture
RADII = (33.5, 21.5)
TINT = (138, 168, 160)  # towards this
SHARE = 0.4


def main():
	pot = Image.open(os.path.join(CORN, "prop_pot.png")).convert("RGBA")
	out = Image.new("RGBA", pot.size, (0, 0, 0, 0))
	for y in range(pot.height):
		for x in range(pot.width):
			if ((x + 0.5 - CENTRE[0]) / RADII[0]) ** 2 + ((y + 0.5 - CENTRE[1]) / RADII[1]) ** 2 > 1.0:
				continue
			p = pot.getpixel((x, y))
			out.putpixel((x, y), tuple(int(p[i] * (1.0 - SHARE) + TINT[i] * SHARE) for i in range(3)) + (255,))
	out.save(os.path.join(CORN, "pot_water.png"))


if __name__ == "__main__":
	main()
