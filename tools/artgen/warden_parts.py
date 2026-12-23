#!/usr/bin/env python3
"""The wardens cut into what they wear: head, top, trousers, boots.

Every picture of a warden (assets/textury/npc/warden_<x>[_pose].png and the frames of
sets/warden_<x>.png) gets a label map: whose pixel each one is. warden_wardrobe.py makes
the parts the game lays over one another from them.

    python tools/artgen/warden_parts.py label [x...]          label maps -> tools/artgen/parts/<x>/<frame>.png
    python tools/artgen/warden_parts.py sheet x OUT [frames]  the label maps over the pictures, to look at

The maps are kept in the repo: they are the hand-checked part of the work. A pixel
classifier learns from the frames listed in parts/trusted.json (their maps are right) and
labels the others; what it gets wrong is put right in parts/fixes.json: {warden: {frame:
[[part, [x, y, x, y, ...]], ["line", [x, y, ...], width], ...]}}, polygons in the frame's
own pixels, a line being a thing held (the top's).
"""
import glob
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import spsolve

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
NPC = os.path.join(ROOT, "godot", "assets", "textury", "npc")
PARTS = os.path.join(HERE, "parts")

NONE, HEAD, TOP, PANTS, BOOTS, OVER = range(6)
NAMES = {"none": NONE, "head": HEAD, "top": TOP, "pants": PANTS, "boots": BOOTS, "over": OVER}
COLS = {HEAD: (255, 90, 200), TOP: (70, 220, 70), PANTS: (60, 120, 255), BOOTS: (255, 170, 40), OVER: (240, 240, 240)}
WARDENS = "abcd"


# ── the pictures ─────────────────────────────────────────────────────────────

def frames(w):
	"""{key: RGBA array}: "stand", "row"... the poses' own pictures; "walk/2/0" a frame of
	the set (animation / view / frame)."""
	out = {}
	for f in sorted(glob.glob(os.path.join(NPC, "warden_%s*.png" % w))):
		stem = os.path.basename(f)[:-4]
		pose = stem[len("warden_%s" % w):].lstrip("_") or "stand"
		out[pose] = np.array(Image.open(f).convert("RGBA"))
	sp = os.path.join(NPC, "sets", "warden_%s" % w)
	atlas = np.array(Image.open(sp + ".png").convert("RGBA"))
	meta = json.load(open(sp + ".json"))
	for anim, views in meta["anims"].items():
		for v, frs in enumerate(views):
			for n, fr in enumerate(frs):
				x, y, fw, fh = fr[:4]
				out["%s/%d/%d" % (anim, v, n)] = atlas[y:y + fh, x:x + fw]
	return out


def hsv(a):
	rgb = a[..., :3].astype(np.float32) / 255.0
	mx, mn = rgb.max(-1), rgb.min(-1)
	d = mx - mn
	r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
	h = np.zeros_like(mx)
	m = d > 1e-6
	i = m & (mx == r)
	h[i] = ((g - b)[i] / d[i]) % 6
	i = m & (mx == g) & (mx != r)
	h[i] = (b - r)[i] / d[i] + 2
	i = m & (mx == b) & (mx != r) & (mx != g)
	h[i] = (r - g)[i] / d[i] + 4
	s = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
	return h * 60.0, s, mx


# ── who a pixel belongs to ───────────────────────────────────────────────────
# A pixel classifier taught on the maps that are already right (parts/trusted.json), then
# evened out over the picture. The first maps came from colour rules and were checked by eye.

def head_box(solid):
	"""Where the head is: the surroundings of the figure's topmost pixels (a lying figure's
	is not there: its maps are by hand, fixes.json)."""
	h = solid.shape[0]
	ys, xs = np.nonzero(solid)
	top = ys.min()
	near = xs[ys < top + 6]
	cx = (near.min() + near.max()) / 2
	size = round(23 * (1.0 if h > 60 else 0.8))
	return [cx - 13, top, cx + 13, top + size]


def skin_of(a):
	h, s, v = hsv(a)
	return (a[..., 3] > 127) & (h > 36) & (h < 43) & (s > 0.5) & (v > 0.45)


