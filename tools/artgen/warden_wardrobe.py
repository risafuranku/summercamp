#!/usr/bin/env python3
"""The wardens' wardrobe: from the pictures and their label maps (warden_parts.py) to the
pieces the game lays over one another (scripts/coop/looks/): heads, tops, trousers, boots.

    python tools/artgen/warden_wardrobe.py pack                  everything the game reads
    python tools/artgen/warden_wardrobe.py mix OUT.png LOOK... [keys=stand,walk/*] [k=3]
                                                                 looks put together as the game does it

A LOOK is four letters: the head, the top, the trousers and the boots of (abcd is Pepa's
head, Ondra's top, Jana's trousers, Bara's boots). A new part (parts/new/) is `dress`ed on
its base and goes by its own name.

How a look is put together (the game does the same, looks/look_composer.gd):
  * the TOP's picture says how the body stands: its size, its arms, what is in the hands;
  * on their feet (STANDING) the legs are the TROUSERS' own picture of that pose, finished
    where the jacket hid them; sitting, kneeling and lying they are the top's own legs
    painted with the trousers' shades (light and dark stay where they were);
  * the BOOTS are the nearest of that pair's own pictures of a foot, or painted the same way;
  * the HEAD is that head's picture of the pose, moved to where the top has its own.
"""
import copy
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import warden_parts as P  # noqa: E402
from warden_parts import BOOTS, HEAD, PANTS, TOP  # noqa: E402

EIGHT = np.ones((3, 3), bool)
CROSS = ndimage.generate_binary_structure(2, 1)

## Whose legs hang free under the jacket: another pair can stand in their place.
FREE = ("stand", "idle", "walk", "run", "fix", "sweep", "bottle", "cigar", "drink", "smoke", "light",
	"cook", "pour", "tap", "till", "wash", "fish", "bat", "kick")
## The parka's tails hang over the rear thigh of a runner: under a short jacket there is no
## more of it than that.
HIDDEN = {("d", "run/1"), ("d", "run/3")}
## Whose own picture has the trousers or the boots behind what is in the hands: the legs come
## from the same side of another standing pose.
LEGS_FROM = {"sweep": "fix/0/0", "sweep/0/0": "fix/0/0", "sweep/1/0": "fix/1/0", "sweep/2/0": "fix/2/0",
	"sweep/3/0": "fix/3/0", "sweep/4/0": "fix/4/0"}
## The poses' pictures that are a frame of the set: kept once.
SAME = {"bag": "bag/0/0", "fix": "fix/0/0", "sit": "sit/0/0", "sweep": "sweep/0/0", "stand": "stand/0/0"}
## Where the neck does not show, or the head hangs so that it is not under it.
NO_NECK = ("bed", "bedfoot", "crawl_back", "crawl_front", "crawl_side", "prone", "bag", "saw")
## Seen from behind: under the hair there is the hood, not the neck.
BEHIND = ("climb", "desk", "write_back", "crawl_back")
## Heads that are turned another way in a pose than the others' are: another picture of them.
HEAD_FROM = {("b", "bag/3/0"): "bag/2/0"}
## The nape under short hair, from its middle out: skin in the hair's shade.
NAPE = ((142, 98, 46, 255), (136, 92, 42, 255), (112, 74, 32, 255), (78, 50, 22, 255), (34, 22, 12, 255))
## From the top of the head to the chin on the standing picture, by the base's letter.
CHIN = {"a": 21, "b": 22, "c": 20, "d": 20}
## How much of a boot shows on its owner standing (from the ground to the trousers).
SHADES = 64
## How high the head is walking and running (pixels of the picture).
HEADS_AT = {"walk": 124, "run": 121}
## A new part's picture (parts/new/, warden_new.py) is the base's frame with this much air on
## every side: a brim or loose hair goes past it.
PAD = 12


def anim_of(key):
	return key.split("/")[0]


def lum(rgb):
	return rgb[..., 0] * 0.35 + rgb[..., 1] * 0.5 + rgb[..., 2] * 0.15


def grow_in(seed, region, steps):
	"""How many steps each pixel of `region` is from `seed`, going only through `region`
	(0 in the seed, `steps` + 1 where it does not get)."""
	d = np.full(seed.shape, steps + 1, np.int16)
	d[seed] = 0
	cur = seed.copy()
	for i in range(1, steps + 1):
		new = ndimage.binary_dilation(cur, EIGHT if i % 3 == 0 else CROSS) & region & ~cur
		if not new.any():
			break
		d[new] = i
		cur |= new
	return d


