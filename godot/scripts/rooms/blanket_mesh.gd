extends RefCounted
## A blanket on a bed, as cloth: a flat top, hems hanging over the mattress on three sides
## and its pattern in true size (a box stretched a third of the picture over the bed: the
## check read as a board). `rumple`: folds across it, in metres (half made up).

const CELL := 0.11
const HEM := 0.13          # how far it hangs over the edges
const TILE := 0.62         # metres one picture of the pattern covers


## Lying centred on the origin, `size` = (across the bed, thickness, along it), its hems at
## both sides and at the foot (+Z).
static func make(size: Vector3, rumple := 0.0) -> ArrayMesh:
	var nx := maxi(3, int(ceil(size.x / CELL)))
	var nz := maxi(3, int(ceil(size.z / CELL)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The rows of the cloth laid flat: across it, then along it; a column past the edge hangs.
	var at := func(i: int, j: int) -> Array:
		var x := clampf(float(i) / nx, 0.0, 1.0) * size.x - size.x * 0.5
		var z := clampf(float(j) / nz, 0.0, 1.0) * size.z - size.z * 0.5
		var u := x
		var v := z
		var y := size.y * 0.5 + _fold(x, z, rumple)
		if i < 0 or i > nx:
			var side := -1.0 if i < 0 else 1.0
			u += side * HEM
			y = size.y * 0.5 - HEM + 0.012 * sin(z * 17.0)
			x += side * (0.018 + 0.01 * sin(z * 11.0))
		if j > nz:
			v += HEM
			y = minf(y, size.y * 0.5 - HEM + 0.012 * sin(x * 15.0))
			z += 0.018 + 0.01 * sin(x * 13.0)
		return [Vector3(x, y, z), Vector2(u, v) / TILE]
	for j in range(0, nz + 1):
		for i in range(-1, nx + 1):
			var a: Array = at.call(i, j)
			var b: Array = at.call(i + 1, j)
			var c: Array = at.call(i + 1, j + 1)
			var d: Array = at.call(i, j + 1)
			var n: Vector3 = ((c[0] as Vector3) - (a[0] as Vector3)).cross((b[0] as Vector3) - (d[0] as Vector3)).normalized()
			if n.y < -0.01 or (absf(n.y) <= 0.01 and n.dot(a[0]) < 0.0):
				n = -n
			for p in [a, b, c, a, c, d]:
				st.set_normal(n)
				st.set_uv(p[1])
				st.add_vertex(p[0])
	return st.commit()


## Folds across the bed, in two sizes, none at the head's edge.
static func _fold(x: float, z: float, rumple: float) -> float:
	if rumple <= 0.0:
		return 0.0
	return rumple * (0.6 + 0.4 * sin(z * 21.0 + x * 4.0) + 0.35 * sin(z * 9.0 - x * 7.0 + 1.3))
