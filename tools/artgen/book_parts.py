#!/usr/bin/env python3
"""The small tick box of the account books, traced from the pencilled box of the same books
(closeup/parts/pencil_box.png): the nine-slice of the big one closed up to a black blot at
nine pixels, so its line is taken one pixel thick, with the hand's wobble in it.

    python tools/artgen/book_parts.py
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PARTS = os.path.join(HERE, "..", "..", "godot", "assets", "textury", "closeup", "parts")
SIZE = 9


def main():
	big = Image.open(os.path.join(PARTS, "pencil_box.png")).convert("RGBA")
	a = big.split()[3].load()
	px = big.load()
	w, h = big.size
	out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))

	def edge(at, n, along):
		"""The first pencilled pixel in from the edge at each of `n` steps along it."""
		found = []
		for i in range(n):
			for d in range(8):
				x, y = along(at + i, d)
				if a[x, y] > 128:
					found.append((d, px[x, y]))
					break
			else:
				found.append((0, px[0, 0]))
		low = min(d for d, _c in found)
		return [(min(1, d - low), c) for d, c in found]

	n = SIZE - 2
	for i, (d, c) in enumerate(edge(10, n, lambda s, k: (s, k))):
		out.putpixel((1 + i, d), c)
	for i, (d, c) in enumerate(edge(24, n, lambda s, k: (s, h - 1 - k))):
		out.putpixel((1 + i, SIZE - 1 - d), c)
	for i, (d, c) in enumerate(edge(4, n, lambda s, k: (k, s))):
		out.putpixel((d, 1 + i), c)
	for i, (d, c) in enumerate(edge(5, n, lambda s, k: (w - 1 - k, s))):
		out.putpixel((SIZE - 1 - d, 1 + i), c)
	out.save(os.path.join(PARTS, "pencil_tick_box.png"))


if __name__ == "__main__":
	main()
