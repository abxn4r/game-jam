class_name MazeMesher
extends RefCounted
# Builds the maze geometry in code: walls, floor frames, shafts. UVs are in metres,
# so a material's `tile` setting means the same thing on every surface.

static var _walls: Dictionary = {}


## Axis-aligned box from `lo` to `hi`. `faces` filters which sides get drawn (default all).
static func box(st: SurfaceTool, lo: Vector3, hi: Vector3, faces: Array = ["+x", "-x", "+y", "-y", "+z", "-z"]) -> void:
	var c := [
		Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z),
		Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
	]
	if faces.has("-z"):
		_quad(st, c[1], c[0], c[3], c[2], Vector3.FORWARD)
	if faces.has("+z"):
		_quad(st, c[4], c[5], c[6], c[7], Vector3.BACK)
	if faces.has("-x"):
		_quad(st, c[0], c[4], c[7], c[3], Vector3.LEFT)
	if faces.has("+x"):
		_quad(st, c[5], c[1], c[2], c[6], Vector3.RIGHT)
	if faces.has("+y"):
		_quad(st, c[7], c[6], c[2], c[3], Vector3.UP)
	if faces.has("-y"):
		_quad(st, c[0], c[1], c[5], c[4], Vector3.DOWN)


## Quad a-b-c-d counter-clockwise seen from outside, normal `n`. UV = metres in the face plane.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	var pts := [a, b, c, d]
	var uvs := []
	for p in pts:
		uvs.append(_uv(p, n))
	for i in [0, 2, 1, 0, 3, 2]:
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


static func _uv(p: Vector3, n: Vector3) -> Vector2:
	if absf(n.y) > 0.5:
		return Vector2(p.x, p.z)
	if absf(n.x) > 0.5:
		return Vector2(p.z * signf(n.x), -p.y)
	return Vector2(-p.x * signf(n.z), -p.y)


## One wall segment along X, centred on the origin, sitting on y = 0.
## Surface 0 = padded band, surface 1 = wallpaper.
static func wall(length: float) -> ArrayMesh:
	var key := snappedf(length, 0.01)
	if _walls.has(key):
		return _walls[key]
	var t := Tuning.WALL_T
	var hl := length * 0.5
	var mesh := ArrayMesh.new()
	var pad := SurfaceTool.new()
	pad.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := t * 0.5 + 0.06
	box(pad, Vector3(-hl, 0.0, -pt), Vector3(hl, Tuning.PAD_H, pt), ["+x", "-x", "+y", "+z", "-z"])
	pad.generate_tangents()
	pad.commit(mesh)
	var paper := SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(paper, Vector3(-hl, Tuning.PAD_H, -t * 0.5), Vector3(hl, Tuning.WALL_H, t * 0.5), ["+x", "-x", "+z", "-z"])
	paper.generate_tangents()
	paper.commit(mesh)
	_walls[key] = mesh
	return mesh


## The floor of every cell except the trapdoor square in the middle, merged into one mesh.
static func floor_frames(cells: Array, cell: float, hole: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := cell * 0.5
	var q := hole * 0.5
	for c in cells:
		var o: Vector3 = c
		var strips := [
			[Vector2(-h, -h), Vector2(h, -q)],
			[Vector2(-h, q), Vector2(h, h)],
			[Vector2(-h, -q), Vector2(-q, q)],
			[Vector2(q, -q), Vector2(h, q)],
		]
		for s in strips:
			var lo: Vector2 = s[0]
			var hi: Vector2 = s[1]
			box(st, Vector3(o.x + lo.x, -0.05, o.z + lo.y), Vector3(o.x + hi.x, 0.0, o.z + hi.y), ["+y"])
	st.generate_tangents()
	return st.commit()


## Open-ended square chute under a trapdoor, so the hole doesn't show the void.
static func shaft(hole: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := hole * 0.5
	var lo := Vector3(-q, -depth, -q)
	var hi := Vector3(q, 0.0, q)
	# the four sides facing inward (same corners as box(), opposite winding)
	_quad(st, Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3.BACK)
	_quad(st, Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3.FORWARD)
	_quad(st, Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, lo.y, lo.z), Vector3.RIGHT)
	_quad(st, Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3.LEFT)
	st.generate_tangents()
	return st.commit()