def feats(w, a, jit=None):
	"""What the classifier knows of each pixel: its colour, its surroundings' at four sizes,
	where it is from the head and from the ground, and whose picture it is."""
	solid = a[..., 3] > 127
	box = head_box(solid)
	rgb = a[..., :3].astype(np.float32) / 255
	if jit is not None:
		rgb = np.clip(rgb * jit, 0, 1)
	b = a.copy()
	b[..., :3] = (rgb * 255).astype(np.uint8)
	h, s, v = hsv(b)
	f = [rgb[..., 0], rgb[..., 1], rgb[..., 2], np.cos(np.radians(h)) * s, np.sin(np.radians(h)) * s, s, v]
	m = solid.astype(float)
	mean = lambda x, r: ndimage.uniform_filter(x * m, 2 * r + 1, mode="constant") / np.maximum(ndimage.uniform_filter(m, 2 * r + 1, mode="constant"), 1e-6)
	for r in (1, 2, 4, 7):
		for c in range(3):
			f.append(mean(rgb[..., c].astype(float), r))
	f.append(mean(v.astype(float) ** 2, 2) - mean(v.astype(float), 2) ** 2)
	hh, ww = solid.shape
	yy, xx = np.mgrid[0:hh, 0:ww].astype(float)
	cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
	f += [xx - cx, yy - cy, np.hypot(xx - cx, yy - cy), hh - yy, yy / hh]
	low = np.where(solid.any(0), hh - 1 - np.argmax(solid[::-1], 0), 0)
	f.append(low[None, :] - yy)
	f.append(ndimage.distance_transform_edt(solid))
	for q in WARDENS:
		f.append(np.full(solid.shape, float(q == w)))
	return np.stack(f, -1)[solid].astype(np.float32)


def learn():
	"""The classifier, taught on the trusted maps (and on them with other light)."""
	from sklearn.ensemble import HistGradientBoostingClassifier
	rng = np.random.default_rng(3)
	xs, ys = [], []
	for w, keys in json.load(open(os.path.join(PARTS, "trusted.json"))).items():
		fr = frames(w)
		for k in keys:
			lab = labels(w, k)[fr[k][..., 3] > 127]
			for jit in (None, rng.uniform((.7, .7, .65), (1.35, 1.3, 1.4))):
				xs.append(feats(w, fr[k], jit))
				ys.append(lab)
	x, y = np.concatenate(xs), np.concatenate(ys)
	pick = rng.permutation(np.flatnonzero(y > 0))[:160000]
	m = HistGradientBoostingClassifier(max_iter=100, learning_rate=.12, max_leaf_nodes=40, min_samples_leaf=40, l2_regularization=1.0)
	return m.fit(x[pick], y[pick])


def spread(a, prob, hold=0.35, beta=60.0):
	"""The likeliest label of each pixel, evened out along the picture: neighbours of a
	like colour agree (a random walker with the classifier's odds as its prior)."""
	solid = a[..., 3] > 127
	n = int(solid.sum())
	idx = -np.ones(solid.shape, int)
	idx[solid] = np.arange(n)
	rgb = a[..., :3].astype(float) / 255.0
	ii, jj, ww = [], [], []
	for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
		y0, y1 = 0, solid.shape[0] - dy
		x0, x1 = max(0, -dx), solid.shape[1] - max(0, dx)
		p = idx[y0:y1, x0:x1]
		q = idx[y0 + dy:y1 + dy, x0 + dx:x1 + dx]
		ok = (p >= 0) & (q >= 0)
		d2 = ((rgb[y0:y1, x0:x1] - rgb[y0 + dy:y1 + dy, x0 + dx:x1 + dx]) ** 2).sum(-1)
		wgt = np.exp(-beta * d2) + 0.02
		if dy and dx:
			wgt = wgt * 0.6
		ii.append(p[ok]); jj.append(q[ok]); ww.append(wgt[ok])
	ii = np.concatenate(ii); jj = np.concatenate(jj); ww = np.concatenate(ww)
	m = coo_matrix((np.r_[ww, ww], (np.r_[ii, jj], np.r_[jj, ii])), shape=(n, n)).tocsr()
	eq = (diags(np.asarray(m.sum(1)).ravel() + hold) - m).tocsc()
	return np.stack([spsolve(eq, hold * prob[:, c]) for c in range(prob.shape[1])], 1)


def by_hand(shape, fix):
	"""The labels said by hand (parts/fixes.json): polygons, and lines of what is held."""
	hard = np.zeros(shape, np.uint8)
	for f in fix:
		im = Image.new("L", (shape[1], shape[0]), 0)
		d = ImageDraw.Draw(im)
		pts = list(zip(f[1][0::2], f[1][1::2]))
		if f[0] == "line":
			d.line(pts, fill=1, width=f[2])
		else:
			d.polygon(pts, fill=1, outline=1)
		hard[np.array(im) > 0] = TOP if f[0] == "line" else NAMES[f[0]]
	return hard


def label(model, w, a, hard):
	solid = a[..., 3] > 127
	prob = model.predict_proba(feats(w, a))
	h = hard[solid]
	for c, name in enumerate(model.classes_):
		prob[h > 0, c] = (h[h > 0] == name)
	out = np.zeros(solid.shape, np.uint8)
	out[solid] = np.array(model.classes_)[spread(a, prob).argmax(1)]
	out[hard > 0] = hard[hard > 0]
	return tidy(belong(out, solid, hard, skin_of(a)), solid, hard)


