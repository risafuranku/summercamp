#!/usr/bin/env python3
"""New things for the wardens to wear (prompts_wardrobe.tsv), painted by ImageGen over the
real pictures of the warden they fit, and cut back onto their pixels.

    python tools/artgen/warden_new.py sheet head_cap        the reference sheets and what to ask for
    python tools/artgen/warden_new.py paint head_cap [N]    ImageGen paints them (Codex; sheet N only)
    python tools/artgen/warden_new.py cut head_cap          the painted sheets -> parts/new/head_cap/*.png
    python tools/artgen/warden_new.py look head_cap OUT     before and after, every frame, to look at
    python tools/artgen/warden_new.py all [head_cap ...]    all of it for everything in the list that is
                                                            not in parts/wardrobe.json yet, then the pack

A line of prompts_wardrobe.tsv is all a new part needs: which part, its id, the warden whose
pictures it is painted over (base: that warden's maps, seams and places on the others hold for
it too), its name (Czech in locale/cs.po through tools/i18n/fill.py), for a head who it is and
"she", for a top the hues of its cloth (what a jacket colour changes; 335-20 goes through red)
and what it looks like.

How it holds together:
  * a top is painted in every frame, trousers and boots in the ones where they hang free (the
    sitting, kneeling and lying are painted by the game in their shades); its outline stays the
    base's, the hands and what is in them stay the old pixels;
  * a head is painted once for each way it is turned (24 on a sheet) and those are put where
    the base's head is in every frame, so the face does not change from step to step.
Painted sheets are kept in tools/artgen/out/wardrobe/ (not in the repo), the cut frames in
parts/new/<part>_<id>/.
"""
import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import warden_parts as P  # noqa: E402
import warden_wardrobe as V  # noqa: E402
from warden_parts import BOOTS, HEAD, PANTS, TOP  # noqa: E402

HERE = P.HERE
LIST = os.path.join(P.PARTS, "wardrobe.json")
WANTED = os.path.join(HERE, "prompts_wardrobe.tsv")
NEW = os.path.join(P.PARTS, "new")
OUT = os.path.join(HERE, "out", "wardrobe")
CODEX = os.environ.get("CODEX", os.path.expandvars(r"%LOCALAPPDATA%\Programs\OpenAI\Codex\bin\codex.exe"))
PAINTED = os.path.expanduser("~/.codex/generated_images")
SHEET = (1536, 1024)
GROUND = (150, 186, 206)
PAD = V.PAD
## How many times its size a frame is shown, and the air round it (its own pixels).
SCALE = {"head": 6, "top": 4, "pants": 4, "boots": 4}
AIR = 2
HEAD_BOX = 42
HEADS = 24

ASK = """Use your built-in image generation tool (image_gen) exactly once, to EDIT the attached picture. No other tool or app, no shell command, no files copied or moved, nothing drawn with code; finish as soon as the picture exists.

The attached picture is a sprite sheet of a serious mid-1990s first-person game: small pixel-art cut-outs of one person, enlarged {scale} times, on a flat light blue-grey ground.
{shown}

Repaint ONLY this, the same thing in every cut-out:
{what}

Keep everything else exactly as it is:
- the sheet's size and layout: every cut-out stays at exactly the same place, the same size, the same pose, turned the same way; none added, none left out, nothing joined;
- {keep}
- the drawing: hard square pixels of the same size as in the picture, the same muted, dirty palette, light from the upper left, dark one-pixel outlines, no smoothing, no blur, no glow, no shadows on the ground;
- the flat ground of the same colour, with nothing on it: no frames, no numbers, no text.
Realistic proportions and a serious tone, not a cartoon."""
SHOWN = {
	"head": "They are the head and shoulders seen from the front, from the sides and from behind, upright, bent and lying.",
	"top": "They are the upper body alone, with the arms and what the hands hold, seen from all sides; the heads and the legs are left out on purpose. Do not add them.",
	"pants": "They are the legs alone, in trousers and boots, seen from all sides, standing, walking and running; the body is left out on purpose. Do not add it.",
	"boots": "They are the feet alone with the ends of the trousers, seen from all sides, standing, walking and running; the rest is left out on purpose. Do not add it.",
}
KEEP = {
	"head": "the clothes, the shoulders, the neck, the hands; the skin's own yellowish tone; how big the head is, where the eyes, the nose and the chin are and which way it looks;",
	"top": "the outline of every cut-out, how the arms and the folds lie, the hands and everything they hold;",
	"pants": "the outline of every leg, how the knees bend, the boots;",
	"boots": "where each foot stands and how big it is, the trousers above it;",
}


