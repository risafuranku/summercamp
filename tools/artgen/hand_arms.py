#!/usr/bin/env python3
"""The sleeve under each working hand (godot/assets/textury/hands_lo/hand3_*.png, and the
hands at the stations, st_*.png).

    python tools/artgen/hand_arms.py

A hand that reaches across the room (scripts/ui/work_hand.gd) leaves the bottom of its picture
in the air. This makes `arm3_<name>.png` (`armst_<name>.png` for a
station's, scripts/business/station_hands.gd) for each: what is drawn over that picture from UP rows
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


def lean(px):
	"""How far right the arm in the picture itself goes a row, over its last rows."""
	h = px.shape[0]
	mid = [sum(run(px, h - 1 - k)) * 0.5 for k in (0, 4, 8, 18, 22, 26)]
	return min(0.85, max(0.2, (sum(mid[:3]) - sum(mid[3:])) / 3.0 / 18.0))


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


# Drawn into a picture and the station's own now (the butter the brush leaves): the columns
# left of the first number, down to the second, cut off it.
CUT = {"st_brush_stroke.png": (21, 42)}
# The tap's own faucet drawn into the hand on its handle: the room has one, and this one hid
# the mug under it. Every grey pixel in this box, and the dark rim it leaves.
FAUCET = {"st_tap.png": (0, 31, 29, 76), "st_tap_act.png": (0, 31, 30, 76)}


def off_faucet(px, box):
	x0, y0, x1, y1 = box
	rgb = px[y0:y1, x0:x1, :3].astype(int)
	glove = (rgb[:, :, 0] - rgb[:, :, 2] > 26) & (rgb[:, :, 0] > 58) & (rgb[:, :, 1] - rgb[:, :, 2] > 12)
	glove[42 - y0:, :26 - x0] = False
	glove[:, :12] = False
	px[y0:y1, x0:x1][~glove] = 0


def main():
	for name, (across, down) in CUT.items():
		px = load(name).copy()
		px[:down, :across] = 0
		Image.fromarray(px).save(os.path.join(LO, name))
	for name, box in FAUCET.items():
		px = load(name).copy()
		off_faucet(px, box)
		Image.fromarray(px).save(os.path.join(LO, name))
	broom = load("hand3_broom.png")
	bh = broom.shape[0]

	def fold(row, u):
		left, right = run(broom, row)
		return broom[row, left + int(round((right - left) * u))]

	cost = {p: sum(int(abs(int(fold(bh - 1, u / 40.0)[0]) - int(fold(bh - 1 - p, u / 40.0)[0]))) for u in range(41)) for p in range(9, 26)}
	period = min(cost, key=cost.get)
	for path in sorted(glob.glob(os.path.join(LO, "hand3_*.png")) + glob.glob(os.path.join(LO, "st_*.png"))):
		station = os.path.basename(path).startswith("st_")
		name = os.path.basename(path)[3 if station else 6:-4]
		px = load(os.path.basename(path))
		h, w = px.shape[:2]
		slope = lean(px) if station else SLOPE
		out = np.zeros((UP + LONG, w + int(LONG * (slope + WIDEN)) + 4, 4), np.uint8)
		left, right = run(px, h - 1)
		# The cuff's left edge, where the last row has only its lip.
		left = max(0, min(left, min(run(px, h - 1 - k)[0] + int(k * 0.5) for k in range(0, 8))))
		skin = bare(px) if name != "broom" else set()
		for k in range(-UP, LONG):
			a = left + (k + 1) * (slope - WIDEN * 0.5)
			b = right + (k + 1) * (slope + WIDEN * 0.5)
			for x in range(max(0, int(round(a)) - 3), max(w, int(round(b)) + 4)):
				if k < 0 and (h + k, x) not in skin:
					continue
				if k >= 0 and not int(round(a)) <= x <= int(round(b)):
					continue
				c = fold(bh - period + k % period, min(1.0, max(0.0, (x - a) / (b - a))))
				if c[3] > 127:
					out[UP + k, x] = c
		Image.fromarray(out).save(os.path.join(LO, ("armst_%s.png" if station else "arm3_%s.png") % name))
		print("%-13s %d-%d, slope %.2f, bare arm %d px" % (name, left, right, slope, len(skin)))


if __name__ == "__main__":
	main()
