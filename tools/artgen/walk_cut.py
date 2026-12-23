"""A walk for the people who have only their standing pictures: the hands of the businesses
and the staffroom (sets/<name>.png has `stand` and `work`, no `walk`, so they slid about the
camp with their feet together). Four frames a view, put together from their own legs and
arms: nothing is drawn, every pixel is one of theirs, moved. A drawn walk (figures.py batch)
may take its place later: `figures.py pack` writes the set anew.

    python tools/artgen/walk_cut.py [name ...]           # into the sets (again and again: the same)
    python tools/artgen/walk_cut.py --sheet out.png ...  # only a sheet to look at
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SETS = os.path.join(ROOT, "godot", "assets", "textury", "npc", "sets")

# Where the legs start to swing: under the hands for trousers, the hem of a skirt (the shin
# goes from under it already on its way: `skirt`). One number, or one a view.
PEOPLE = {
	"dvorakova": {"cut": 103, "skirt": True},
	"franta": {"cut": 77},
	"hanka": {"cut": 97, "skirt": True},
	"ivan": {"cut": 78},
	"jaromir": {"cut": [92, 91, 91, 76, 76]},
	"klara": {"cut": 83, "skirt": True},
	"lojza": {"cut": 80},
	"marta": {"cut": 103, "skirt": True},
	"mirek": {"cut": 86},
	"novak_boy": {"cut": 79},
	"novakova": {"cut": 91},
	"pepa": {"cut": 78},
	"pepicek": {"cut": 79},
	"zdenka": {"cut": 106, "skirt": True},
}
# The broom of <name>_sweep.png: the lower hand on it, and the top of its head (pixels).
BROOMS = {
	"dvorakova": ((49, 58), (62, 94)),
	"hanka": ((37, 61), (49, 91)),
	"ivan": ((37, 64), (53, 103)),
	"jaromir": ((35, 63), (52, 98)),
	"marta": ((38, 67), (49, 95)),
	"mirek": ((45, 56), (52, 96)),
	"zdenka": ((39, 63), (51, 98)),
}
STAFF = os.path.join(ROOT, "godot", "assets", "textury", "npc", "staff")
# A stroke: the broom's foot along the ground, its lift, how far they lean after it.
STROKE = [(-7, 0, 0), (1, 0, 1), (8, 0, 3), (1, 4, 1)]
PAD = 16          # room on both sides for the stride
STRIDE = 13.0     # the side view's foot from under the body, pixels
FAR = 0.74        # the far leg, in the near one's shade
SHOULDER, HAND = 36, 78


def warp(src, fx, fy):
	"""src's pixels at (x - fx(row), fy(row)) for every row of the result (nearest)."""
	h, w = src.shape[:2]
	out = np.zeros_like(src)
	for r in range(h):
		sr = int(round(fy(r)))
		if sr < 0 or sr >= h:
			continue
		d = int(round(fx(r)))
		if d >= 0:
			out[r, d:] = src[sr, :w - d]
		else:
			out[r, :d] = src[sr, -d:]
	return out


def leg(src, cut, base, reach, lift, curve=1.0, shade=1.0):
	"""A leg swung from `cut`: `base` px aside at the cut, `reach` at the foot, the foot
	`lift` px up (the knee bent: the shin foreshortened, the shoe whole)."""
	h = src.shape[0]
	shoe = h - 13

	def fy(r):
		if r < cut:
			return -1
		if lift == 0:
			return r
		if r >= shoe - lift:
			return r + lift
		return cut + (r - cut) * (shoe - cut) / float(max(1, shoe - lift - cut))

	def fx(r):
		t = min(1.0, max(0.0, (r - cut) / float(max(1, shoe - lift - cut))))
		return base + (reach - base) * t ** curve
	out = warp(src, fx, fy)
	if shade != 1.0:
		out[..., :3] = (out[..., :3] * shade).astype(np.uint8)
	return out


