#!/usr/bin/env python3
"""The parts of the Jednota's and the bowling alley's pictures that move, cut out of the
pictures themselves (nothing drawn):

    jednota/price_gun.png       the price gun off the packing table (st_store)
    jednota/table_patch.png     the table where it lay, from the bare iron beside it
    bowling/tap_beer_body.png   the beer tap without its handle
    bowling/tap_beer_handle.png the handle, its foot (HANDLE_FOOT) in the middle

    python tools/artgen/counter_parts.py
"""
import os

from PIL import Image, ImageFilter

from bistro_parts import cut
from sink_water import TEX

GUN = [(145, 46), (151, 46), (158, 53), (157, 58), (153, 62), (166, 79), (166, 85), (161, 89), (157, 88), (143, 71), (137, 74), (130, 68), (130, 62)]
PATCH = (124, 41, 172, 93)
BARE_DX = 48                      # the bare iron, this far to the right
HANDLE = (17, 0, 28, 19)
HANDLE_FOOT = (23, 18)


def main():
	jed, bowl = os.path.join(TEX, "jednota"), os.path.join(TEX, "bowling")
	table = Image.open(os.path.join(jed, "st_store.png")).convert("RGB")
	gun, mask = cut(table, GUN)
	gun.crop(gun.getbbox()).save(os.path.join(jed, "price_gun.png"))
	# The gun and its shadow (down and to the right of it), a ragged edge in the iron's grain.
	fat = mask.copy()
	fat.paste(255, (3, 2), mask)
	fat = fat.filter(ImageFilter.MaxFilter(7))
	x0, y0, x1, y1 = PATCH
	patch = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
	for y in range(y0, y1):
		for x in range(x0, x1):
			if fat.getpixel((x, y)):
				patch.putpixel((x - x0, y - y0), table.getpixel((x + BARE_DX, y)) + (255,))
	patch.save(os.path.join(jed, "table_patch.png"))

	tap = Image.open(os.path.join(bowl, "tap_beer.png")).convert("RGBA")
	handle = tap.crop(HANDLE)
	fx, fy = HANDLE_FOOT
	out = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
	out.paste(handle, (20 - fx + HANDLE[0], 20 - fy + HANDLE[1]))
	out.save(os.path.join(bowl, "tap_beer_handle.png"))
	tap.paste((0, 0, 0, 0), HANDLE)
	tap.save(os.path.join(bowl, "tap_beer_body.png"))


if __name__ == "__main__":
	main()
