#!/usr/bin/env python3
"""The wardens' wardrobe as the game reads it: assets/textury/npc/looks/.

    python tools/artgen/warden_pack.py pack              every part in parts/wardrobe.json -> looks/
    python tools/artgen/warden_pack.py proof [n]         n mixed looks put together from what was
                                                         packed, against warden_wardrobe.py's own

What goes in is listed in parts/wardrobe.json: for each part (head, top, pants, boots) its
variants in the order the game counts them: {id, base, name}, and for a head who it is (the name they go
by when they gave none) and `she`. The base is the warden
(a-d) whose pictures the variant is drawn over, so the maps, the seams and how it sits on
the others are that warden's. A variant that is not a warden's own has its pictures in
parts/new/<part>_<id>/ (one a frame, "walk/2/0" -> walk_2_0.png, made by warden_new.py).

What comes out: one atlas a variant (head_x.png, top_x.png, pants_x.png, boots_x.png, read
as Image, only when somebody wears it), legs.png (the light and dark of the legs that are
painted: sitting, kneeling, lying) and wardrobe.json with where everything is. A piece is
[x, y, w, h, ox, oy]: its place in the atlas and in its picture.
  * top: the body with the collar behind the head; the jacket's cloth (what a jacket colour
    changes) has alpha 254. A second piece is what is held in front of the face.
  * pants: "own" as they were drawn; "a".."d" finished under the jacket and cut for the
    boots of that warden, for the standing poses.
  * boots: "own", and "a".."d" standing on that warden's legs.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import warden_parts as P  # noqa: E402
import warden_wardrobe as V  # noqa: E402
from warden_parts import BOOTS, PANTS  # noqa: E402

OUT = os.path.join(P.NPC, "looks")
LIST = os.path.join(P.PARTS, "wardrobe.json")
NEW = os.path.join(P.PARTS, "new")
KINDS = ("head", "top", "pants", "boots")
BASES = P.WARDENS
WIDE = 1024
CLOTH = 254
## Lying and crawling the soles are what shows: as high as they were drawn.
SOLES = ("bedfoot", "crawl_back", "crawl_front", "prone")
IMPORT = """[remap]

importer="image"
type="Image"

[deps]

source_file="res://assets/textury/npc/looks/%s"

[params]