class Base:
	"""One drawn warden: every picture, its labels, and what the parts need from them."""

	def __init__(self, letter):
		self.w = letter
		## A head's pictures with air round them (dress()), and the hues of a new top's cloth.
		self.pad, self.hue = 0, None
		fr = P.frames(letter)
		self.img, self.lab = {}, {}
		later = {}
		for k, a in fr.items():
			if k in SAME:
				# (Bara's were redrawn for the set a row shorter: from the front the picture
				# everybody knows is the law.)
				if fr[k].shape != fr[SAME[k]].shape:
					later[SAME[k]] = (a.copy(), P.labels(letter, k).copy())
				continue
			self.img[k] = a.copy()
			self.lab[k] = P.labels(letter, k).copy()
		for k, (a, lab) in later.items():
			self.img[k], self.lab[k] = a, lab
		self.keys = list(self.img)
		for k in self.keys:
			self._outline(k)
			self._edges(k)
		self.cloth = {k: self._cloth(k) for k in self.keys}
		self.even_out()
		self.boot_h = self._boot_height()
		self.quant = {c: self._quant(c) for c in (PANTS, BOOTS)}
		self.ramp = {c: self._ramp(c) for c in (PANTS, BOOTS)}
		self.neck = {k: self._neck(k) for k in self.keys}
		self.face = {k: self._face(k) for k in self.keys}

	def _outline(self, k):
		"""The dark line along a raised thigh is the trousers', not the top's: thin, with
		trousers under it and nothing over it."""
		lab = self.lab[k]
		top = lab == TOP
		line = top & ~ndimage.binary_dilation(ndimage.binary_opening(top, EIGHT), EIGHT)
		labs, n = ndimage.label(line, EIGHT)
		for i in range(1, n + 1):
			m = labs == i
			ys, xs = np.nonzero(m)
			low = np.minimum(ys + 1, lab.shape[0] - 1)
			if (lab[low, xs] == PANTS).sum() + (m[low, xs]).sum() * 0.5 >= 0.7 * len(ys) and (lab[np.maximum(ys - 1, 0), xs] == 0).sum() >= 0.5 * len(ys):
				lab[m] = PANTS

	def _edges(self, k):
		"""The edges as they were cut out: the trousers' side a step in and out every pixel
		or two is made even, and the purple the old palette had for the darkest shades (it
		glows on anything light) takes the colour of the cloth it lies on, as dark as it was."""
		a, lab = self.img[k], self.lab[k]
		solid = a[..., 3] > 0
		for line in (np.ones((3, 1), bool), np.ones((1, 3), bool)):
			out = (lab == PANTS) & solid & ~ndimage.binary_opening(np.pad(solid, 2), line)[2:-2, 2:-2]
			a[out] = 0
			lab[out] = 0
			solid &= ~out
			shut = ndimage.binary_closing(np.pad(solid, 2), line)[2:-2, 2:-2] & ~solid
			# (Between the trousers' own pixels, not between two legs or a leg and a hand.)
			legs = lab == PANTS
			for y, x in zip(*np.nonzero(shut)):
				dy, dx = line.shape[0] // 2, line.shape[1] // 2
				if y - dy < 0 or x - dx < 0 or y + dy >= lab.shape[0] or x + dx >= lab.shape[1]:
					continue
				beside = legs[max(0, y - dx):y + dx + 1, max(0, x - dy):x + dy + 1].sum()
				if legs[y - dy, x - dx] and legs[y + dy, x + dx] and beside == 1:
					a[y, x] = np.minimum(a[y - dy, x - dx], a[y + dy, x + dx])
					lab[y, x] = PANTS
					solid[y, x] = True
		rgb = a[..., :3].astype(float)
		r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
		light = lum(rgb)
		purple = solid & (b > g + 4) & (r >= g - 1) & (b >= r - 6) & (light < 60)
		for c in range(1, 6):
			mine = (lab == c) & solid
			bad = mine & purple
			good = mine & ~purple & (light > 8)
			if not bad.any() or good.sum() < 20:
				continue
			for size in (3, 5, 9, 21):
				if not bad.any():
					break
				n = ndimage.uniform_filter(good.astype(float), size)
				near = np.stack([ndimage.uniform_filter(rgb[..., i] * good, size) for i in range(3)], -1)
				ok = bad & (n > 1e-6)
				col = near[ok] / n[ok][:, None]
				col *= (light[ok] / np.maximum(lum(col), 1.0))[:, None]
				a[ok, :3] = np.clip(np.round(col), 0, 255).astype(np.uint8)
				bad &= ~ok

	def px(self, c, keys=None):
		keys = keys or self.keys
		return np.concatenate([self.img[k][self.lab[k] == c][:, :3] for k in keys])

	# The moving pictures were drawn later than the standing one and came out browner, with
	# redder edges: each part's colour at each lightness goes to what it is standing.
	def even_out(self):
		law = ["stand/0/0", "fix/0/0", "sit/0/0", "fix/2/0", "fix/4/0"]
		groups = {}
		for k in self.keys:
			groups.setdefault(k if "/" not in k else anim_of(k), []).append(k)
		hero = {c: self._tone(self._cls(c, law[:1] + law[2:3] + ["row", "cook", "bat"])) for c in range(5)}
		for g, ks in groups.items():
			if g == "stand":
				continue
			for c in range(5):
				px = self._cls(c, ks)
				if len(px) < 60:
					continue
				own = self._tone(px)
				d = np.clip(hero[c] - own, -26, 26)
				for k in ks:
					m = self._mask(c, k)
					if not m.any():
						continue
					v = self.img[k][m][:, :3].astype(float)
					l = lum(v)
					i = np.clip(l / 255 * 31, 0, 31)
					lo = np.floor(i).astype(int)
					f = (i - lo)[:, None]
					sh = d[lo] * (1 - f) + d[np.minimum(lo + 1, 31)] * f
					out = v + sh * 0.85
					out += (l - lum(out))[:, None]
					self.img[k][m, :3] = np.clip(np.round(out), 0, 255).astype(np.uint8)

	def _mask(self, c, k):
		"""0 the skin, else the part without it (3 trousers, 4 boots; 1 hair, 2 the top's cloth)."""
		a, lab = self.img[k], self.lab[k]
		h, s, v = P.hsv(a)
		skin = (a[..., 3] > 127) & (h > 28) & (h < 44) & (s > 0.45) & (v > 0.36) & (lab <= TOP)
		if c == 0:
			return skin
		if c == TOP:
			return self.cloth[k]
		return (lab == c) & ~skin

	def _cls(self, c, keys):
		return np.concatenate([self.img[k][self._mask(c, k)][:, :3] for k in keys if k in self.img])

	@staticmethod
	def _tone(px):
		"""The chroma (rgb less its lightness) by lightness, in 32 steps, filled in and smoothed."""
		px = px.astype(float)
		l = lum(px)
		ch = px - l[:, None]
		i = np.clip((l / 255 * 31).round().astype(int), 0, 31)
		n = np.bincount(i, minlength=32).astype(float)
		out = np.stack([np.bincount(i, ch[:, q], minlength=32) for q in range(3)], 1)
		w = ndimage.gaussian_filter1d(n, 1.2)[:, None]
		out = ndimage.gaussian_filter1d(out, 1.2, axis=0) / np.maximum(w, 1e-6)
		good = np.nonzero(w[:, 0] > 2)[0]
		for q in range(32):
			if w[q, 0] <= 2 and len(good):
				out[q] = out[good[np.argmin(abs(good - q))]]
		return out

	def _cloth(self, k):
		"""The jacket's own cloth (what a jacket colour changes): its hues and the folds in it,
		without the hood's lining, the shirt, the straps and bags, and what is in the hands."""
		a, lab = self.img[k], self.lab[k]
		h, s, v = P.hsv(a)
		top = lab == TOP
		if self.hue:
			lo, hi = self.hue
			m = top & ((h >= lo) & (h <= hi) if lo < hi else (h >= lo) | (h <= hi)) & (s > 0.2) & (v > 0.09)
			fold = top & (v < 0.2)
		elif self.w == "b":
			m = top & ((h > 338) | (h < 12)) & (s > 0.42) & (v > 0.13)
			fold = top & (v < 0.3) & ((s < 0.2) | (h > 330) | (h < 26))
		else:
			m = top & (((h > 43) & (v < 0.32) & (s > 0.42)) | ((h > 57) & (s > 0.14))) & (h < 165) & (v > 0.07)
			fold = top & (v < 0.21)
		seed = m.copy()
		for _i in range(5):
			n = ndimage.convolve(m.astype(int), EIGHT.astype(int), mode="constant") - m
			m = m | (top & ~m & (n >= 6)) | (fold & ~m & (n >= 3))
		# What the cloth closes round is a fold or mud on it, unless it is big (a badge, a bag).
		hole = ndimage.binary_fill_holes(m) & top & ~m
		labs, cnt = ndimage.label(hole, CROSS)
		for i in range(1, cnt + 1):
			q = labs == i
			if q.sum() <= 9:
				m[q] = True
		labs, cnt = ndimage.label(m, EIGHT)
		for i in range(1, cnt + 1):
			q = labs == i
			if q.sum() < 14 or (seed & q).sum() < 0.3 * q.sum():
				m[q] = False
		return m

	def _boot_height(self):
		o = []
		for v in range(5):
			lab = self.lab["stand/%d/0" % v]
			ys = np.nonzero(lab == BOOTS)[0]
			o.append(lab.shape[0] - np.percentile(ys, 4))
		return int(round(np.median(o)))

	def _quant(self, c):
		"""lightness (0..255) -> where it is among this part's pixels (0..1)."""
		l = np.sort(lum(self.px(c).astype(float)))
		return np.searchsorted(l, np.arange(256), side="right") / len(l)

	def _ramp(self, c):
		"""The part's shades from the darkest to the lightest, without the mud on it."""
		px = self.px(c, [k for k in self.keys if anim_of(k) in ("stand", "fix", "idle", "sit")]).astype(float)
		px = px[np.argsort(lum(px))]
		ch = px - lum(px)[:, None]
		n = len(px)
		mid = np.array([np.median(ch[max(0, i - n // 20):i + n // 20 + 1], axis=0) for i in range(0, n, max(1, n // 200))])
		if c == PANTS:
			main = np.median(ch[n // 4:], axis=0)
			mid = np.where((np.linalg.norm(mid - main, axis=1) > 14)[:, None], main * 0.6, mid)
		mid = mid[np.minimum(np.arange(n) // max(1, n // 200), len(mid) - 1)]
		keep = np.linalg.norm(ch - mid, axis=1) < 16
		o = px[keep]
		out = np.array([np.median(o[int(i * len(o) / SHADES):max(int((i + 1) * len(o) / SHADES), int(i * len(o) / SHADES) + 1)], axis=0) for i in range(SHADES)])
		return ndimage.gaussian_filter1d(out, 0.8, axis=0).round().astype(np.uint8)

	def shade(self, k):
		"""Each leg pixel's place in its part's shades (0..SHADES-1)."""
		a, lab = self.img[k], self.lab[k]
		l = np.clip(lum(a[..., :3].astype(float)), 0, 255).astype(int)
		out = np.zeros(lab.shape, np.uint8)
		for c in (PANTS, BOOTS):
			m = lab == c
			out[m] = np.clip(self.quant[c][l[m]] * SHADES, 0, SHADES - 1).astype(np.uint8)
		return out

	def field(self, k):
		"""How far up the leg from where the boots end: over 0 trousers, 0 and under boots."""
		lab = self.lab[k]
		legs = (lab == PANTS) | (lab == BOOTS)
		up = grow_in(lab == BOOTS, legs, 60)
		dn = grow_in(lab == PANTS, legs, 60)
		f = np.where(lab == PANTS, up, 1 - dn)
		return np.where(legs, f, 99).astype(np.int16)

	def _neck(self, k):
		lab, a = self.lab[k], self.img[k]
		m = np.zeros(lab.shape, bool)
		if anim_of(k) in NO_NECK or not (lab == HEAD).any():
			return m
		if self.w in "cd" and k == "crouch":
			return m
		ys = np.nonzero(lab == HEAD)[0]
		h, s, v = P.hsv(a)
		face = (lab == HEAD) & (h > 14) & (h < 46) & (s > 0.4)
		if self.w == "c":
			face &= (v > 0.3) | (h > 26)
		low = np.arange(lab.shape[0])[:, None] > ys.min() + CHIN[self.w]
		m = face & low
		if not m.any():
			return m
		if self.w != "c":
			m |= (lab == HEAD) & low & ndimage.binary_dilation(m, CROSS) & (v < 0.25) & (s > 0.35)
		# The neck itself, not a lock of hair beside it.
		labs, n = ndimage.label(m, CROSS)
		skin = m & (v > 0.4)
		got = ndimage.sum(skin, labs, range(1, n + 1))
		return labs == 1 + int(np.argmax(got)) if got.max() >= 3 else np.zeros(m.shape, bool)


	def _face(self, k):
		"""The head without the neck, and without what else the map gave it: specks of the
		hood round it and a hand at the hair."""
		lab, a = self.lab[k], self.img[k]
		m = (lab == HEAD) & ~self.neck[k]
		if not m.any():
			return m
		h, s, v = P.hsv(a)
		inner = ndimage.binary_erosion(m, EIGHT, iterations=3)
		if self.w == "b":
			m &= ~(((h > 340) | (h < 12)) & (s > 0.62) & ~inner)
		else:
			m &= ~((h > 46) & (h < 170) & (s > 0.3) & (v > 0.1) & ~inner)
		skin = P.skin_of(a) & m
		ys, xs = np.nonzero(m)
		if skin.sum() > 40 and anim_of(k) not in NO_NECK and not self.w == "c":
			cx = np.median(np.nonzero(skin)[1])
			far = abs(np.arange(lab.shape[1])[None, :] - cx) > 14
			m &= ~far
		if self.w in "ac" and anim_of(k) not in NO_NECK:
			cx = np.median(np.nonzero(skin)[1]) if skin.sum() > 25 else xs.mean()
			yy, xx = np.mgrid[0:lab.shape[0], 0:lab.shape[1]]
			lining = (h > 20) & (h < 47) & (s < 0.63) & (v > 0.27) & (abs(xx - cx) > 6) & (yy > ys.min() + 13) & ~inner
			if Wardrobe.behind(k):
				lining = (h > 20) & (h < 47) & (s < 0.66) & (v > 0.24) & (yy > ys.min() + 6)
			m &= ~lining
		if k == "idle/0/2":
			# A hand at the hair: the head is what is broad.
			m &= ndimage.binary_dilation(ndimage.binary_erosion(m, EIGHT, iterations=2), EIGHT, iterations=3)
		if self.w == "a" and k == "sweep/4/0":
			m[:, 36:] = False
		if self.w == "a" and k == "bag/4/0":
			m[12:] = False
		labs, n = ndimage.label(m, CROSS)
		size = ndimage.sum(m, labs, range(1, n + 1))
		for i in range(n):
			if size[i] < 10:
				m[labs == i + 1] = False
		# What the head gave up has to hang on the collar, or it stays a lock of hair.
		gave = (lab == HEAD) & ~self.neck[k] & ~m
		labs, n = ndimage.label((lab == TOP) | self.neck[k] | gave, CROSS)
		for i in range(1, n + 1):
			q = labs == i
			if q.sum() < 26 and not (q & ~gave & (lab == TOP)).sum() > 3:
				m |= q & gave
		return ndimage.binary_fill_holes(m) & (a[..., 3] > 127)


class Wardrobe:
	def __init__(self, letters=P.WARDENS):
		self.b = {w: Base(w) for w in letters}
		self.keys = [k for k in self.b[letters[0]].keys]
		self.letters = tuple(letters)
		self._top, self._legs, self._feet, self._heads, self._place, self._foot = {}, {}, {}, {}, {}, {}
		self.mend()

	def dress(self, kind, name, base, folder, hue=""):
		"""A new part drawn over warden `base` (its pictures in `folder`, warden_new.py), known
		from here on as `name`: the base with that part's pixels its own, so its maps, seams
		and places on the others are the base's."""
		n = copy.copy(self.b[base])
		n.img, n.cloth, n.face = dict(n.img), dict(n.cloth), dict(n.face)
		part = {"head": HEAD, "top": TOP, "pants": PANTS, "boots": BOOTS}[kind]
		if hue:
			n.hue = tuple(float(q) for q in hue.split("-"))
		bare = []
		for k in n.keys:
			f = os.path.join(folder, k.replace("/", "_") + ".png")
			if not os.path.exists(f):
				bare.append(k)
				continue
			new = np.array(Image.open(f).convert("RGBA"))
			if kind == "head":
				n.img[k], n.face[k] = new, new[..., 3] > 0
				continue
			new = new[PAD:-PAD, PAD:-PAD]
			m = (new[..., 3] > 0) & (n.lab[k] == part)
			n.img[k] = np.where(m[..., None], new, n.img[k])
		if len(bare) == len(n.keys):
			raise SystemExit("%s: no pictures in %s (warden_new.py)" % (name, folder))
		if kind == "head":
			n.pad = PAD
			for k in bare:
				n.img[k] = np.pad(n.img[k], ((PAD, PAD), (PAD, PAD), (0, 0)))
				n.face[k] = np.pad(n.face[k], PAD)
		elif kind == "top":
			n.cloth = {k: n._cloth(k) for k in n.keys}
		else:
			# Its shades from the frames there are; the others (sat, knelt, lying) painted in them.
			there = [k for k in n.keys if k not in bare]
			whole = n.keys
			n.keys, shade = there, self.b[base].shade
			n.quant = {**n.quant, part: n._quant(part)}
			n.ramp = {**n.ramp, part: n._ramp(part)}
			n.keys = whole
			for k in bare:
				m = n.lab[k] == part
				n.img[k] = n.img[k].copy()
				n.img[k][m, :3] = n.ramp[part][shade(k)[m]]
		self.b[name] = n
		return n

	# ── pictures that were missing or wrong ─────────────────────────────

	def mend(self):
		"""Jana was never drawn running from the side (she stood as she ran by): Pepa's body
		there, whose jacket is the same cut, in her clothes and with her head. Ondra and Bara
		running from behind threw a hand up over the head every fourth frame, and Pepa's torch
		was in his other hand for one: the arms of the frame two before or after in its place,
		over the same legs."""
		if "a" in self.b and "c" in self.b and "run/2/0" not in self.b["c"].lab:
			a, c = self.b["a"], self.b["c"]
			tone = {}
			for name, ma, mc in (("cloth", a.cloth, c.cloth), ("rest", None, None)):
				def pick(b, masks):
					ks = [k for k in b.keys if anim_of(k) == "run" and k.split("/")[1] in "13"]
					o = []
					for k in ks:
						m = masks[k] if masks else (b.lab[k] == TOP) & ~b.cloth[k] & ~P.skin_of(b.img[k]) & (lum(b.img[k][..., :3].astype(float)) > 40)
						o.append(b.img[k][m][:, :3])
					return np.median(np.concatenate(o).astype(float), axis=0)
				tone[name] = pick(c, mc) / np.maximum(pick(a, ma), 1)
			for n in range(4):
				k = "run/2/%d" % n
				img, lab = a.img[k].copy(), a.lab[k].copy()
				sh = a.shade(k)
				for part in (PANTS, BOOTS):
					img[lab == part, :3] = c.ramp[part][sh[lab == part]]
				cloth = a.cloth[k]
				rest = (lab == TOP) & ~cloth & ~P.skin_of(img) & (lum(img[..., :3].astype(float)) > 40)
				for m, t in ((cloth, tone["cloth"]), (rest, tone["rest"])):
					img[m, :3] = np.clip(img[m, :3] * t, 0, 255).astype(np.uint8)
				c.img[k], c.lab[k], c.cloth[k] = img, lab, cloth
				c.neck[k], c.face[k] = a.neck[k].copy(), a.face[k].copy()
				kh, dx, dy = self._fit_head(a, k, c, ["walk/2/%d" % q for q in range(4)] + ["stand/2/0"])[1]
				under, body, _over = self.top("c", k)
				new = np.where((np.isin(lab, (PANTS, BOOTS)))[..., None], img, 0)
				for x in (under, body):
					new[x[..., 3] > 0] = x[x[..., 3] > 0]
				ys, xs = np.nonzero(c.face[kh])
				yy, xx = ys + dy, xs + dx
				ok = (yy >= 0) & (yy < lab.shape[0]) & (xx >= 0) & (xx < lab.shape[1])
				face = np.zeros(lab.shape, bool)
				face[yy[ok], xx[ok]] = True
				new[yy[ok], xx[ok]] = c.img[kh][ys[ok], xs[ok]]
				lab[(lab == HEAD) & ~a.neck[k]] = TOP
				lab[face] = HEAD
				lab[new[..., 3] == 0] = 0
				c.img[k], c.lab[k], c.face[k] = new, lab, face
				c.neck[k] = a.neck[k] & ~face
				# (The top kept its hood whole, as it is under the ponytail.)
			c.keys = [k for k in a.keys if k in c.lab]
		for w, k, frm in (("b", "run/4/2", "run/4/0"), ("d", "run/4/2", "run/4/0"), ("a", "run/1/0", "run/1/2")):
			if w not in self.b:
				continue
			b = self.b[w]
			if w == "a":
				# (That one was drawn running the other way.)
				b.img[k], b.lab[k] = b.img[k][:, ::-1].copy(), b.lab[k][:, ::-1].copy()
			pic, _f = self.legs(w, k)
			new = pic.copy()
			new[b.lab[k] == BOOTS] = b.img[k][b.lab[k] == BOOTS]
			lab = np.where(new[..., 3] > 0, PANTS, 0)
			lab[b.lab[k] == BOOTS] = BOOTS
			top = np.isin(b.lab[frm], (TOP, HEAD))
			hem = [np.nonzero(b.lab[q] == PANTS) for q in (k, frm)]
			dy = int(np.percentile(hem[0][0], 3) - np.percentile(hem[1][0], 3))
			dx = int(round(np.median(hem[0][1][hem[0][0] < np.percentile(hem[0][0], 30)]) - np.median(hem[1][1][hem[1][0] < np.percentile(hem[1][0], 30)])))
			ys, xs = np.nonzero(top)
			pad = max(0, -(ys.min() + dy)), max(0, -(xs.min() + dx)), max(0, xs.max() + dx + 1 - lab.shape[1])
			new = np.pad(new, ((pad[0], 0), (pad[1], pad[2]), (0, 0)))
			lab = np.pad(lab, ((pad[0], 0), (pad[1], pad[2])))
			yy, xx = ys + dy + pad[0], xs + dx + pad[1]
			new[yy, xx] = b.img[frm][ys, xs]
			lab[yy, xx] = b.lab[frm][ys, xs]
			row = np.nonzero(new[..., 3].any(1))[0][0]
			b.img[k], b.lab[k] = new[row:], lab[row:].astype(np.uint8)
			for d in (b.cloth, b.neck, b.face):
				m = np.zeros(lab.shape, bool)
				m[yy, xx] = d[frm][ys, xs]
				d[k] = m[row:]
			b.moved = {k: (pad[1], pad[0] - row)}
			self._legs, self._place = {}, {}

	# ── the pieces ───────────────────────────────────────────────────────

	def top(self, t, k):
		"""(under, body, over): the collar behind a head, the top itself, and what is held in
		front of the face; each RGBA in the frame's own size."""
		if (t, k) in self._top:
			return self._top[t, k]
		b = self.b[t]
		a, lab = b.img[k], b.lab[k]
		head = b.face[k]
		body = np.where((((lab == TOP) | (lab == HEAD)) & ~head & (a[..., 3] > 127))[..., None], a, 0)
		under = np.zeros_like(a)
		have = body[..., 3] > 0
		if head.any() and have.any() and self.behind(k):
			# The hood goes on under the hair, each row from its own left and right.
			pad = np.pad(have, 14)
			fill = head & ndimage.binary_closing(pad, EIGHT, iterations=9)[14:-14, 14:-14]
			for y in np.nonzero(fill.any(1))[0]:
				xs = np.nonzero(have[y])[0]
				for x in np.nonzero(fill[y])[0]:
					lo, hi = xs[xs < x], xs[xs > x]
					if len(lo) and len(hi):
						w0 = (x - lo[-1]) / (hi[0] - lo[-1])
						# Not the dark line at the hair's edge, a step further in.
						p0, p1 = a[y, max(lo[-1] - 2, 0)].astype(float), a[y, min(hi[0] + 2, a.shape[1] - 1)].astype(float)
						if p0[3] and p1[3]:
							under[y, x] = (*(p0[:3] * (1 - w0) + p1[:3] * w0), 255)
			# And the nape, for a head that ends higher.
			hy, hx = np.nonzero(head)
			low = hy > hy.max() - 9
			cx = int(round(np.median(hx[low]))) if self.b[t].w != "c" else int(round(np.median(hx)))
			top = np.nonzero((have | (under[..., 3] > 0))[:, cx])[0]
			if len(top):
				for y in range(max(top[0] - 6, 0), top[0] + 1):
					for x in range(cx - 4, cx + 5):
						if 0 <= x < a.shape[1] and head[y, x] and not under[y, x, 3]:
							under[y, x] = NAPE[min(abs(x - cx), 4) if y > top[0] - 4 else max(3, abs(x - cx))]
		elif head.any() and have.any():
			_d, (iy, ix) = ndimage.distance_transform_edt(~have, return_indices=True)
			pad = np.pad(have, 8)
			fill = head & ndimage.binary_closing(pad, EIGHT, iterations=3)[8:-8, 8:-8]
			if b.neck[k].any():
				ny, nx = np.nonzero(b.neck[k])
				yy, xx = np.nonzero(head)
				keep = (abs(xx - np.median(nx)) <= 3) & (yy > ny.min() - 5)
				fill[yy[keep], xx[keep]] = True
			under[fill] = a[iy[fill], ix[fill]]
			under[fill, :3] = (under[fill, :3] * 0.62).astype(np.uint8)
			under[fill, 3] = 255
			if k == "crawl_front":
				# Round a narrower head the hood goes on, dark inside.
				hy = np.nonzero(head)[0]
				deep = head & ~fill & (np.arange(a.shape[0])[:, None] > hy.min() + 0.3 * (hy.max() - hy.min()))
				under[deep] = a[iy[deep], ix[deep]]
				under[deep, :3] = (under[deep, :3] * 0.4).astype(np.uint8)
				under[deep, 3] = 255
			if k == "idle/0/2":
				# The sleeve goes on behind the head it is held to, mirrored at the hair's edge.
				cx = int(np.median(np.nonzero(head)[1]))
				for y in np.nonzero(head.any(1))[0]:
					right = np.nonzero(have[y] & (np.arange(a.shape[1]) > cx))[0]
					if len(right) and head[y, right[0] - 1]:
						for i in range(1, 10):
							x, src = right[0] - i, right[0] + 1 + i % 6
							if src < a.shape[1] and have[y, src] and head[y, x]:
								under[y, x] = a[y, src]
		over = np.zeros_like(a)
		if self.head_behind(t, k):
			over = body
		elif head.any():
			hs, vs = P.hsv(a)[0], P.hsv(a)[2]
			skin = P.skin_of(a) & (lab == TOP)
			near = ndimage.binary_dilation(head, EIGHT, iterations=2)
			labs, n = ndimage.label(ndimage.binary_dilation(skin, CROSS) & (lab == TOP), EIGHT)
			for i in range(1, n + 1):
				m = labs == i
				if (m & near).sum() >= 3 and (m & skin).sum() >= 6:
					over[m] = a[m]
			if anim_of(k) in ("drink", "smoke", "light", "cigar", "bottle", "eat", "wash"):
				thing = (lab == TOP) & ~b.cloth[k] & ndimage.binary_dilation(head, EIGHT, iterations=6)
				thing &= ~ndimage.binary_dilation(b.neck[k], EIGHT, iterations=3)
				ys = np.nonzero(head)[0]
				thing[int(ys.max()) - 2:] = False
				over[thing] = a[thing]
		self._top[t, k] = (under, body, over)
		return self._top[t, k]

	def head_behind(self, t, k):
		"""Bent so far that the back stands before the head."""
		return self.behind(k) and "/4/" in k and 0 < self.b[t].face[k].sum() < 110

	@staticmethod
	def behind(k):
		return k in BEHIND or ("/" in k and k.split("/")[1] in "34")

	@staticmethod
	def sideways(k):
		"""Which way the face is: 0 to you, 1 to the side."""
		if k in ("desk_side", "write_side", "crawl_side", "kick", "fish", "saw", "bat"):
			return 1
		return 1 if "/" in k and k.split("/")[1] in "123" else 0

	def head(self, h, k):
		if (h, k) not in self._heads:
			b = self.b[h]
			m = b.face[k]
			self._heads[h, k] = np.where(m[..., None], b.img[k], 0)
		return self._heads[h, k]

	def reach(self, p, k, foot, cut):
		"""Where on p's leg over `foot` a boot that ends `cut` higher than p's own would be."""
		lab = self.b[p].lab[k]
		return (grow_in(foot, np.isin(lab, (PANTS, BOOTS)), 40) < 41) & (self.b[p].field(k) <= cut)

	def legs_key(self, k):
		return LEGS_FROM.get(k, k)

	def legs(self, p, k):
		"""(picture, field): the trousers of `p` standing as in `k`, down to the sole and up
		under the jacket, and how far each pixel is from where p's own boots begin."""
		if (p, k) in self._legs:
			return self._legs[p, k]
		b = self.b[p]
		a, lab = b.img[k], b.lab[k]
		f = b.field(k)
		sh = b.shade(k)
		legs = (lab == PANTS) | (lab == BOOTS)
		solid = a[..., 3] > 127
		out = np.zeros_like(a)
		out[lab == PANTS] = a[lab == PANTS]
		# The jacket's shadow and the line under it stay with that jacket.
		hem = np.zeros(legs.shape, bool)
		for i in range(1, 5):
			hem[i:] |= (lab == TOP)[:-i]
		hem &= lab == PANTS
		low = np.nonzero(lab == PANTS)[0]
		hem[int(np.percentile(low, 30)):] = False
		out[hem] = 0
		# Down over their own boots: the boots' light and dark, evened, without the rim.
		bt = lab == BOOTS
		soft = np.where(bt & (f < -1), sh, 0).astype(float)
		wt = ndimage.uniform_filter((bt & (f < -1)).astype(float), 5)
		soft = ndimage.uniform_filter(soft, 5) / np.maximum(wt, 1e-3)
		mixd = np.where(f >= -1, soft, sh * 0.6 + soft * 0.4) * 0.75 + SHADES * 0.16
		bt &= f <= 0
		mirror = np.zeros_like(a)
		for x in range(lab.shape[1]):
			ps = np.nonzero(lab[:, x] == PANTS)[0]
			for y in np.nonzero(bt[:, x])[0]:
				up = ps[ps < y]
				if len(up) and y - up[-1] < 18:
					src = 2 * up[-1] - 2 - y
					if src >= 0 and lab[src, x] == PANTS and lum(a[y, x, :3].astype(float)) > 16:
						mirror[y, x] = a[src, x]
		out[bt, :3] = b.ramp[PANTS][np.clip(mixd[bt], 0, SHADES - 1).astype(int)]
		out[bt, 3] = 255
		m = mirror[..., 3] > 0
		out[m, :3] = mirror[m, :3]
		out[(lab == PANTS) & ~hem, 3] = 255
		# (A line of theirs two pixels thin is the edge of a hand or a strap.)
		have = out[..., 3] > 0
		thin = have & ~ndimage.binary_dilation(ndimage.binary_opening(np.pad(have, 2), EIGHT)[2:-2, 2:-2], EIGHT)
		out[thin] = 0
		hid = solid & (out[..., 3] == 0)
		# Between and over the legs, where the others' jackets are shorter: their pictures say
		# where the trousers are, in these trousers' shades.
		# (Not in the arms and what they hold: no further out than the legs under the hem.)
		vis = lab == PANTS
		rows = np.nonzero(vis.any(1))[0]
		near = vis[int(np.percentile(np.nonzero(vis)[0], 2)):][:18]
		cols = np.nonzero(near.any(0))[0]
		wide = np.zeros(legs.shape, bool)
		wide[:rows[-1] + 1, max(0, cols.min() - 1):cols.max() + 2] = True
		# Going past, a bag at the hip is not the hip.
		half = 10 if anim_of(k) in ("walk", "run") and "/" in k and k.split("/")[1] in "123" else 13
		mid = np.median(np.nonzero(near)[1])
		disc = np.hypot(*np.mgrid[-11:12, -11:12]) <= 11
		wide &= ndimage.binary_closing(np.pad(vis, 24), disc)[24:-24, 24:-24] | (abs(np.arange(vis.shape[1])[None, :] - mid) <= half)
		hid &= wide
		for kd, o, dx, dy in self._donors(p, k):
			ob = self.b[o]
			osh = ob.shade(kd)
			ys, xs = np.nonzero(ob.lab[kd] == PANTS)
			yy, xx = ys + dy, xs + dx
			ok = (yy >= 0) & (yy < lab.shape[0]) & (xx >= 0) & (xx < lab.shape[1])
			ys, xs, yy, xx = ys[ok], xs[ok], yy[ok], xx[ok]
			ok = hid[yy, xx] & (out[yy, xx, 3] == 0)
			out[yy[ok], xx[ok], :3] = b.ramp[PANTS][osh[ys[ok], xs[ok]]]
			out[yy[ok], xx[ok], 3] = 255
		# Where a thigh goes on under the jacket: what the legs close round.
		have = out[..., 3] > 0
		shut = ndimage.binary_closing(np.pad(have, 24), disc)[24:-24, 24:-24] & solid & ~have
		shut &= wide | (lab == TOP)
		if shut.any():
			_d, (iy, ix) = ndimage.distance_transform_edt(~have, return_indices=True)
			# As far inside as it is out, so the folds go on; the edge line stays outside.
			yy, xx = np.nonzero(shut)
			sy = np.clip(2 * iy[shut] - yy + 2 * np.sign(iy[shut] - yy), 0, have.shape[0] - 1)
			sx = np.clip(2 * ix[shut] - xx + 2 * np.sign(ix[shut] - xx), 0, have.shape[1] - 1)
			ok = have[sy, sx]
			sy, sx = np.where(ok, sy, iy[shut]), np.where(ok, sx, ix[shut])
			out[yy, xx] = out[sy, sx]
		# Up under the hem: the same cloth again, mirrored; the raised thigh only a little.
		have = out[..., 3] > 0
		tops = np.where(have.any(0), have.argmax(0), 999)
		waist = np.percentile(tops[tops < 999], 25) + 7
		hips = np.nonzero(tops <= waist)[0]
		mid = np.median(np.nonzero(have[int(waist) - 7:int(waist) + 8])[1])
		for x in range(lab.shape[1]):
			col = np.nonzero(have[:, x])[0]
			if len(col) < 4 or (col[0] > waist and not hips.min() <= x <= hips.max()):
				continue
			y0 = col[0]
			for i in range(1, (19 if abs(x - mid) <= 10 else 2) + max(0, int(y0 - waist))):
				y = y0 - i
				src = y0 + 1 + (i - 1) % 7
				if y < 0 or not solid[y, x]:
					break
				if src < lab.shape[0] and have[src, x]:
					out[y, x] = out[src, x]
		labs, n = ndimage.label(out[..., 3] > 0, EIGHT)
		for i in range(1, n + 1):
			m = labs == i
			if m.sum() < 60 and not (m & legs).any():
				out[m] = 0
		f = np.where((out[..., 3] > 0) & (f == 99), 60, f)
		self._legs[p, k] = (out, f)
		return self._legs[p, k]

	def _donors(self, p, k):
		"""The two other pictures of the same side whose legs stand most like p's in k."""
		lab = self.b[p].lab[k]
		A = lab == PANTS
		top = lab == TOP
		ay, ax = np.nonzero(A)
		view = k.split("/")[1] if "/" in k else ""
		found = []
		for o in self.letters:
			if o == self.b[p].w:
				continue
			best = (0, None)
			for kd in self.b[o].keys:
				if not (kd == k or (view and "/" in kd and kd.split("/")[1] == view and anim_of(kd) == anim_of(k))):
					continue
				B = self.b[o].lab[kd] == PANTS
				by, bx = np.nonzero(B)
				if not len(by):
					continue
				cx, cy = int(round(ax.mean() - bx.mean())), A.shape[0] - B.shape[0]
				for dy in range(cy - 2, cy + 3):
					for dx in range(cx - 5, cx + 6):
						y, x = by + dy, bx + dx
						ok = (y >= 0) & (y < A.shape[0]) & (x >= 0) & (x < A.shape[1])
						i = A[y[ok], x[ok]].sum()
						miss = (~A[y[ok], x[ok]] & ~top[y[ok], x[ok]]).sum() + (~ok).sum()
						s = i / (len(ay) + miss)
						if s > best[0]:
							best = (s, (kd, o, dx, dy))
			if best[1]:
				found.append(best)
		found.sort(key=lambda q: -q[0])
		return [q[1] for q in found[:2]]

	def stance(self, w, k):
		"""[width, height, where they stand x, y] of a picture. Walking and running the head
		stays at one height: a frame with the knees drawn up is a step in the air, not a bow
		(Ondra and Bara ran bobbing a quarter of a metre)."""
		H, wd = self.b[w].lab[k].shape
		if "/" not in k:
			return [wd, H, wd / 2, H]
		anim, v, n = k.split("/")
		w0 = self.b[w].w
		src = "a" if w0 == "c" and k.startswith("run/2") else w0
		fr = json.load(open(os.path.join(P.NPC, "sets", "warden_%s.json" % src)))["anims"][anim][int(v)][int(n)]
		x = fr[4] + getattr(self.b[w], "moved", {}).get(k, (0, 0))[0]
		y = H if H != fr[3] else fr[5]
		if anim in HEADS_AT and HEADS_AT[anim] - H > 3:
			y = HEADS_AT[anim] - 3
		return [wd, H, round(x, 2), y]

	def _slide(self, t, p, k, kp=None):
		"""(dx, dy) for p's legs under t's jacket. The heads are at one height (sweeping,
		bent, the legs are another pose's: there both stand on the ground), and sideways
		where the two pairs cover each other most just under the hem; when the two are at
		another point of the step, where both stand."""
		kp = kp or k
		if (t, p, k, kp) in self._place:
			return self._place[t, p, k, kp]
		A, B = self.b[t].lab[k], self.b[p].lab[kp]
		H = max(A.shape[0], B.shape[0]) + 4
		ground = kp != k
		ya = H - A.shape[0] if ground else 0
		yb = H - B.shape[0] if ground else 0
		at = np.zeros((H, A.shape[1]), bool)
		at[ya:ya + A.shape[0]] = np.isin(A, (PANTS, BOOTS))
		by, bx = np.nonzero(np.isin(B, (PANTS, BOOTS)))
		by = by + yb
		hem = np.percentile(np.nonzero(A == PANTS)[0], 3) + ya
		wt = np.ones(at.shape)
		wt[: int(hem) + 16] = 3
		best = (-1, 0)
		c = int(round(np.nonzero(at)[1].mean() - bx.mean()))
		tot = (at * wt).sum()
		for dx in range(c - 9, c + 10):
			ok = (bx + dx >= 0) & (bx + dx < A.shape[1])
			w = wt[by[ok], bx[ok] + dx]
			i = (w * at[by[ok], bx[ok] + dx]).sum()
			q = i / (tot + w.sum() - i) - abs(dx - c) * 0.002
			if q > best[0]:
				best = (q, dx)
		if best[0] < 0.5 and "/" in k:
			best = (best[0], int(round(self.stance(t, k)[2] - self.stance(p, kp)[2])))
		self.sl = getattr(self, "sl", [])
		self.sl.append((round(best[0], 2), t, p, k))
		self._place[t, p, k, kp] = (best[1], A.shape[0] - B.shape[0] if ground else 0)
		return self._place[t, p, k, kp]

	def feet(self, w, k):
		"""The boots of `w` in `k`, left to right, each a mask (two that touch are one), and
		last all of them together."""
		if (w, k) in self._feet:
			return self._feet[w, k]
		b = self.b[w]
		labs, n = ndimage.label(b.lab[k] == BOOTS, EIGHT)
		parts = [labs == i for i in range(1, n + 1)]
		small = b.boot_h * 4
		parts.sort(key=lambda q: -q.sum())
		big = [q for q in parts if q.sum() >= small] or parts[:1]
		for q in parts[len(big):]:
			near = ndimage.binary_dilation(q, EIGHT, iterations=6)
			into = max(range(len(big)), key=lambda i: (near & big[i]).sum())
			big[into] = big[into] | q
		big.sort(key=lambda q: np.nonzero(q)[1].mean())
		if len(big) > 1:
			big.append(np.any(big, axis=0))
		self._feet[w, k] = big
		return big

	@staticmethod
	def _sole(m):
		ys, xs = np.nonzero(m)
		return xs[ys > ys.max() - 6].mean(), ys.max()

	def feet_for(self, p, q, k):
		"""q's boots on p's legs in k: [(key, foot, dx, dy)], or None when no picture of them
		stands the same way."""
		if (p, q, k) in self._foot:
			return self._foot[p, q, k]
		bp, bq = self.b[p], self.b[q]
		mine = self.feet(p, k)
		cut = bq.boot_h - bp.boot_h
		an = anim_of(k)
		view = k.split("/")[1] if "/" in k else "0"
		near = [x for x in bq.keys if (x == k) or ("/" in x and x.split("/")[1] == view and anim_of(x) in (an, "stand", "idle", "fix"))]

		def fit(m, pair=False):
			A = self.reach(p, k, m, cut)
			cx, by = self._sole(m)
			ay = A.sum()
			best = (0, None)
			for kq in near:
				feet = self.feet(q, kq)
				for j, mq in enumerate(feet):
					# (Both feet for both, one for one.)
					if len(feet) > 1 and pair != (j == len(feet) - 1):
						continue
					yy, xx = np.nonzero(mq)
					cqx, bqy = self._sole(mq)
					bonus = 0.05 if kq == k else (0.03 if anim_of(kq) == an else 0)
					c = int(round(cx - cqx))
					for dy in (-1, 0, 1):
						for dx in range(c - 3, c + 4):
							y, x = yy + by - bqy + dy, xx + dx
							ok = (y >= 0) & (y < A.shape[0]) & (x >= 0) & (x < A.shape[1])
							n = A[y[ok], x[ok]].sum()
							s = n / (ay + len(yy) - n) + bonus - abs(dy) * 0.01 - abs(dx - c) * 0.004
							if s > best[0]:
								best = (s, (kq, j, dx, by - bqy + dy))
			return best
		each = [fit(m) for m in (mine[:-1] if len(mine) > 1 else mine)]
		score = min(e[0] for e in each)
		res = [e[1] for e in each]
		if len(mine) > 1:
			both = fit(mine[-1], True)
			if both[0] > score:
				score, res = both[0], [both[1]]
		self._foot[p, q, k] = (score, res)
		return self._foot[p, q, k]

	def carrier(self, p, q, k):
		"""Whose legs carry p's trousers over q's boots in k. p's with q's boots put on them,
		when every frame of that side has a picture of the boot that fits; else q's, their
		trousers painted in p's shades; for a stride whose thighs a long coat hid when it
		was drawn (HIDDEN), somebody else's again."""
		side = k.rsplit("/", 1)[0]
		if (p, side) in HIDDEN:
			return q if q != p else "a"
		if p == q or k not in self.b[q].lab:
			return p
		ks = [x for x in self.keys if x.rsplit("/", 1)[0] == side and x in self.b[p].lab and x in self.b[q].lab] if "/" in k else [k]
		return p if min(self.feet_for(p, q, x)[0] for x in ks) >= 0.66 else q

	def _fit_head(self, bt, k, bh, sources):
		"""(how well, (key, dx, dy)): the picture of bh's head that covers bt's own in k best,
		the faces first."""
		A = bt.face[k]
		fa = P.skin_of(bt.img[k]) & A
		ay, ax = np.nonzero(A)
		best = (-9, None)
		for kh in sources:
			B = bh.face[kh]
			if not B.any():
				continue
			fb = P.skin_of(bh.img[kh]) & B
			by, bx = np.nonzero(B)
			fy, fx = np.nonzero(fb)
			# A ponytail does not say where the skull is: by the face, else by the top.
			cx = int(round((np.median(ax) - np.median(bx))))
			cy = int(ay.min() - by.min())
			if fa.sum() > 25 and len(fy) > 25:
				py, px = np.nonzero(fa)
				cx, cy = int(round(px.mean() - fx.mean())), int(round(py.mean() - fy.mean()))

			def iou(M, yy, xx):
				ok = (yy >= 0) & (yy < M.shape[0]) & (xx >= 0) & (xx < M.shape[1])
				i = M[yy[ok], xx[ok]].sum()
				return i / max(1, M.sum() + len(yy) - i)
			for dy in range(max(cy - 5, -by.min()), cy + 6):
				for dx in range(cx - 5, cx + 6):
					s = iou(A, by + dy, bx + dx)
					if fa.sum() > 25 or len(fy) > 25:
						s = s * 0.45 + iou(fa, fy + dy, fx + dx) * 0.55
					if s > best[0]:
						best = (s, (kh, dx, dy))
		return best

	def head_for(self, t, h, k):
		"""(key, dx, dy) of h's head for t's body in k."""
		if (t, h, k, "h") in self._place:
			return self._place[t, h, k, "h"]
		bt, bh = self.b[t], self.b[h]
		if t == h or not bt.face[k].any():
			r = (k, 0, 0)
			self._place[t, h, k, "h"] = r
			return r

		def fit(*kh):
			return self._fit_head(bt, k, bh, kh)
		A = bt.face[k]
		if self.behind(k) and "/4/" in k and A.sum() < 200:
			# Bent over, only the top of it shows above the back: the whole head behind that.
			ay, ax = np.nonzero(A)
			kh = k if k in bh.lab and bh.face[k].sum() > 260 else "stand/4/0"
			by, bx = np.nonzero(bh.face[kh])
			dx = int(round((ax.min() + ax.max()) / 2 - np.median(bx)))
			r = (kh, dx, int(ay.min() - by.min()))
			self._place[t, h, k, "h"] = r
			return r
		best = fit(k) if k in bh.lab else (0, None)
		if (h, k) in HEAD_FROM:
			best = fit(HEAD_FROM[h, k])
		elif best[0] < (0.7 if anim_of(k) == "bag" else 0.42):
			for kh in bh.keys:
				if kh == k or anim_of(kh) in ("bed", "bedfoot", "crawl_back") or self.behind(kh) != self.behind(k) or self.sideways(kh) != self.sideways(k):
					continue
				if ("/4/" in k) != ("/4/" in kh):
					continue
				q = fit(kh)
				if q[0] - 0.08 > best[0]:
					best = q
		if best[1] and self.behind(k):
			# A cap that ends higher than their hair sits down to the collar.
			kh, dx, dy = best[1]
			_u, body, _o = self.top(t, k)
			hy, hx = np.nonzero(bh.face[kh])
			cx = int(round(np.median(hx))) + dx
			col = np.nonzero(body[:, max(0, min(cx, body.shape[1] - 1)), 3])[0]
			own = np.nonzero(bh.face[kh][:, int(round(np.median(hx)))])[0]
			if len(col) and len(own) and anim_of(k) != "crawl_back":
				dy += int(np.clip(col[0] - (own[-1] + dy) - 2, 0, 2))
			best = (best[0], (kh, dx, dy))
		self.hs = getattr(self, "hs", [])
		self.hs.append((best[0], t, h, k, best[1]))
		self._place[t, h, k, "h"] = best[1]
		return best[1]

	# ── a look put together ──────────────────────────────────────────────

	def compose(self, look, k):
		h, t, p, q = look
		bh, bt, bp, bq = (self.b[x] for x in look)
		# Whose places and seams they have (a new part has its base's).
		h_, t_, p_, q_ = (x.w for x in (bh, bt, bp, bq))
		H, W = bt.lab[k].shape
		mg = 12
		kp = self.legs_key(k)
		free = anim_of(k) in FREE and kp in bp.lab and not (t_ == p_ == q_)
		if free:
			who = self.carrier(p_, q_, kp)
			if kp == k:
				H = self.b[who].lab[k].shape[0]
		cv = np.zeros((H, W + 2 * mg, 4), np.uint8)

		def put(img, dx=0, dy=0):
			ys, xs = np.nonzero(img[..., 3])
			y, x = ys + dy, xs + dx + mg
			ok = (y >= 0) & (y < H) & (x >= 0) & (x < W + 2 * mg)
			cv[y[ok], x[ok]] = img[ys[ok], xs[ok]]
		if free:
			bw = self.b[who]
			dx, dy = self._slide(t_, who, k, kp)
			pic, f = self.legs(p if who == p_ else who, kp)
			if who != p_:
				pic = pic.copy()
				m = pic[..., 3] > 0
				l = np.clip(lum(pic[m][:, :3].astype(float)), 0, 255).astype(int)
				pic[m, :3] = bp.ramp[PANTS][np.clip(bw.quant[PANTS][l] * SHADES, 0, SHADES - 1).astype(int)]
			cut = bq.boot_h - bw.boot_h
			boots = np.zeros_like(cv)
			src = [(kp, len(self.feet(q_, kp)) - 1, 0, 0)] if who == q_ else self.feet_for(who, q_, kp)[1]
			under = np.where((f > cut - 7)[..., None], pic, 0)
			trous = np.where((f > cut)[..., None], pic, 0)
			put(under, dx, dy)
			for kq, j, fx, fy in src:
				put(np.where(self.feet(q_, kq)[j][..., None], bq.img[kq], 0), dx + fx, dy + fy)
			if bq.boot_h < 15:
				put(trous, dx, dy)
		else:
			lab = bt.lab[k]
			f = bt.field(k)
			sh = bt.shade(k)
			legs = f < 99
			cut = 0 if anim_of(k) in ("bedfoot", "crawl_back", "crawl_front", "prone") else bq.boot_h - bt.boot_h
			im = np.zeros_like(bt.img[k])
			boot = legs & (f <= cut)
			pant = legs & ~boot
			im[boot, :3] = bq.ramp[BOOTS][sh[boot]]
			im[pant, :3] = bp.ramp[PANTS][sh[pant]]
			if q_ == t_:
				im[boot & (lab == BOOTS)] = bq.img[k][boot & (lab == BOOTS)]
			if p_ == t_:
				im[pant & (lab == PANTS)] = bp.img[k][pant & (lab == PANTS)]
			im[legs, 3] = 255
			put(im)
		under, body, over = self.top(t, k)
		put(under)
		put(body)
		hk = self.head_for(t_, h_, k)
		if hk:
			pic = self.head(h, hk[0])
			hx, hy = hk[1] - bh.pad, hk[2] - bh.pad
			put(pic, hx, hy)
			if h != t:
				ys, xs = np.nonzero(pic[..., 3])
				close_up(cv, (xs.min() + hx + mg - 3, ys.min() + hy, xs.max() + hx + mg + 4, ys.max() + hy + 4))
		put(over)
		return cv


def close_up(cv, box):
	"""Between a head and a collar drawn for another: a see-through pixel that something
	closes round on all four sides, near, is the dark inside of the collar."""
	x0, y0, x1, y1 = box
	have = cv[..., 3] > 0
	H, W = have.shape
	todo = []
	for y in range(max(0, y0), min(H, y1)):
		for x in range(max(0, x0), min(W, x1)):
			if have[y, x]:
				continue
			near = []
			for dx, dy, far in ((-1, 0, 5), (1, 0, 5), (0, -1, 6), (0, 1, 6)):
				for i in range(1, far + 1):
					yy, xx = y + dy * i, x + dx * i
					if 0 <= yy < H and 0 <= xx < W and have[yy, xx]:
						near.append((yy, xx))
						break
			if len(near) == 4:
				todo.append((y, x, near[3]))
	for y, x, (yy, xx) in todo:
		cv[y, x, :3] = cv[yy, xx, :3] // 2
		cv[y, x, 3] = 255


def mix_sheet(out, looks, keys, k=3, width=1500):
	W = Wardrobe()
	names = [x for x in W.keys if any(x == q or (q.endswith("*") and x.startswith(q[:-1])) for q in keys)]
	cv = Image.new("RGB", (width, 9000), (84, 92, 108))
	d = ImageDraw.Draw(cv)
	x = y = row = 0
	for key in names:
		for lk in looks:
			if key not in W.b[lk[1]].lab:
				continue
			a = W.compose(lk, key)
			xs = np.nonzero(a[..., 3].any(0))[0]
			a = a[:, xs.min():xs.max() + 1]
			im = Image.fromarray(a).resize((a.shape[1] * k, a.shape[0] * k), 0)
			if x + im.width > width:
				x, y, row = 0, y + row + 4, 0
			cv.paste(im, (x, y + 11), im)
			d.text((x, y), "%s %s" % (lk, key), fill=(255, 255, 0))
			x += im.width + 6
			row = max(row, im.height + 11)
	cv.crop((0, 0, width, y + row + 4)).save(out)
	print(out, y + row)
	return W


def main():
	a = sys.argv[1:]
	if a and a[0] == "mix":
		opt = dict(x.split("=") for x in a[2:] if "=" in x)
		looks = [x for x in a[2:] if "=" not in x]
		mix_sheet(a[1], looks, opt.get("keys", "stand/0/0").split(","), int(opt.get("k", 3)))
	else:
		print(__doc__)


if __name__ == "__main__":
	main()