def belong(lab, solid, hard, skin):
	"""A piece cut off from its part's main one goes where it touches: a green patch on a
	green boot is the boot's, a boot past the trousers is not the jacket's, mud on the
	knee is the trousers', a puff of smoke by the head the hand's."""
	eight = np.ones((3, 3))
	for c in (HEAD, TOP, BOOTS, TOP, PANTS):
		labs, n = ndimage.label(lab == c, eight)
		if n < 1:
			continue
		size = ndimage.sum(lab == c, labs, range(1, n + 1))
		main = 1 + int(np.argmax(size))
		for i in range(1, n + 1):
			b = labs == i
			if (c != BOOTS and i == main) or (hard[b] > 0).any():
				continue
			if c == HEAD:
				lab[b] = TOP
				continue
			ring = ndimage.binary_dilation(b, eight) & ~b & solid
			if not ring.any():
				continue
			cnt = np.bincount(lab[ring], minlength=6)
			allc = cnt[1:].sum()
			if c == PANTS:
				# A dark thing in a hand, not a leg.
				if b.sum() < 60 and cnt[TOP] > 0.4 * allc:
					lab[b] = TOP
				continue
			if c == TOP:
				if cnt[BOOTS] > 0.5 * allc or (cnt[PANTS] + cnt[BOOTS] > 0.8 * allc and b.sum() > 30 and skin[b].mean() < 0.08):
					lab[b] = BOOTS
			else:
				edge = (ndimage.binary_dilation(b, eight) & ~solid).sum()
				if cnt[PANTS] > 0.7 * allc and (edge == 0 or (b.sum() < 25 and edge < 6)):
					lab[b] = PANTS
				elif cnt[TOP] > 0.7 * allc and cnt[PANTS] == 0:
					lab[b] = TOP
	return lab


def hem(w, a, lab, hard):
	"""The jacket's last rows are the jacket's: its cloth just under the top's edge that the
	map gave to the trousers, by its colour, with the dark line that ends it."""
	h, s, v = hsv(a)
	if w == "b":
		cloth = ((h > 338) | (h < 14)) & (s > 0.6)
	else:
		cloth = (h > 34) & (h < 165) & (s > (0.43 if w == "d" else 0.36)) & (v < 0.27)
	near = ndimage.binary_dilation(lab == TOP, np.ones((3, 3)), iterations=9)
	can = (lab == PANTS) & cloth & near & (hard == 0)
	can = ndimage.binary_closing(np.pad(can | (lab == TOP), 4), np.ones((3, 3)), iterations=1)[4:-4, 4:-4] & (lab == PANTS) & near & (hard == 0)
	labs, n = ndimage.label(can, np.ones((3, 3)))
	touch = ndimage.binary_dilation(lab == TOP, np.ones((3, 3)))
	out = lab.copy()
	for i in range(1, n + 1):
		m = labs == i
		if (m & touch).any() and (m & cloth).sum() > 0.35 * m.sum():
			out[m] = TOP
	return out


def cuff(w, a, lab, hard):
	"""The boot's top edge and its sole in the air are the boot's: its colour, grown from it."""
	h, s, v = hsv(a)
	lab = lab.copy()
	hand = (lab == PANTS) & (h > 28) & (h < 44) & (s > 0.5) & (v > 0.42) & (hard == 0)
	hand[int(lab.shape[0] * 0.62):] = False
	if hand.sum() >= 4:
		lab[ndimage.binary_dilation(hand, np.ones((3, 3))) & (lab == PANTS) & ((s > 0.45) & (h < 48))] = TOP
	if w == "a":
		leather = (h > 39) & (h < 75) & (s > 0.4) & (v > 0.17)
	else:
		leather = (h > 16) & (h < 47) & (s > 0.5) & (v > 0.17)
	out = lab.copy()
	can = (lab == PANTS) & leather & (hard == 0)
	grown = lab == BOOTS
	for _i in range(7):
		grown = grown | (ndimage.binary_dilation(grown, np.ones((3, 3))) & can)
	grown = (ndimage.binary_closing(np.pad(grown, 3), np.ones((3, 3)))[3:-3, 3:-3] & (lab == PANTS) & (hard == 0)) | grown
	labs, n = ndimage.label(grown & (lab == PANTS), np.ones((3, 3)))
	for i in range(1, n + 1):
		m = labs == i
		if (m & can).sum() >= 6:
			out[m] = BOOTS
	return out