"""


class Atlas:
	"""Pieces side by side on shelves; the same piece is kept once."""

	def __init__(self):
		self.pieces, self.seen = [], {}

	def add(self, img, pad=0):
		"""A picture (RGBA or LA; `pad` air round it) -> its handle, or None when there is
		nothing on it."""
		on = img[..., -1] > 0
		if not on.any():
			return None
		ys, xs = np.nonzero(on.any(1))[0], np.nonzero(on.any(0))[0]
		cut = img[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
		cut = np.where(cut[..., -1:] > 0, cut, 0)
		key = (cut.shape, cut.tobytes())
		if key not in self.seen:
			self.seen[key] = len(self.pieces)
			self.pieces.append(cut)
		return (self.seen[key], int(xs[0]) - pad, int(ys[0]) - pad)

	def close(self):
		"""(the atlas, handle -> [x, y, w, h, ox, oy])."""
		at, x, y, row = {}, 0, 0, 0
		for i in sorted(range(len(self.pieces)), key=lambda i: (-self.pieces[i].shape[0], i)):
			h, w = self.pieces[i].shape[:2]
			if x + w > WIDE:
				x, y, row = 0, y + row, 0
			at[i] = (x, y, w, h)
			x += w
			row = max(row, h)
		pic = np.zeros((y + row, WIDE, self.pieces[0].shape[2]), np.uint8)
		for i, (px, py, w, h) in at.items():
			pic[py:py + h, px:px + w] = self.pieces[i]
		return pic, lambda q: None if q is None else [*at[q[0]], q[1], q[2]]


def wardrobe_list():
	return json.load(open(LIST, encoding="utf-8"))


def build(also=""):
	"""(the wardrobe with every variant's own Base, the list); `also` one not in the list yet."""
	want = wardrobe_list()
	W = V.Wardrobe()
	for kind in KINDS:
		for v in want[kind]:
			if v["id"] != v["base"]:
				n = name_of(W, kind, v)
				W.dress(kind, n, v["base"], os.path.join(NEW, n), v.get("cloth", ""))
	if also and also not in W.b:
		import warden_new
		v = warden_new.find(also)
		W.dress(v["part"], also, v["base"], os.path.join(NEW, also), v["cloth"])
	return W, want


def name_of(W, kind, v):
	"""The letter W knows this variant by."""
	return v["id"] if v["id"] == v["base"] else "%s_%s" % (kind, v["id"])


def painted(k):
	return V.anim_of(k) not in V.FREE


def trousers(W, p, P_, Q, kp):
	"""p's trousers (drawn over warden P_) for Q's boots, in the carrier's picture."""
	bq = W.b[Q]
	who = W.carrier(P_, Q, kp)
	bw = W.b[who]
	pic, f = W.legs(p if who == P_ else who, kp)
	if who != P_:
		pic = pic.copy()
		m = pic[..., 3] > 0
		l = np.clip(V.lum(pic[m][:, :3].astype(float)), 0, 255).astype(int)
		pic[m, :3] = W.b[p].ramp[PANTS][np.clip(bw.quant[PANTS][l] * V.SHADES, 0, V.SHADES - 1).astype(int)]
	return np.where((f > bq.boot_h - bw.boot_h - 7)[..., None], pic, 0)


def footwear(W, q, Q, P_, kp):
	"""q's boots (drawn over warden Q) on P_'s legs, in the carrier's picture; the trousers
	that hang over a low boot are cut out of it."""
	bq = W.b[Q]
	who = W.carrier(P_, Q, kp)
	bw = W.b[who]
	pic, f = W.legs(who, kp)
	H, w = f.shape
	mg = 12
	out = np.zeros((H, w + 2 * mg, 4), np.uint8)
	src = [(kp, len(W.feet(Q, kp)) - 1, 0, 0)] if who == Q else W.feet_for(who, Q, kp)[1]
	for kq, j, dx, dy in src:
		m = W.feet(Q, kq)[j]
		ys, xs = np.nonzero(m)
		y, x = ys + dy, xs + dx + mg
		ok = (y >= 0) & (y < H) & (x >= 0) & (x < w + 2 * mg)
		out[y[ok], x[ok]] = W.b[q].img[kq][ys[ok], xs[ok]]
	if bq.boot_h < 15:
		over = (f > bq.boot_h - bw.boot_h) & (pic[..., 3] > 0)
		out[:, mg:mg + w][over] = 0
	return out, mg


def pack():
	os.makedirs(OUT, exist_ok=True)
	W, want = build()
	keys = [k for k in W.keys]
	out = {"keys": keys, "parts": {}, "frames": {}, "boot_h": {}, "legs": {}, "at": {"head": {}, "legs": {}}, "behind": {}}
	for w in BASES:
		out["boot_h"][w] = int(W.b[w].boot_h)
		out["frames"][w] = [W.stance(w, k) for k in keys]
		out["behind"][w] = [i for i, k in enumerate(keys) if W.head_behind(w, k)]
	size = 0
	for kind in KINDS:
		out["parts"][kind] = []
		for v in want[kind]:
			n, base = name_of(W, kind, v), v["base"]
			at = Atlas()
			rec = {k: v[k] for k in ("id", "base", "name", "who", "she") if k in v}
			sets = {}
			if kind == "head":
				sets["own"] = [at.add(W.head(n, k), W.b[n].pad) for k in keys]
			elif kind == "top":
				sets["own"], sets["over"] = [], []
				for k in keys:
					under, body, over = W.top(n, k)
					cloth = W.b[n].cloth[k]
					if W.head_behind(base, k):
						over = np.zeros_like(over)
						under = np.zeros_like(under)
					pic = np.where(body[..., 3:] > 0, body, under)
					for x in (pic, over):
						x[(x[..., 3] > 0), 3] = 255
						x[(x[..., 3] > 0) & cloth & ((body[..., 3] > 0) | (over[..., 3] > 0)), 3] = CLOTH
					sets["own"].append(at.add(pic))
					sets["over"].append(at.add(over))
				px = np.concatenate([W.b[n].img[k][W.b[n].cloth[k]] for k in keys])
				_h, s, val = P.hsv(px[None])
				rec["cloth"] = [round(float(s.mean()), 4), round(float(val.mean()), 4)]
				rec["swatch"] = swatch(W.b[n], "stand/0/0")
			else:
				part = PANTS if kind == "pants" else BOOTS
				b = W.b[n]
				sets["own"] = [at.add(np.where((b.lab[k] == part)[..., None], b.img[k], 0)) for k in keys]
				rec["ramp"] = ["%02x%02x%02x" % tuple(int(q) for q in c) for c in b.ramp[part]]
				rec["swatch"] = swatch(b, "stand/0/0", part)
				for o in BASES:
					row = []
					for k in keys:
						if painted(k) or k in V.LEGS_FROM:
							row.append(None)
						elif kind == "pants":
							row.append(at.add(trousers(W, n, base, o, k)))
						else:
							pic, mg = footwear(W, n, base, o, k)
							q = at.add(pic)
							row.append(None if q is None else (q[0], q[1] - mg, q[2]))
					sets[o] = row
			pic, place = at.close()
			rec["sets"] = {s: [place(q) for q in row] for s, row in sets.items()}
			save("%s_%s.png" % (kind, v["id"]), pic)
			size += pic.nbytes
			out["parts"][kind].append(rec)
			print(kind, v["id"], v["name"], pic.shape)
	at = Atlas()
	legs = {}
	for w in BASES:
		row = []
		for k in keys:
			b = W.b[w]
			f = b.field(k)
			if not painted(k):
				row.append(None)
				continue
			row.append(at.add(np.dstack([b.shade(k), np.where(f < 99, np.clip(f + 100, 1, 198), 0).astype(np.uint8)])))
		legs[w] = row
	pic, place = at.close()
	save("legs.png", pic)
	out["legs"] = {w: [place(q) for q in row] for w, row in legs.items()}
	for t in BASES:
		out["at"]["head"][t] = {}
		out["at"]["legs"][t] = {}
		for h in BASES:
			row = []
			for k in keys:
				r = W.head_for(t, h, k)
				row.append([keys.index(r[0]), int(r[1]), int(r[2])] if r else None)
			out["at"]["head"][t][h] = row
		for p in BASES:
			for q in BASES:
				row = []
				for k in keys:
					if painted(k):
						row.append(None)
						continue
					kp = W.legs_key(k)
					who = W.carrier(p, q, kp)
					dx, dy = W._slide(t, who, k, kp)
					# Whose legs carry it says how high the picture is and where the ground is.
					row.append([keys.index(kp), int(dx), int(dy), BASES.index(who if kp == k else t)])
				out["at"]["legs"][t][p + q] = row
	with open(os.path.join(OUT, "wardrobe.json"), "w", encoding="utf-8", newline="\n") as f:
		f.write(json.dumps(out, separators=(",", ":")).replace('],"', '],\n"'))
	print("%.1f MB raw, all parts" % (size / 1e6))


def swatch(b, k, part=None):
	"""A 12 px square of the picture where the cloth is most even: what the part is made of."""
	m = b.cloth[k] if part is None else b.lab[k] == part
	n = 12 if part != BOOTS else 8
	best = (-1, [0, 0, n, n])
	l = V.lum(b.img[k][..., :3].astype(float))
	for y in range(0, m.shape[0] - n + 1):
		for x in range(0, m.shape[1] - n + 1):
			q = m[y:y + n, x:x + n].sum() - l[y:y + n, x:x + n].std() * 0.3
			if q > best[0]:
				best = (q, [x, y, n, n])
	return best[1]


def save(name, pic):
	mode = {4: "RGBA", 2: "LA"}[pic.shape[2]]
	path = os.path.join(OUT, name)
	Image.fromarray(pic, mode).save(path, optimize=True)
	if not os.path.exists(path + ".import"):
		with open(path + ".import", "w", newline="\n") as f:
			f.write(IMPORT % name)


# ── the same as the game does it, from what was packed ───────────────────────

class Packed:
	def __init__(self):
		self.d = json.load(open(os.path.join(OUT, "wardrobe.json"), encoding="utf-8"))
		self.im = {}

	def atlas(self, name):
		if name not in self.im:
			self.im[name] = np.array(Image.open(os.path.join(OUT, name + ".png")))
		return self.im[name]

	def compose(self, look, k):
		"""`look` four numbers (head, top, pants, boots)."""
		d, i = self.d, self.d["keys"].index(k)
		v = {kind: d["parts"][kind][n] for kind, n in zip(KINDS, look)}
		b = {kind: v[kind]["base"] for kind in KINDS}
		t = b["top"]
		wd, H = d["frames"][t][i][:2]
		mg = 0 if k == "bed" else 12
		at = d["at"]["legs"][t][b["pants"] + b["boots"]][i]
		own = b["pants"] == t and b["boots"] == t
		if at and not own:
			H = d["frames"][BASES[at[3]]][i][1]
		cv = np.zeros((H, wd + 2 * mg, 4), np.uint8)

		def put(kind, piece, dx=0, dy=0):
			if piece is None:
				return
			x, y, w, h, ox, oy = piece
			src = self.atlas("%s_%s" % (kind, v[kind]["id"]))[y:y + h, x:x + w]
			ys, xs = np.nonzero(src[..., 3])
			yy, xx = ys + oy + dy, xs + ox + dx + mg
			ok = (yy >= 0) & (yy < H) & (xx >= 0) & (xx < cv.shape[1])
			cv[yy[ok], xx[ok]] = src[ys[ok], xs[ok]]
		if own:
			put("pants", v["pants"]["sets"]["own"][i])
			put("boots", v["boots"]["sets"]["own"][i])
		elif at:
			kp, dx, dy = at[:3]
			put("pants", v["pants"]["sets"][b["boots"]][kp], dx, dy)
			put("boots", v["boots"]["sets"][b["pants"]][kp], dx, dy)
		elif d["legs"][t][i]:
			x, y, w, h, ox, oy = d["legs"][t][i]
			src = self.atlas("legs")[y:y + h, x:x + w]
			sh, f = src[..., 0], src[..., 1].astype(int) - 100
			cut = 0 if k in SOLES else d["boot_h"][b["boots"]] - d["boot_h"][t]
			ramp = {kind: np.array([[int(c[q:q + 2], 16) for q in (0, 2, 4)] for c in v[kind]["ramp"]], np.uint8) for kind in ("pants", "boots")}
			on = f > -100
			pic = np.zeros((h, w, 4), np.uint8)
			for kind, m in (("boots", on & (f <= cut)), ("pants", on & (f > cut))):
				pic[m, :3] = ramp[kind][sh[m]]
				pic[m, 3] = 255
				if b[kind] == t and v[kind]["sets"]["own"][i]:
					px, py, pw, ph, qx, qy = v[kind]["sets"]["own"][i]
					o = self.atlas("%s_%s" % (kind, v[kind]["id"]))[py:py + ph, px:px + pw]
					ys, xs = np.nonzero(o[..., 3])
					yy, xx = ys + qy - oy, xs + qx - ox
					ok = m[yy, xx]
					pic[yy[ok], xx[ok]] = o[ys[ok], xs[ok]]
			ys, xs = np.nonzero(pic[..., 3])
			cv[ys + oy, xs + ox + mg] = pic[ys, xs]
		kh, dx, dy = d["at"]["head"][t][b["head"]][i] or [i, 0, 0]
		head = v["head"]["sets"]["own"][kh]
		if i in d["behind"][t]:
			put("head", head, dx, dy)
			put("top", v["top"]["sets"]["own"][i])
			return cv
		put("top", v["top"]["sets"]["own"][i])
		put("head", head, dx, dy)
		if head and b["head"] != t:
			V.close_up(cv, (head[4] + dx + mg - 3, head[5] + dy, head[4] + head[2] + dx + mg + 3, head[5] + head[3] + dy + 3))
		put("top", v["top"]["sets"]["over"][i])
		return cv


def proof(n):
	W, D = V.Wardrobe(), Packed()
	rng = np.random.default_rng(3)
	worst = []
	for _i in range(n):
		look = [int(q) for q in rng.integers(0, 4, 4)]
		letters = "".join(BASES[q] for q in look)
		for k in D.d["keys"]:
			a, b = W.compose(letters, k), D.compose(look, k)
			if k == "bed":
				a = a[:, 12:-12]
			a, b = a.astype(int), b.astype(int)
			bad = (np.abs(a[..., :3] - b[..., :3]).max(-1) > 3) & ((a[..., 3] > 0) | (b[..., 3] > 0)) | ((a[..., 3] > 0) != (b[..., 3] > 0))
			worst.append((int(bad.sum()), letters, k))
	worst.sort(reverse=True)
	print("%d pictures, %d not the same; the worst %s" % (len(worst), sum(q[0] > 0 for q in worst), worst[:12]))


def match(folder):
	"""The pictures the game put together (tools/looks_check.tscn -- --dump=DIR) against the same here."""
	D, n, bad = Packed(), 0, []
	for f in sorted(os.listdir(folder)):
		look, name = f[:-4].split(" ")
		k = next(q for q in D.d["keys"] if q.replace("/", "_") == name)
		a = np.array(Image.open(os.path.join(folder, f)).convert("RGBA")).astype(int)
		b = D.compose([int(q) for q in look.split("-")[:4]], k).astype(int)
		n += 1
		if a.shape != b.shape:
			bad.append((9999, f))
			continue
		off = ((np.abs(a[..., :3] - b[..., :3]).max(-1) > 1) & (b[..., 3] > 0)) | ((a[..., 3] > 0) != (b[..., 3] > 0))
		if off.any():
			bad.append((int(off.sum()), f))
	bad.sort(reverse=True)
	print("%d pictures, %d not the same %s" % (n, len(bad), bad[:12]))


def main():
	a = sys.argv[1:]
	if a and a[0] == "pack":
		pack()
	elif a and a[0] == "match":
		match(a[1])
	elif a and a[0] == "proof":
		proof(int(a[1]) if len(a) > 1 else 4)
	else:
		print(__doc__)


if __name__ == "__main__":
	main()
