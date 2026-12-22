#!/usr/bin/env python3
"""The sleeve under each working hand (godot/assets/textury/hands_lo/hand3_*.png).

    python tools/artgen/hand_arms.py

A hand that reaches across the room (scripts/ui/work_hand.gd) leaves the bottom of its picture
in the air. This makes `arm3_<name>.png` for each: what is drawn over that picture from UP rows
above its bottom edge down and on to the right. Only the hands' own pixels: the broom's long
sleeve goes on fold by fold, and the others (their pictures end in a bare arm under a turned-up
cuff) get the same sleeve out from under the cuff. Run it again when a hand's picture changes.
"""
import glob
import os

import numpy as np
from PIL import Image

LO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "textury", "hands_lo")
UP = 30             # rows of the hand's picture it may cover (work_hand.gd ARM_UP)
LONG = 110          # rows below the picture
SLOPE = 0.62        # how far right the arm goes a row
WIDEN = 0.10        # and how much wider it gets


def load(name):
	return np.array(Image.open(os.path.join(LO, name)).convert("RGBA"))


def run(px, row):
	"""The arm in a row: from the right edge in, over gaps of a pixel or two (drips)."""
	solid = np.where(px[row, :, 3] > 127)[0]
	right = left = solid[-1]
	for x in solid[::-1]:
		if left - x > 3:
			break
		left = x
	return left, right


def is_grey(p):
	return int(max(p[:3])) - int(min(p[:3])) < 26


def bare(px):
	"""The bare arm under the cuff: from the last row up, whatever is not the cuff's grey."""
	h, w = px.shape[:2]
	left, right = run(px, h - 1)
	todo = [(h - 1, x) for x in range(left, right + 1) if px[h - 1, x, 3] > 127 and not is_grey(px[h - 1, x])]
	seen = set(todo)
	while todo:
		y, x = todo.pop()
		for ny, nx in ((y - 1, x), (y, x - 1), (y, x + 1), (y + 1, x)):
			if h - UP <= ny < h and 0 <= nx < w and (ny, nx) not in seen and px[ny, nx, 3] > 127 and not is_grey(px[ny, nx]):
				seen.add((ny, nx))
				todo.append((ny, nx))
	return seen


def main():
	broom = load("hand3_broom.png")
	bh = broom.shape[0]

	def fold(row, u):
		left, right = run(broom, row)
		return broom[row, left + int(round((right - left) * u))]

	cost = {p: sum(int(abs(int(fold(bh - 1, u / 40.0)[0]) - int(fold(bh - 1 - p, u / 40.0)[0]))) for u in range(41)) for p in range(9, 26)}
	period = min(cost, key=cost.get)
	for path in sorted(glob.glob(os.path.join(LO, "hand3_*.png"))):
		name = os.path.basename(path)[6:-4]
		px = load(os.path.basename(path))
		h, w = px.shape[:2]
		out = np.zeros((UP + LONG, w + int(LONG * (SLOPE + WIDEN)) + 4, 4), np.uint8)
		left, right = run(px, h - 1)
		# The cuff's left edge, where the last row has only its lip.
		left = max(0, min(left, min(run(px, h - 1 - k)[0] + int(k * 0.5) for k in range(0, 8))))
		skin = bare(px) if name != "broom" else set()
		for k in range(-UP, LONG):
			a = left + (k + 1) * (SLOPE - WIDEN * 0.5)
			b = right + (k + 1) * (SLOPE + WIDEN * 0.5)
			for x in range(max(0, int(round(a)) - 3), max(w, int(round(b)) + 4)):
				if k < 0 and (h + k, x) not in skin:
					continue
				if k >= 0 and not int(round(a)) <= x <= int(round(b)):
					continue
				c = fold(bh - period + k % period, min(1.0, max(0.0, (x - a) / (b - a))))
				if c[3] > 127:
					out[UP + k, x] = c
		Image.fromarray(out).save(os.path.join(LO, "arm3_%s.png" % name))
		print("%-8s %d-%d, bare arm %d px" % (name, left, right, len(skin)))


if __name__ == "__main__":
	main()