def wanted():
	"""The list: [{part, id, base, name, who, she, cloth, what}]."""
	out = []
	for line in open(WANTED, encoding="utf-8"):
		if line.strip() and not line.startswith("#"):
			out.append(dict(zip(("part", "id", "base", "name", "who", "she", "cloth", "what"), line.rstrip("\n").split("\t"))))
	return out


def find(name):
	return next(v for v in wanted() if "%s_%s" % (v["part"], v["id"]) == name)


# ── what is on the sheets ────────────────────────────────────────────────────

def heads(b):
	"""Which frames' heads are painted, and for every frame which of them it wears and how far
	from there: {frame: (painted frame, dx, dy)}."""
	keys = [k for k in b.keys if b.face[k].sum() > 30]
	n = HEAD_BOX + 6
	pic, at = {}, {}
	for k in keys:
		ys, xs = np.nonzero(b.face[k])
		at[k] = (int(round((xs.min() + xs.max()) / 2)) - n // 2, int(ys.min()) - 6)
		p = np.zeros((n, n, 4))
		y, x = ys - at[k][1], xs - at[k][0]
		ok = (y < n) & (x >= 0) & (x < n)
		p[y[ok], x[ok]] = b.img[k][ys[ok], xs[ok]]
		pic[k] = p

	def off(p, q):
		best = (1e9, 0, 0)
		for dy in range(-3, 4):
			for dx in range(-4, 5):
				r = np.roll(q, (dy, dx), (0, 1))
				u = (p[..., 3] > 0) | (r[..., 3] > 0)
				d = np.where((p[..., 3] > 0) != (r[..., 3] > 0), 90, np.abs(p[..., :3] - r[..., :3]).mean(-1))[u].mean()
				if d < best[0]:
					best = (d, dx, dy)
		return best
	D = {}
	for i in keys:
		for j in keys:
			if i == j or V.Wardrobe.behind(i) != V.Wardrobe.behind(j):
				D[i, j] = (0 if i == j else 1e9, 0, 0)
				continue
			d, dx, dy = off(pic[i], pic[j])
			D[i, j] = (d + 8 * abs(way(i) - way(j)), dx, dy)
	# The fewest that everybody is near to; the standing ones first.
	far = lambda i, j: D[i, j][0]
	for near in range(14, 90):
		picked = ["stand/%d/0" % v for v in range(5)]
		left = {k for k in keys if min(far(k, s) for s in picked) >= near}
		while left and len(picked) <= HEADS:
			s = max(keys, key=lambda s: sum(far(k, s) < near for k in left))
			picked.append(s)
			left = {k for k in left if far(k, s) >= near}
		if len(picked) <= HEADS:
			break
	src = {}
	for k in keys:
		s = min(picked, key=lambda s: far(k, s))
		_d, dx, dy = D[k, s]
		src[k] = (s, at[k][0] - at[s][0] + dx, at[k][1] - at[s][1] + dy)
	return picked, src


def way(k):
	"""Which way a frame looks: 0 to you, 1 half aside, 2 aside, 3 half away, 4 away."""
	if "/" in k:
		return int(k.split("/")[1])
	return 4 if V.Wardrobe.behind(k) else 2 * V.Wardrobe.sideways(k)


def shown(b, part, k):
	"""(what of the frame is on the sheet, what of it is repainted), without specks."""
	see, new = _shown(b, part, k)
	labs, n = ndimage.label(see, V.EIGHT)
	size = ndimage.sum(see, labs, range(1, n + 1))
	see = np.isin(labs, 1 + np.nonzero(np.atleast_1d(size) >= 12)[0]) if n else see
	return see, new & see


def _shown(b, part, k):
	lab, solid = b.lab[k], b.img[k][..., 3] > 127
	if part == "head":
		# With the collar it stands in, no more (what the hands hold runs into the next one).
		face = b.face[k]
		return solid & ndimage.binary_dilation(face, V.EIGHT, iterations=6), face
	if part == "top":
		# The garment and the hands; the end of a fishing rod and a bucket on the ground are
		# not on the sheet and stay the old pixels.
		see = solid & ((lab == TOP) | b.neck[k] | ((lab == HEAD) & ~b.face[k]))
		ys, xs = np.nonzero(b.cloth[k])
		if len(ys):
			near = np.zeros(see.shape, bool)
			near[max(0, ys.min() - 9):ys.max() + 10, max(0, xs.min() - 9):xs.max() + 10] = True
			see &= near
		return see, see & (lab == TOP)
	if part == "pants":
		return solid & np.isin(lab, (PANTS, BOOTS)), lab == PANTS
	boots = lab == BOOTS
	return solid & (boots | ((lab == PANTS) & ndimage.binary_dilation(boots, V.EIGHT, iterations=9))), boots


def layout(v):
	"""[{sheet, key, box: [x, y, w, h] in the frame, at: [x, y] on the sheet}] and the heads' places."""
	b, part = V.Wardrobe().b[v["base"]], v["part"]
	k_ = SCALE[part]
	src = None
	if part == "head":
		keys, src = heads(b)
	else:
		keys = [k for k in b.keys if part == "top" or V.anim_of(k) in V.FREE]
	cells = []
	for k in keys:
		see, _ = shown(b, part, k)
		if not see.any():
			continue
		if part == "head":
			ys, xs = np.nonzero(b.face[k])
			box = [int(round((xs.min() + xs.max()) / 2)) - HEAD_BOX // 2, int(round((ys.min() + ys.max()) / 2)) - HEAD_BOX // 2, HEAD_BOX, HEAD_BOX]
		else:
			ys, xs = np.nonzero(see)
			box = [int(xs.min()) - AIR, int(ys.min()) - AIR, int(xs.max() - xs.min()) + 1 + 2 * AIR, int(ys.max() - ys.min()) + 1 + 2 * AIR]
		cells.append({"key": k, "box": box})
	# On shelves, the tall ones first; the steps of a walk and a run on the first sheets
	# together, so that they come out alike.
	if part != "head":
		cells.sort(key=lambda c: (V.anim_of(c["key"]) not in ("walk", "run", "stand"), -c["box"][3]))
	shelves = []
	for c in cells:
		w, h = c["box"][2] * k_, c["box"][3] * k_
		fits = [q for q in shelves if q["h"] >= h and q["x"] + w <= SHEET[0]]
		if not fits:
			for sheet in range(100):
				y = sum(q["h"] for q in shelves if q["sheet"] == sheet)
				if y + h <= SHEET[1]:
					break
			fits = [{"sheet": sheet, "y": y, "h": h, "x": 0}]
			shelves += fits
		q = min(fits, key=lambda q: q["h"] - h)
		c["sheet"], c["at"] = q["sheet"], [q["x"], q["y"]]
		q["x"] += w
	return b, cells, src


def cell_of(b, part, c):
	"""(RGBA, what is repainted) of one cell, in its own pixels."""
	see, new = shown(b, part, c["key"])
	return crop(np.where(see[..., None], b.img[c["key"]], 0), c["box"]), crop(new, c["box"])


def crop(a, box):
	"""That box of a frame, empty where it goes past it."""
	x, y, w, h = box
	pad = 64
	return np.pad(a, ((pad, pad), (pad, pad)) + ((0, 0),) * (a.ndim - 2))[y + pad:y + pad + h, x + pad:x + pad + w]


def sheet(v):
	name = "%s_%s" % (v["part"], v["id"])
	b, cells, src = layout(v)
	d = os.path.join(OUT, name)
	os.makedirs(d, exist_ok=True)
	k_ = SCALE[v["part"]]
	n = max(c["sheet"] for c in cells) + 1
	for i in range(n):
		pic = Image.new("RGB", SHEET, GROUND)
		for c in cells:
			if c["sheet"] == i:
				a, _ = cell_of(b, v["part"], c)
				im = Image.fromarray(a).resize((a.shape[1] * k_, a.shape[0] * k_), 0)
				pic.paste(im, tuple(c["at"]), im)
		pic.save(os.path.join(d, "ref_%d.png" % i))
		with open(os.path.join(d, "ask_%d.txt" % i), "w", encoding="utf-8", newline="\n") as f:
			f.write(ASK.format(scale=k_, shown=SHOWN[v["part"]], what=v["what"], keep=KEEP[v["part"]]))
	json.dump({"cells": cells, "src": src}, open(os.path.join(d, "cells.json"), "w"))
	print(name, "%d cut-outs on %d sheets" % (len(cells), n), d)
	return n


# ── painting ─────────────────────────────────────────────────────────────────

def paint(name, only=None):
	d = os.path.join(OUT, name)
	n = 1 + max(c["sheet"] for c in json.load(open(os.path.join(d, "cells.json")))["cells"])
	for i in range(n):
		to = os.path.join(d, "painted_%d.png" % i)
		if (only is not None and i != only) or (only is None and os.path.exists(to)):
			continue
		log = os.path.join(d, "codex_%d.log" % i)
		with open(os.path.join(d, "ask_%d.txt" % i), encoding="utf-8") as ask, open(log, "w", encoding="utf-8") as f:
			subprocess.run([CODEX, "exec", "-m", "gpt-5.6-luna", "-c", "model_reasoning_effort=low", "-s", "read-only", "--skip-git-repo-check",
				"-i", os.path.join(d, "ref_%d.png" % i), "-"], stdin=ask, stdout=f, stderr=subprocess.STDOUT, timeout=900, cwd=d)
		# Its own folder, by the session's number in its log: others paint at the same time.
		text = open(log, encoding="utf-8", errors="replace").read()
		sid = next((l.split("session id:")[1].strip() for l in text.splitlines() if "session id:" in l), "")
		folder = os.path.join(PAINTED, sid)
		made = sorted((os.path.join(folder, f) for f in os.listdir(folder)), key=os.path.getmtime) if sid and os.path.isdir(folder) else []
		if not made:
			# (On a free ChatGPT plan Codex has no image_gen at all: 22. 12. 2026.)
			said = [l for l in text.splitlines() if l.strip()][-1:] or [""]
			print("%s sheet %d: nothing painted (%s), see %s" % (name, i, said[0][:160], log))
			return False
		Image.open(made[-1]).convert("RGB").save(to)
		print("%s sheet %d painted" % (name, i))
	return True


# ── back onto the pixels ─────────────────────────────────────────────────────

def ground_of(pic):
	"""The painted ground's own colour (it comes back a shade off)."""
	near = np.abs(pic.astype(int) - np.array(GROUND)).sum(-1) < 60
	return np.median(pic[near], axis=0) if near.any() else np.array(GROUND, float)


def register(pic, bg, ref, at, k_):
	"""Where the cut-out came back: (dx, dy) in the sheet's pixels, by its outline."""
	h, w = ref.shape[0] * k_, ref.shape[1] * k_
	want = np.kron(ref[..., 3] > 0, np.ones((k_, k_), bool))
	m = 14
	big = np.full((h + 2 * m, w + 2 * m), False)
	y0, x0 = max(0, at[1] - m), max(0, at[0] - m)
	part = pic[y0:at[1] + h + m, x0:at[0] + w + m]
	on = np.abs(part.astype(int) - bg).max(-1) > 34
	big[y0 - at[1] + m:y0 - at[1] + m + on.shape[0], x0 - at[0] + m:x0 - at[0] + m + on.shape[1]] = on
	best = (-1, 0, 0)
	for step, span in ((3, 12), (1, 3)):
		cy, cx = (0, 0) if step == 3 else best[1:]
		for dy in range(cy - span, cy + span + 1, step):
			for dx in range(cx - span, cx + span + 1, step):
				if abs(dy) > m or abs(dx) > m:
					continue
				g = big[m + dy:m + dy + h, m + dx:m + dx + w]
				s = (g & want).sum() / max(1, (g | want).sum()) - (abs(dx) + abs(dy)) * 0.0004
				if s > best[0]:
					best = (s, dy, dx)
	return best[2], best[1], best[0]


def sample(pic, bg, at, off, shape, k_):
	"""The painted cut-out in the frame's own pixels: (rgb, how much of each is not ground)."""
	h, w = shape
	x0, y0 = at[0] + off[0], at[1] + off[1]
	pad = 32
	big = np.pad(pic, ((pad, pad), (pad, pad), (0, 0)), mode="edge")[y0 + pad:y0 + pad + h * k_, x0 + pad:x0 + pad + w * k_].astype(float)
	on = np.abs(big - bg).max(-1) > 34
	blocks = big.reshape(h, k_, w, k_, 3).transpose(0, 2, 1, 3, 4).reshape(h, w, k_ * k_, 3)
	ob = on.reshape(h, k_, w, k_).transpose(0, 2, 1, 3).reshape(h, w, k_ * k_)
	# The middle of each pixel counts, its rim (smeared into the next one) hardly.
	c = np.minimum(np.arange(k_), k_ - 1 - np.arange(k_))
	wt = np.minimum.outer(c, c).reshape(-1) + 0.15
	ww = wt * ob
	rgb = (blocks * ww[..., None]).sum(2) / np.maximum(ww.sum(2), 1e-6)[..., None]
	return rgb, (ob * wt).sum(2) / wt.sum()


def cut(v):
	name, part = "%s_%s" % (v["part"], v["id"]), v["part"]
	d, to = os.path.join(OUT, name), os.path.join(NEW, name)
	os.makedirs(to, exist_ok=True)
	info = json.load(open(os.path.join(d, "cells.json")))
	b = V.Wardrobe().b[v["base"]]
	k_ = SCALE[part]
	pics, done, low = {}, {}, []
	for c in info["cells"]:
		if c["sheet"] not in pics:
			p = os.path.join(d, "painted_%d.png" % c["sheet"])
			if not os.path.exists(p):
				pics[c["sheet"]] = None
			else:
				im = Image.open(p).convert("RGB")
				pic = np.array(im.resize(SHEET, Image.LANCZOS) if im.size != SHEET else im)
				pics[c["sheet"]] = (pic, ground_of(pic))
		if pics[c["sheet"]] is None:
			continue
		pic, bg = pics[c["sheet"]]
		ref, new = cell_of(b, part, c)
		dx, dy, fit = register(pic, bg, ref, c["at"], k_)
		if fit < 0.8:
			low.append((round(fit, 2), c["key"], dx, dy))
		rgb, on = sample(pic, bg, c["at"], (dx, dy), ref.shape[:2], k_)
		if part == "head":
			got = cut_head(ref, new, rgb, on)
		else:
			got = cut_cloth(ref, new, rgb, on, crop(b.cloth[c["key"]], c["box"]) if part == "top" else new)
		done[c["key"]] = got, c["box"]
	for k in b.keys:
		H, W = b.lab[k].shape
		out = np.zeros((H + 2 * PAD, W + 2 * PAD, 4), np.uint8)
		s, dx, dy = info["src"].get(k, (k, 0, 0)) if part == "head" else (k, 0, 0)
		if s not in done:
			continue
		a, box = done[s]
		ys, xs = np.nonzero(a[..., 3])
		yy, xx = ys + box[1] + dy + PAD, xs + box[0] + dx + PAD
		ok = (yy >= 0) & (yy < out.shape[0]) & (xx >= 0) & (xx < out.shape[1])
		out[yy[ok], xx[ok]] = a[ys[ok], xs[ok]]
		Image.fromarray(out).save(os.path.join(to, k.replace("/", "_") + ".png"), optimize=True)
	print(name, "%d cut-outs back in %d frames" % (len(done), len(os.listdir(to))), "; badly placed:" if low else "", sorted(low)[:12] or "")


def cut_cloth(ref, new, rgb, on, cloth):
	"""The repainted cloth inside the old outline, its edge as dark as it was. The hands are the
	old pixels, and so is what is not `cloth` (what the hands hold, a strap, the shirt) where it
	came back much as it was."""
	old = ref[..., :3].astype(float)
	solid = ref[..., 3] > 0
	good = (on > 0.6) & solid
	if not good.any():
		return np.where(new[..., None], ref, 0)
	_d, (iy, ix) = ndimage.distance_transform_edt(~good, return_indices=True)
	col = rgb[iy, ix]
	rim = solid & ~ndimage.binary_erosion(np.pad(solid, 1), V.CROSS)[1:-1, 1:-1]
	l, was = V.lum(col), V.lum(old)
	dark = rim & (l > was + 10)
	col = np.where(dark[..., None], col * ((was + 10) / np.maximum(l, 1))[..., None], col)
	rest = solid & ~cloth
	off = ndimage.uniform_filter(np.abs(col - old).max(-1) * rest, 5) / np.maximum(ndimage.uniform_filter(rest.astype(float), 5), 1e-6)
	keep = P.skin_of(ref) | (rest & (off < 22))
	keep |= ndimage.binary_dilation(P.skin_of(ref), V.CROSS) & (was < 60)
	out = np.where(keep[..., None], old, col)
	res = np.dstack([np.clip(np.round(out), 0, 255), np.where(new & solid, 255, 0)]).astype(np.uint8)
	res[res[..., 3] == 0] = 0
	return res


def cut_head(ref, face, rgb, on):
	"""The painted head: where the old one was, what stands out past it (a brim, loose hair),
	and what of it hangs over the collar (a beard)."""
	old = ref[..., :3].astype(float)
	solid = ref[..., 3] > 0
	body = solid & ~face
	have = on > 0.5
	near = ndimage.binary_dilation(face, V.EIGHT, iterations=9)
	head = have & face
	# Past the old outline: not the body's own edge come back a pixel off.
	out = have & ~solid & near
	core = ndimage.binary_opening(out | head, V.CROSS) & out
	head |= core
	other = np.abs(rgb - old).max(-1) > 40
	over = have & body & other & ndimage.binary_dilation(face, V.EIGHT, iterations=6)
	over = ndimage.binary_opening(over | head, V.EIGHT) & over
	head |= over
	labs, n = ndimage.label(head, V.CROSS)
	if n > 1:
		size = ndimage.sum(head, labs, range(1, n + 1))
		head = labs == 1 + int(np.argmax(size))
	head = ndimage.binary_fill_holes(head) & have
	return np.dstack([np.clip(np.round(rgb), 0, 255), np.where(head, 255, 0)]).astype(np.uint8) * head[..., None]


def look(name, out, k=3):
	"""Every frame before and after, side by side."""
	import warden_pack as K
	W, _want = K.build(name)
	v = find(name)
	n = 0 if v["part"] == "head" else 1
	cv = Image.new("RGB", (1800, 12000), (84, 92, 108))
	d = ImageDraw.Draw(cv)
	x = y = row = 0
	for key in W.keys:
		base = [v["base"]] * 4
		worn = list(base)
		worn[("head", "top", "pants", "boots").index(v["part"])] = name
		pair = [W.compose(q, key) for q in (base, worn)]
		w = sum(p.shape[1] for p in pair) * k
		if x + w > cv.width:
			x, y, row = 0, y + row + 4, 0
		d.text((x, y), key, fill=(255, 255, 0))
		for p in pair:
			im = Image.fromarray(p).resize((p.shape[1] * k, p.shape[0] * k), 0)
			cv.paste(im, (x, y + 11), im)
			x += im.width
			row = max(row, im.height + 11)
	cv.crop((0, 0, cv.width, y + row + 4)).save(out)
	print(out, y + row, n)


def enter(v):
	"""Its line in the list of what there is (at the end: the numbers are in saves)."""
	text = open(LIST, encoding="utf-8").read()
	have = json.loads(text)
	if any(q["id"] == v["id"] for q in have[v["part"]]):
		return
	rec = {k: v[k] for k in ("id", "base", "name", "who", "cloth") if v.get(k)}
	if v.get("she"):
		rec["she"] = True
	have[v["part"]].append(rec)
	rows = ['\t"%s": [\n%s\n\t]' % (p, ",\n".join("\t\t" + json.dumps(q, ensure_ascii=False) for q in have[p])) for p in ("head", "top", "pants", "boots")]
	with open(LIST, "w", encoding="utf-8", newline="\n") as f:
		f.write("{\n" + ",\n".join(rows) + "\n}\n")


def everything(names):
	have = json.load(open(LIST, encoding="utf-8"))
	made = []
	for v in wanted():
		name = "%s_%s" % (v["part"], v["id"])
		if (names and name not in names) or any(q["id"] == v["id"] for q in have[v["part"]]):
			continue
		sheet(v)
		if not paint(name):
			break
		cut(v)
		enter(v)
		look(name, os.path.join(OUT, name, "look.png"))
		made.append(name)
	if made:
		import warden_pack
		warden_pack.pack()
	print("new in the wardrobe:", ", ".join(made) or "nothing")


def main():
	a = sys.argv[1:]
	if not a or a[0] not in ("sheet", "paint", "cut", "look", "enter", "all"):
		print(__doc__)
	elif a[0] == "all":
		everything(a[1:])
	elif a[0] == "paint":
		paint(a[1], int(a[2]) if len(a) > 2 else None)
	elif a[0] == "look":
		look(a[1], a[2])
	else:
		{"sheet": sheet, "cut": cut, "enter": enter}[a[0]](find(a[1]))


if __name__ == "__main__":
	sys.stdout.reconfigure(encoding="utf-8", errors="replace")
	main()
