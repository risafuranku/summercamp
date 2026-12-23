#!/usr/bin/env python3
"""The water in a bar's sink (godot/assets/textury/pub/sink_water.png, laid in the washer's
basin by scripts/pub/wash_station.gd): the lake's own water greyed and lit by the lamp, and
suds round its edge, every one of them the bistro's bubbles picture.

    python tools/artgen/sink_water.py
"""
import os
import random

from PIL import Image

TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "textury")
SIZE = (74, 52)
TINT = (52, 74, 94)   # towards this
SHARE = 0.8


def main():
	rng = random.Random(7)
	lake = Image.open(os.path.join(TEX, "camp", "lake_water.png")).convert("RGB")
	out = Image.new("RGBA", SIZE)
	for y in range(SIZE[1]):
		for x in range(SIZE[0]):
			p = lake.getpixel((x, y))
			out.putpixel((x, y), tuple(min(255, int(p[i] * 1.5 * (1.0 - SHARE) + TINT[i] * SHARE)) for i in range(3)) + (255,))
	suds = Image.open(os.path.join(TEX, "bistro", "bubbles.png")).convert("RGBA")
	w, h = suds.size
	spots = []
	for i in range(38):
		side = rng.choice("tblr")
		deep = int(abs(rng.gauss(0, 5)))
		if side in "tb":
			spots.append((rng.randint(-3, SIZE[0] - 5), deep - 4 if side == "t" else SIZE[1] - h + 4 - deep))
		else:
			spots.append((deep - 4 if side == "l" else SIZE[0] - w + 4 - deep, rng.randint(-3, SIZE[1] - 5)))
	for i, (x, y) in enumerate(spots):
		s = suds
		if i % 2:
			s = s.transpose(Image.FLIP_LEFT_RIGHT)
		if i % 3 == 0:
			s = s.transpose(Image.FLIP_TOP_BOTTOM)
		out.paste(s, (x, y), s)
	out.save(os.path.join(TEX, "pub", "sink_water.png"))


if __name__ == "__main__":
	main()