def over(dst, src, dy=0):
	"""src over dst, `dy` px lower."""
	h = dst.shape[0]
	s = np.zeros_like(src)
	if dy >= 0:
		s[dy:] = src[:h - dy]
	else:
		s[:dy] = src[-dy:]
	m = s[..., 3] > 0
	dst[m] = s[m]


def split_column(body, cut):
	"""The column between the legs (front, back and the three-quarter views)."""
	h = body.shape[0]
	mids = []
	for r in range(cut + 2, h - 12):
		on = np.nonzero(body[r, :, 3])[0]
		if len(on) < 2:
			continue
		g = np.diff(on)
		if g.max() > 1:
			k = int(g.argmax())
			mids.append((on[k] + on[k + 1]) / 2.0)
	if mids:
		return int(round(float(np.median(mids[:max(1, len(mids) // 2)]))))
	on = np.nonzero(body[cut + 4:h - 12, :, 3].any(axis=0))[0]
	return int((on[0] + on[-1]) / 2)


def whole(leg_pic, least=30):
	"""The leg without the other one's crumbs (what the split cut off its shoe)."""
	on = leg_pic[..., 3] > 0
	seen = np.zeros_like(on)
	h, w = on.shape
	for r0, c0 in zip(*np.nonzero(on)):
		if seen[r0, c0]:
			continue
		seen[r0, c0] = True
		stack, part = [(r0, c0)], []
		while stack:
			r, c = stack.pop()
			part.append((r, c))
			for a, b in ((r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)):
				if 0 <= a < h and 0 <= b < w and on[a, b] and not seen[a, b]:
					seen[a, b] = True
					stack.append((a, b))
		if len(part) < least:
			for r, c in part:
				leg_pic[r, c] = 0
	return leg_pic


def near_leg(body, cut):
	"""The side view's near leg alone: the far foot, a little ahead, taken off."""
	h = body.shape[0]
	out = body.copy()
	out[:cut] = 0
	ends = []
	for r in range(h - 7, h):
		on = np.nonzero(body[r, :, 3])[0]
		if len(on) < 2:
			continue
		g = np.nonzero(np.diff(on) > 1)[0]
		ends.append(on[g[0]] if len(g) else on[-1])
	if ends:
		end = int(np.median(ends))
		out[h - 17:, end + 1:] = 0
	return out


def arms(body, view, k):
	"""The arms' swing in the views where they hang at the sides: one hand up by `k` px (the
	arm toward or away from you), the other as it is. k < 0: the other one."""
	if k == 0:
		return body
	out = body.copy()
	on = np.nonzero(body[SHOULDER + 14:HAND - 8, :, 3].any(axis=0))[0]
	left, right = int(on[0]), int(on[-1])
	wide = 8
	cols = range(left, left + wide) if k > 0 else range(right - wide + 1, right + 1)
	inner = left + wide + 5 if k > 0 else right - wide - 5
	n = abs(k)
	for x in cols:
		col = body[SHOULDER:HAND, x].copy()
		L = HAND - SHOULDER
		for i in range(L):
			j = int(i * L / float(L - n)) if i < L - n else -1
			# Under the lifted hand: the skirt or the coat next to it, or nothing.
			out[SHOULDER + i, x] = col[min(j, L - 1)] if j >= 0 else body[SHOULDER + i, inner]
		if body[HAND + 1, x, 3] == 0:
			for i in range(L - n, L):
				out[SHOULDER + i, x] = 0
	return out


def frames_of(im, view, spec):
	cut = spec["cut"][view] if isinstance(spec["cut"], list) else spec["cut"]
	skirt = bool(spec.get("skirt", False))
	src = np.array(im)
	h, w = src.shape[:2]
	body = np.zeros((h, w + PAD * 2, 4), np.uint8)
	body[:, PAD:PAD + w] = src
	top = body.copy()
	top[cut:] = 0
	hip = 0.32 if skirt else 0.0
	out = []
	if view == 2:
		near = near_leg(body, cut)
		a = STRIDE * (0.8 if skirt else 1.0)
		for n in range(4):
			f = np.zeros_like(body)
			if n == 0:
				over(f, leg(near, cut, -a * hip, -a, 3, 1.5, FAR), 0)
				over(f, leg(near, cut, a * hip, a, 0), 0)
				dy = 2
			elif n == 1:
				over(f, leg(near, cut, 0, -4, 7, 1.6, FAR), 0)
				over(f, leg(near, cut, 0, 0, 0), 0)
				dy = 0
			elif n == 2:
				over(f, leg(near, cut, a * hip, a, 0, 1.0, FAR), 0)
				over(f, leg(near, cut, -a * hip, -a, 3, 1.5), 0)
				dy = 2
			else:
				over(f, leg(near, cut, 0, 0, 0, 1.0, FAR), 0)
				over(f, leg(near, cut, 0, -4, 7, 1.6), 0)
				dy = 0
			over(f, top, dy)
			out.append(f)
		return out
	x = split_column(body, cut)
	pics = [body.copy(), body.copy()]
	pics[0][:, x:] = 0
	pics[1][:, :x] = 0
	for p in pics:
		p[:cut] = 0
		whole(p)
	# Three-quarter views go to the right of the picture as well; from behind the leg in
	# front is the farther one, so it is the one drawn higher.
	side = {0: 0.0, 1: 7.0, 3: 7.0, 4: 0.0}[view]
	away = view >= 3
	for n in range(4):
		f = np.zeros_like(body)
		fore = 0 if n < 2 else 1
		if n % 2 == 0:
			hi, lo = (fore, 1 - fore) if away else (1 - fore, fore)
			sgn = 1.0 if away else -1.0
			# (Crossing, the left leg to the right, they pass closer than they part.)
			reach = side * sgn * (0.45 if (hi == 0) == (sgn > 0) else 1.0)
			over(f, leg(pics[hi], cut, reach * hip, reach, 8, 1.2, 0.86))
			over(f, leg(pics[lo], cut, -reach * hip, -reach, 0))
			over(f, arms(top, view, 5 if lo == 0 else -5), 2)
		else:
			over(f, leg(pics[1 - fore], cut, 0, 0, 4, 1.2, 0.93))
			over(f, leg(pics[fore], cut, 0, 0, 0))
			over(f, top, 0)
		out.append(f)
	return out


def sweep_of(name):
	"""-> [frames](picture, ax, ay): the broom swung from the lower hand, the body after it."""
	(hx, hy), (bx, by) = BROOMS[name]
	src = np.array(Image.open(os.path.join(STAFF, name + "_sweep.png")).convert("RGBA"))
	h, w = src.shape[:2]
	# (The generator's magenta left between the arm and the stick.)
	c = src.astype(int)
	src[(c[..., 0] > 120) & (c[..., 1] < 90) & (c[..., 2] > 70)] = 0
	broom = np.zeros((h, w), bool)
	for r in range(hy + 3, h):
		on = np.nonzero(src[r, :, 3])[0]
		if not len(on):
			continue
		line = hx + (bx - hx) * min(1.0, (r - hy) / float(by - hy))
		runs = np.split(on, np.nonzero(np.diff(on) > 1)[0] + 1)
		if len(runs) > 1 and runs[-1][-1] >= line - 4:
			for run in runs[1:]:
				if run[0] >= line - 11:
					broom[r, run] = True
		else:
			broom[r, on[on >= line - (4 if r < by else 7)]] = True
	feet = np.nonzero(src[h - 6:, :, 3].any(axis=0) & ~broom[h - 6:].any(axis=0))[0]
	mid = (feet[0] + feet[-1]) / 2.0
	out = []
	for reach, lift, lean in STROKE:
		f = np.zeros((h, w + PAD * 2, 4), np.uint8)
		def bend(r):
			# From the knees up: the feet stay where they are.
			return lean * min(1.0, max(0.0, (h - 24 - r) / float(h - 24)))
		for r in range(h):
			d = int(round(bend(r)))
			for x in np.nonzero(src[r, :, 3])[0]:
				if not broom[r, x]:
					f[r, PAD + x + d] = src[r, x]
		grip = bend(hy)
		for r in range(hy, h):
			t = (r - hy) / float(h - 1 - hy)
			d = int(round(grip + (reach - grip) * t))
			to = r - int(round(lift * t))
			for x in np.nonzero(broom[r])[0]:
				f[to, PAD + x + d] = src[r, x]
		x0, y0, x1, y1 = trim(f)
		out.append((Image.fromarray(f[y0:y1, x0:x1]), round(mid + PAD - x0, 2), h - y0))
	return out


def trim(f):
	ys, xs = np.nonzero(f[..., 3])
	return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def load(name):
	im = Image.open(os.path.join(SETS, name + ".png")).convert("RGBA")
	with open(os.path.join(SETS, name + ".json"), encoding="utf-8") as fh:
		d = json.load(fh)
	return im, d


def walk_of(name):
	"""-> [views][frames](picture, ax, ay)"""
	im, d = load(name)
	res = []
	for v in range(5):
		x, y, w, h, ax, ay = d["anims"]["stand"][v][0]
		row = []
		for f in frames_of(im.crop((x, y, x + w, y + h)), v, PEOPLE[name]):
			x0, y0, x1, y1 = trim(f)
			row.append((Image.fromarray(f[y0:y1, x0:x1]), round(ax + PAD - x0, 2), ay - y0))
		res.append(row)
	return res


def put_in(name):
	im, d = load(name)
	anims = d["anims"]
	if "walk" in anims and not d.get("walk_cut"):
		print("%s has a drawn walk" % name)
		return
	base_h = d.get("walk_cut", im.height)
	im = im.crop((0, 0, im.width, base_h))
	pics = walk_of(name)
	if name in BROOMS:
		# Seen from the side only (view 3): doom_figure turns it to you by that side.
		pics.append(sweep_of(name))
	width, x, y, row_h = im.width, 0, base_h + 1, 0
	place = []
	for row in pics:
		for p, ax, ay in row:
			if x + p.width > width:
				x, y, row_h = 0, y + row_h + 1, 0
			place.append((x, y))
			x += p.width + 1
			row_h = max(row_h, p.height)
	atlas = Image.new("RGBA", (width, y + row_h))
	atlas.paste(im, (0, 0))
	walk, k = [], 0
	for row in pics:
		fr = []
		for p, ax, ay in row:
			atlas.paste(p, place[k])
			fr.append([place[k][0], place[k][1], p.width, p.height, ax, ay])
			k += 1
		walk.append(fr)
	anims["walk"] = walk[:5]
	if len(walk) > 5:
		anims["sweep"] = [[], [], walk[5], [], []]
	d["walk_cut"] = base_h
	atlas.save(os.path.join(SETS, name + ".png"))
	with open(os.path.join(SETS, name + ".json"), "w", encoding="utf-8", newline="\n") as fh:
		json.dump(d, fh, separators=(",", ":"))
	print("%s: %d frames, atlas %dx%d" % (name, len(place), atlas.width, atlas.height))


def sheet(names, out, views=(0, 1, 2, 3, 4)):
	cell = 74
	o = Image.new("RGBA", (cell * 4 * len(views), 134 * len(names)), (92, 104, 92, 255))
	for i, n in enumerate(names):
		pics = walk_of(n)
		for j, v in enumerate(views):
			for k, (p, ax, ay) in enumerate(pics[v]):
				o.alpha_composite(p, (int((j * 4 + k) * cell + cell / 2 - ax), int(i * 134 + 131 - ay)))
	o.save(out)


if __name__ == "__main__":
	args = sys.argv[1:]
	if args[:1] == ["--sheet"]:
		sheet(args[2:] or list(PEOPLE), args[1])
	else:
		for who in args or list(PEOPLE):
			put_in(who)
