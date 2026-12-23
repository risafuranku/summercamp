#!/usr/bin/env python3
"""The staffroom's bare locker, out of the one with a coat in it: the coat, the boots and
the photo filled with the locker's own back wall, row by row (nothing drawn).

    python tools/artgen/staffroom_parts.py
"""
import os
import random

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
CAMP = os.path.join(HERE, "..", "..", "godot", "assets", "textury", "camp")
# What goes and what it is filled with (x0, y0, x1, y1): the back wall, the floor.
FILL = [((5, 21, 42, 75), (32, 48, 41, 72)), ((5, 75, 30, 82), (30, 75, 41, 82))]
# The dark round the edge of the wall (pixels it takes to clear), as behind the coat.
SHADE = 5
SEED = 98


def main():
	im = Image.open(os.path.join(CAMP, "staff_locker_open.png")).convert("RGBA")
	src = im.copy()
	rnd = random.Random(SEED)
	for (x0, y0, x1, y1), (wx0, wy0, wx1, wy1) in FILL:
		wall = y0 < 70
		for y in range(y0, y1):
			k = (y - y0) / float(max(1, y1 - y0 - 1))
			row = int(round(wy0 + k * (wy1 - wy0 - 1)))
			for x in range(x0, x1):
				at = (rnd.randrange(wx0, wx1), min(wy1 - 1, max(wy0, row + rnd.randint(-1, 1))))
				r, g, b, a = src.getpixel(at)
				if wall:
					near = min(x - x0, x1 - 1 - x, y - y0)
					d = 0.45 + 0.55 * min(1.0, near / float(SHADE))
					r, g, b = int(r * d), int(g * d), int(b * d)
				im.putpixel((x, y), (r, g, b, a))
	im.save(os.path.join(CAMP, "staff_locker_bare.png"))


if __name__ == "__main__":
	main()
