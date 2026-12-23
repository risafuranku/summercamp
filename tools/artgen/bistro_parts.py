#!/usr/bin/env python3
"""The parts of the bistro's station pictures that move, cut out of the pictures themselves
(nothing drawn), into godot/assets/textury/bistro:

    pot_goulash.png   the goulash in the pot (st_pot), a round that turns with the spoon
    peeler_drum.png   the peeler's drum (st_potatoes), it shakes and the potatoes jump behind it
    cutter_lever.png  the cutter's lever (st_potatoes), its pivot in LEVER_PIVOT
    cutter_wall.png   the bricks where the lever was drawn, from the same rows of the wall
    sink_full.png     the sink's water with suds (sink_water.py), round the tap's spout

    python tools/artgen/bistro_parts.py
"""
import os

from PIL import Image, ImageDraw

import sink_water

TEX = sink_water.TEX
DIR = os.path.join(TEX, "bistro")
GOULASH = ((80, 77), 44)          # centre, radius
DRUM = [(60, 49), (61, 41), (64, 34), (67, 33), (105, 33), (109, 36), (111, 42), (112, 48), (110, 51), (107, 55), (106, 62), (105, 68), (103, 71), (67, 71), (64, 66), (61, 59)]
LEVER = [(201, 14), (203, 11), (207, 11), (211, 14), (244, 38), (244, 41), (240, 41), (237, 39), (207, 18), (204, 18), (201, 16)]
LEVER_PIVOT = (242, 40)
SINK = (106, 48, 108, 77)         # x, y, w, h
SPOUT = (153, 48, 166, 63)        # the tap over the water


def cut(im, poly):
	big = Image.new("L", (im.width * 8, im.height * 8), 0)
	ImageDraw.Draw(big).polygon([(x * 8 + 4, y * 8 + 4) for x, y in poly], fill=255)
	mask = big.resize(im.size, Image.BOX).point(lambda v: 255 if v > 110 else 0)
	out = Image.new("RGBA", im.size, (0, 0, 0, 0))
	out.paste(im, (0, 0), mask)
	return out, mask


def wall(im, mask):
	"""The lever's place in bricks: the same rows, from where the joints meet best."""
	box = mask.getbbox()
	box = (box[0] - 1, box[1] - 1, box[2] + 1, box[3] + 1)
	px = im.load()
	best, by = None, 0
	for dx in range(-150, -(box[2] - box[0])):
		if box[0] + dx < 120:
			continue
		err = 0
		for y in range(box[1], box[3]):
			for x in range(box[0], box[2]):
				near = mask.getpixel((x, y)) == 0
				if near:
					err += sum(abs(a - b) for a, b in zip(px[x, y], px[x + dx, y]))
		if best is None or err < best:
			best, by = err, dx
	fat = Image.new("L", im.size, 0)
	for y in range(box[1], box[3]):
		for x in range(box[0], box[2]):
			if any(mask.getpixel((x + i, y + j)) for i in (-1, 0, 1) for j in (-1, 0, 1)):
				fat.putpixel((x, y), 255)
	out = Image.new("RGBA", im.size, (0, 0, 0, 0))
	for y in range(box[1], box[3]):
		for x in range(box[0], box[2]):
			if fat.getpixel((x, y)):
				out.putpixel((x, y), px[x + by, y] + (255,))
	return out


def main():
	pot = Image.open(os.path.join(DIR, "st_pot.png")).convert("RGB")
	(cx, cy), r = GOULASH
	disc = Image.new("RGBA", (r * 2, r * 2), (0, 0, 0, 0))
	for y in range(r * 2):
		for x in range(r * 2):
			if (x + 0.5 - r) ** 2 + (y + 0.5 - r) ** 2 <= r * r:
				disc.putpixel((x, y), pot.getpixel((cx - r + x, cy - r + y)) + (255,))
	disc.save(os.path.join(DIR, "pot_goulash.png"))

	pic = Image.open(os.path.join(DIR, "st_potatoes.png")).convert("RGB")
	drum, _ = cut(pic, DRUM)
	drum.crop(drum.getbbox()).save(os.path.join(DIR, "peeler_drum.png"))
	lever, mask = cut(pic, LEVER)
	bricks = wall(pic, mask)
	# Both keep the pivot in the middle, so the sprite turns on it.
	px, py = LEVER_PIVOT
	half = 46
	for im, name in ((lever, "cutter_lever"), (bricks, "cutter_wall")):
		out = Image.new("RGBA", (half * 2, half * 2), (0, 0, 0, 0))
		out.paste(im, (half - px, half - py))
		out.save(os.path.join(DIR, name + ".png"))

	x, y, w, h = SINK
	water = sink_water.water((w, h), 60)
	for j in range(h):
		for i in range(w):
			ex, ey = min(i, w - 1 - i), min(j, h - 1 - j)
			corner = ex < 7 and ey < 7 and (7 - ex) ** 2 + (7 - ey) ** 2 > 49
			tap = SPOUT[0] <= x + i < SPOUT[2] and SPOUT[1] <= y + j < SPOUT[3]
			if corner or tap:
				water.putpixel((i, j), (0, 0, 0, 0))
	water.save(os.path.join(DIR, "sink_full.png"))


if __name__ == "__main__":
	main()