def knee(w, a, lab, hard):
	"""Grey trousers the map gave to the coat over them, blue ones it gave to the jacket."""
	h, s, v = hsv(a)
	if w == "d":
		grey = (lab == TOP) & (s < 0.22) & (v > 0.09) & (v < 0.34) & (hard == 0)
	elif w in "ac":
		grey = (lab == TOP) & (s > 0.35) & (h > 205) & (h < 285) & (v > 0.11) & (hard == 0)
	else:
		return lab
	labs, n = ndimage.label(grey, np.ones((3, 3)))
	leg = ndimage.binary_dilation(lab == PANTS, np.ones((3, 3)))
	out = lab.copy()
	for i in range(1, n + 1):
		m = labs == i
		if m.sum() > 7 and (m & leg).sum() >= 4:
			out[m] = PANTS
	return out


def tidy(lab, solid, hard):
	"""Specks of one label inside another go to what is round them."""
	for _i in range(2):
		for c in range(1, 6):
			m = lab == c
			labs, n = ndimage.label(m, np.ones((3, 3)))
			for i in range(1, n + 1):
				b = labs == i
				if b.sum() >= 7 or (hard[b] > 0).any():
					continue
				ring = ndimage.binary_dilation(b, np.ones((3, 3))) & ~b & solid
				if ring.any():
					lab[b] = np.bincount(lab[ring]).argmax()
	return lab


# ── keeping and looking ──────────────────────────────────────────────────────

def path(w, key):
	return os.path.join(PARTS, w, key.replace("/", "-") + ".png")


def fixes():
	p = os.path.join(PARTS, "fixes.json")
	return json.load(open(p)) if os.path.exists(p) else {}


def do_label(ws, only=None, again=False):
	"""`again`: the kept maps stay, only the rules by colour go over them once more."""
	fx = fixes()
	right = json.load(open(os.path.join(PARTS, "trusted.json")))
	model = None
	for w in ws:
		os.makedirs(os.path.join(PARTS, w), exist_ok=True)
		for key, a in frames(w).items():
			if only and key not in only:
				continue
			hard = by_hand(a.shape[:2], fx.get(w, {}).get(key, []))
			hard[a[..., 3] < 128] = 0
			if again or key in right.get(w, []):
				lab = labels(w, key)
				lab[hard > 0] = hard[hard > 0]
			else:
				model = model or learn()
				lab = label(model, w, a, hard)
			lab = cuff(w, a, hem(w, a, lab, hard), hard)
			if w != "d" or key.split("/")[0] in ("walk", "run", "stand", "idle", "fix"):
				lab = knee(w, a, lab, hard)
			lab = tidy(lab, a[..., 3] > 127, hard)
			Image.fromarray(lab * 50).save(path(w, key))


def labels(w, key):
	return np.array(Image.open(path(w, key))) // 50


def sheet(w, out, keys, k=4, width=1500, grid=True):
	fr = frames(w)
	keys = [x for x in fr if not keys or any(x == q or (q.endswith("*") and x.startswith(q[:-1])) for q in keys)]
	cv = Image.new("RGB", (width, 6000), (70, 76, 90))
	d = ImageDraw.Draw(cv)
	x = y = rowh = 0
	for key in keys:
		a = fr[key]
		lab = labels(w, key)
		im = Image.fromarray(a).resize((a.shape[1] * k, a.shape[0] * k), 0)
		tint = np.zeros(a.shape, np.uint8)
		for c, col in COLS.items():
			tint[lab == c] = (*col, 255)
		t = Image.fromarray(tint).resize(im.size, 0)
		bw = im.width * 2 + 14
		if x + bw > width:
			x = 0
			y += rowh + 6
			rowh = 0
		cv.paste(im, (x, y + 12), im)
		dim = Image.blend(im.convert("RGB"), t.convert("RGB"), 0.55)
		cv.paste(dim, (x + im.width + 4, y + 12), t)
		if grid:
			for q in range(0, a.shape[0], 10):
				d.line((x + im.width + 4, y + 12 + q * k, x + bw - 10, y + 12 + q * k), fill=(110, 116, 130) if q % 50 else (255, 255, 0))
			for q in range(0, a.shape[1], 10):
				d.line((x + im.width + 4 + q * k, y + 12, x + im.width + 4 + q * k, y + 12 + im.height), fill=(110, 116, 130) if q % 50 else (255, 255, 0))
		d.text((x, y), key, fill=(255, 255, 0))
		x += bw
		rowh = max(rowh, im.height + 12)
	cv.crop((0, 0, width, y + rowh + 4)).save(out)
	print(out, cv.size, y + rowh)


def main():
	cmd = sys.argv[1]
	if cmd == "label":
		do_label([q for q in sys.argv[2:] if len(q) == 1] or list(WARDENS), [q for q in sys.argv[2:] if len(q) > 1])
	elif cmd == "sheet":
		k = 4
		keys = []
		for q in sys.argv[4:]:
			if q.startswith("k="):
				k = int(q[2:])
			else:
				keys.append(q)
		sheet(sys.argv[2], sys.argv[3], keys, k)


if __name__ == "__main__":
	main()
