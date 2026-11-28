class_name RealWorld
extends Node3D
# The real world: an outdoor course at dusk, built in code so it's easy to change.
#
#   z +95 .. +34   MEADOW   rolling grass, a dirt path, trees, rocks, two cats on patrol
#   z +34 ..  +2   RIVER    water you can't touch; stepping tiles (some bob, some sink)
#   z  +2 .. -14   SOUTH BANK  a short breather before the drop
#   z -14 .. -58   CHASM    no ground at all; rock platforms climbing toward the summit
#   z -58 .. -110  SUMMIT   grassy plateau, two more cats, the REALITY STUDIO finish
#
# Movement direction is -Z (the hero starts facing it). Everything is local to this node,
# which sits at y = RW.REAL_Y.

signal checkpoint_reached(index: int)
signal finished

const WATER_Y := -1.8
const RIVER_Z := Vector2(6.0, 30.0)       # z range of the water (banks slope down 4 m either side)
const CHASM_Z := Vector2(-58.0, -14.0)    # z range with no ground
const SUMMIT_Y := 6.0
const X_HALF := 60.0

var checkpoints: Array[Dictionary] = []   # {pos: Vector3 (global), yaw: float, z: float}
var finish_pos := Vector3.ZERO            # global
var mob_homes: Array[Vector3] = []        # global
var tiles: Array[Tile] = []
var _reached := 0
var _done := false
var _noise := FastNoiseLite.new()
var _hero: Hero

var mat_grass: StandardMaterial3D
var mat_dirt: StandardMaterial3D
var mat_rock: StandardMaterial3D
var mat_bark: StandardMaterial3D
var mat_leaf: StandardMaterial3D
var mat_leaf2: StandardMaterial3D


func build(hero: Hero) -> void:
	_hero = hero
	name = "RealWorld"
	position = Vector3(0, RW.REAL_Y, 0)
	_noise.seed = 7
	_noise.frequency = 0.035
	mat_grass = MatUtil.pbr("grass", Color(0.78, 0.86, 0.62), 3.0)
	mat_dirt = MatUtil.pbr("dirt", Color(0.95, 0.88, 0.78), 2.5)
	mat_rock = MatUtil.pbr("rock", Color(0.82, 0.8, 0.78), 3.0, true)
	mat_bark = MatUtil.flat(Color("#4A3322"), 0.95)
	mat_leaf = MatUtil.flat(Color("#3F6B2C"), 0.9)
	mat_leaf2 = MatUtil.flat(Color("#56803A"), 0.9)
	_build_terrain()
	_build_path()
	_build_water()
	_build_river_tiles()
	_build_chasm()
	_build_summit()
	_scatter_trees()
	_scatter_rocks()
	_add_checkpoint(Vector3(0, 0, 88), 0.0)       # 0: start
	_add_checkpoint(Vector3(0, 0, 37), 0.0)       # 1: river bank (dry ground, before the slope)
	_add_checkpoint(Vector3(0, 0, -4), 0.0)       # 2: south bank, before the chasm
	_add_checkpoint(Vector3(0, SUMMIT_Y, -62), 0.0)  # 3: the summit
	for p in [Vector3(-7, 0, 62), Vector3(8, 0, 48), Vector3(-10, SUMMIT_Y, -78), Vector3(9, SUMMIT_Y, -88)]:
		mob_homes.append(to_global(Vector3(p.x, height(p.x, p.z), p.z)))


# ------------------------------------------------------------------ ground shape
## Ground height (local) at x, z. Returns -INF where there's no ground (the chasm).
func height(x: float, z: float) -> float:
	if z > CHASM_Z.x and z < CHASM_Z.y:
		return -INF
	var n := _noise.get_noise_2d(x, z) * 1.6
	# valley sides rise so the course reads as a path through hills
	var side := pow(clampf((absf(x) - 14.0) / 40.0, 0.0, 1.0), 1.6) * 14.0
	var h := n + side
	if z <= CHASM_Z.x:
		h += SUMMIT_Y
	# the river bed
	if z > RIVER_Z.x - 4.0 and z < RIVER_Z.y + 4.0:
		var t := 1.0
		if z < RIVER_Z.x:
			t = (z - (RIVER_Z.x - 4.0)) / 4.0
		elif z > RIVER_Z.y:
			t = ((RIVER_Z.y + 4.0) - z) / 4.0
		h = lerpf(h, -5.0 + n * 0.5, smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0)))
	# flatten the course corridor a bit so walking feels good
	var corridor := 1.0 - smoothstep(4.0, 10.0, absf(x))
	h = lerpf(h, h * 0.35 + (SUMMIT_Y if z <= CHASM_Z.x else 0.0) * 0.65, corridor * 0.6) if z > RIVER_Z.y + 4.0 or z <= CHASM_Z.x else h
	return h


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2.0
	var z0 := -112.0
	var z1 := 100.0
	var xs := int(2.0 * X_HALF / step)
	var zs := int((z1 - z0) / step)
	for iz in zs:
		for ix in xs:
			var x := -X_HALF + ix * step
			var z := z0 + iz * step
			var q := [Vector2(x, z), Vector2(x + step, z), Vector2(x + step, z + step), Vector2(x, z + step)]
			var hs := []
			var ok := true
			for p in q:
				var hh := height(p.x, p.y)
				if hh == -INF:
					ok = false
					break
				hs.append(hh)
			if not ok:
				continue
			for k in [0, 1, 2, 0, 2, 3]:
				var p2: Vector2 = q[k]
				st.set_uv(Vector2(p2.x, p2.y))
				st.add_vertex(Vector3(p2.x, hs[k], p2.y))
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = mat_grass
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.FLOOR
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)
	# cliff faces where the ground stops at the chasm, so it doesn't look like paper
	for zc in [CHASM_Z.y, CHASM_Z.x]:
		var top := 0.0 if zc == CHASM_Z.y else SUMMIT_Y
		var wall := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(X_HALF * 2.0, 40.0, 3.0)
		wall.mesh = bm
		wall.material_override = mat_rock
		wall.position = Vector3(0, top - 20.4, zc + (-1.4 if zc == CHASM_Z.y else 1.4))
		add_child(wall)


func _build_path() -> void:
	# a dirt strip following the ground down the middle of the meadow and the summit
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for seg: Vector2 in [Vector2(RIVER_Z.y + 4.5, 96.0), Vector2(-110.0, CHASM_Z.x - 0.5), Vector2(CHASM_Z.y + 0.5, RIVER_Z.x - 4.5)]:
		var z: float = seg.x
		while z < seg.y:
			var z2 := minf(z + 1.5, seg.y)
			var w1 := 2.2 + sin(z * 0.21) * 0.5
			var w2 := 2.2 + sin(z2 * 0.21) * 0.5
			var c1 := sin(z * 0.06) * 2.5
			var c2 := sin(z2 * 0.06) * 2.5
			var pts := [Vector3(c1 - w1, 0, z), Vector3(c1 + w1, 0, z), Vector3(c2 + w2, 0, z2), Vector3(c2 - w2, 0, z2)]
			for k in [0, 1, 2, 0, 2, 3]:
				var p: Vector3 = pts[k]
				st.set_uv(Vector2(p.x, p.z))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, height(p.x, p.z) + 0.04, p.z))
			z = z2
	var mi := MeshInstance3D.new()
	mi.name = "Path"
	st.generate_tangents()
	mi.mesh = st.commit()
	mi.material_override = mat_dirt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_water() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "River"
	var pm := PlaneMesh.new()
	pm.size = Vector2(X_HALF * 2.0, RIVER_Z.y - RIVER_Z.x + 8.0)
	pm.subdivide_width = 60
	pm.subdivide_depth = 20
	mi.mesh = pm
	mi.position = Vector3(0, WATER_Y, (RIVER_Z.x + RIVER_Z.y) * 0.5)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/rw/water.gdshader")
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# a pale mist far down in the chasm, so falling looks like falling
	var mist := MeshInstance3D.new()
	var mp := PlaneMesh.new()
	mp.size = Vector2(X_HALF * 2.0, CHASM_Z.y - CHASM_Z.x)
	mist.mesh = mp
	var mm := MatUtil.unshaded(Color(0.75, 0.7, 0.85, 0.55))
	mist.material_override = mm
	mist.position = Vector3(0, -11.0, (CHASM_Z.x + CHASM_Z.y) * 0.5)
	add_child(mist)


func is_in_water(global_p: Vector3) -> bool:
	var p := to_local(global_p)
	return p.z > RIVER_Z.x - 1.0 and p.z < RIVER_Z.y + 1.0 and p.y < WATER_Y + 0.15


# ------------------------------------------------------------------ the river crossing
func _build_river_tiles() -> void:
	# zig-zag stepping tiles from bank to bank. S = stone (still), B = bobbing raft, K = sinking
	# gaps are ~1.6 m between tile edges: an easy jump, a hard walk
	var layout := [
		[Vector3(0.0, -0.9, 30.6), "S"], [Vector3(2.0, -0.9, 27.0), "S"], [Vector3(-0.4, -0.8, 23.4), "B"],
		[Vector3(-3.0, -0.9, 19.8), "K"], [Vector3(-0.6, -0.9, 16.2), "S"], [Vector3(2.2, -0.8, 12.6), "B"],
		[Vector3(0.2, -0.9, 9.0), "K"], [Vector3(-1.8, -0.9, 5.4), "S"],
	]
	for e in layout:
		var t := Tile.new()
		t.kind = e[1]
		add_child(t)
		t.setup(e[0], self)
		tiles.append(t)
	# a little wooden jetty on each bank so the start and end of the crossing read clearly
	for z in [34.0, 1.8]:
		var j := _box(Vector3(3.0, 0.4, 3.0), Vector3(0, height(0, z) - 0.05, z), MatUtil.flat(Color("#6B4A2E"), 0.9))
		j.name = "Jetty"


func _box(size: Vector3, at: Vector3, mat: Material, collide: bool = true) -> Node3D:
	var root := StaticBody3D.new() if collide else Node3D.new()
	if collide:
		(root as StaticBody3D).collision_layer = Layers.FLOOR
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		root.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	root.add_child(mi)
	add_child(root)
	root.position = at
	return root


# ------------------------------------------------------------------ the chasm
func _build_chasm() -> void:
	# rock pillars rising from the mist; tops climb from 0 to SUMMIT_Y
	# the first pillar is one jump from the cliff edge at z = CHASM_Z.y
	var steps := [
		Vector3(0.0, 0.0, -16.6), Vector3(2.6, 0.6, -20.4), Vector3(-0.4, 1.2, -24.2), Vector3(-3.4, 1.8, -28.0),
		Vector3(-1.0, 2.6, -31.8), Vector3(2.4, 3.2, -35.6), Vector3(4.2, 3.8, -39.4), Vector3(1.6, 4.4, -43.2),
		Vector3(-1.6, 5.0, -47.0), Vector3(-0.4, 5.6, -50.8), Vector3(0.4, 6.0, -54.6),
	]
	for i in steps.size():
		var top: Vector3 = steps[i]
		var w := 2.4 if i % 3 != 2 else 1.9
		var pillar := _box(Vector3(w, 30.0, w), Vector3(top.x, top.y - 15.0, top.z), mat_rock)
		pillar.name = "Pillar%d" % i
		# grass cap so the landing spot is obvious
		_box(Vector3(w + 0.1, 0.12, w + 0.1), Vector3(top.x, top.y + 0.02, top.z), mat_grass, false)
	# one platform that slides side to side: wait for it
	var mover := Mover.new()
	add_child(mover)
	mover.setup(Vector3(-5.5, 2.2, -29.9), Vector3(5.0, 0, 0), 3.2, mat_rock)


# ------------------------------------------------------------------ the summit and the finish
func _build_summit() -> void:
	var z := -100.0
	finish_pos = to_global(Vector3(0, height(0, z), z))
	var base := Vector3(0, height(0, z), z)
	var frame := MatUtil.flat(Color("#1A1A22"), 0.5)
	# the REALITY STUDIO: a lit doorway standing alone on the hill
	_box(Vector3(0.6, 5.0, 0.6), base + Vector3(-2.6, 2.5, 0), frame)
	_box(Vector3(0.6, 5.0, 0.6), base + Vector3(2.6, 2.5, 0), frame)
	_box(Vector3(5.8, 0.8, 0.8), base + Vector3(0, 5.2, 0), frame)
	var door := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.6, 4.8)
	door.mesh = qm
	door.material_override = MatUtil.unshaded(Color(1.0, 0.97, 0.9))
	door.position = base + Vector3(0, 2.4, 0)
	add_child(door)
	var sign := Label3D.new()
	sign.text = "ON AIR"
	sign.font = UIKit.font("display")
	sign.font_size = 160
	sign.modulate = Color("#FF3B3B")
	sign.outline_size = 24
	sign.outline_modulate = Color(0.1, 0, 0)
	sign.position = base + Vector3(0, 6.6, 0)
	sign.pixel_size = 0.01
	add_child(sign)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#FFE8C8")
	glow.light_energy = 3.0
	glow.omni_range = 14.0
	glow.position = base + Vector3(0, 3.0, 2.0)
	add_child(glow)
	# a beacon you can see from the start
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.2
	cyl.bottom_radius = 1.2
	cyl.height = 120.0
	beam.mesh = cyl
	beam.material_override = MatUtil.unshaded(Color(1.0, 0.9, 0.7, 0.12), true)
	beam.position = base + Vector3(0, 60.0, -1.5)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)


# ------------------------------------------------------------------ scenery
func _scatter_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.3
	trunk.height = 3.2
	var crown_a := SphereMesh.new()
	crown_a.radius = 1.7
	crown_a.height = 3.0
	crown_a.radial_segments = 10
	crown_a.rings = 6
	var crown_b := CylinderMesh.new()
	crown_b.top_radius = 0.0
	crown_b.bottom_radius = 1.6
	crown_b.height = 4.2
	crown_b.radial_segments = 9
	var placed := 0
	var tries := 0
	while placed < 90 and tries < 900:
		tries += 1
		var x := rng.randf_range(-X_HALF + 3.0, X_HALF - 3.0)
		var z := rng.randf_range(-108.0, 96.0)
		if absf(x) < 8.0:
			continue
		var h := height(x, z)
		if h == -INF or (z > RIVER_Z.x - 5.0 and z < RIVER_Z.y + 5.0):
			continue
		var tree := Node3D.new()
		add_child(tree)
		tree.position = Vector3(x, h, z)
		var s := rng.randf_range(0.8, 1.45)
		tree.scale = Vector3.ONE * s
		tree.rotation.y = rng.randf() * TAU
		var t := MeshInstance3D.new()
		t.mesh = trunk
		t.material_override = mat_bark
		t.position.y = 1.6
		tree.add_child(t)
		var pine := rng.randf() < 0.55
		var c := MeshInstance3D.new()
		c.mesh = crown_b if pine else crown_a
		c.material_override = mat_leaf if pine else mat_leaf2
		c.position.y = 4.4 if pine else 4.0
		tree.add_child(c)
		if pine:
			var c2 := MeshInstance3D.new()
			c2.mesh = crown_b
			c2.material_override = mat_leaf
			c2.position.y = 6.0
			c2.scale = Vector3.ONE * 0.7
			tree.add_child(c2)
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WALLS
		var cs := CollisionShape3D.new()
		var cap := CylinderShape3D.new()
		cap.radius = 0.32
		cap.height = 3.2
		cs.shape = cap
		cs.position.y = 1.6
		body.add_child(cs)
		tree.add_child(body)
		placed += 1


func _scatter_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var sm := SphereMesh.new()
	sm.radial_segments = 9
	sm.rings = 5
	for i in 40:
		var x := rng.randf_range(-X_HALF + 4.0, X_HALF - 4.0)
		var z := rng.randf_range(-108.0, 96.0)
		var h := height(x, z)
		if h == -INF or absf(x) < 5.0:
			continue
		var r := rng.randf_range(0.5, 1.6)
		var rock := StaticBody3D.new()
		rock.collision_layer = Layers.WALLS
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = r * 0.8
		cs.shape = sp
		rock.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = mat_rock
		mi.scale = Vector3(r * rng.randf_range(1.0, 1.6), r * rng.randf_range(0.6, 1.0), r * rng.randf_range(1.0, 1.5))
		rock.add_child(mi)
		add_child(rock)
		rock.position = Vector3(x, h + r * 0.2, z)
		rock.rotation.y = rng.randf() * TAU


# ------------------------------------------------------------------ progress
func _add_checkpoint(local_p: Vector3, yaw: float) -> void:
	var y := height(local_p.x, local_p.z)
	checkpoints.append({"pos": to_global(Vector3(local_p.x, y + 0.2, local_p.z)), "yaw": yaw, "z": local_p.z})


func reset_progress() -> void:
	_reached = 0
	_done = false
	for t in tiles:
		t.reset()


func last_checkpoint() -> Dictionary:
	return checkpoints[_reached]


## Where the hero should head next (global), for the HUD arrow.
func next_goal() -> Vector3:
	if _reached + 1 < checkpoints.size():
		return checkpoints[_reached + 1].pos
	return finish_pos


func section_name() -> String:
	return ["THE MEADOW", "THE RIVER", "THE CHASM", "THE SUMMIT"][_reached]


func _physics_process(_delta: float) -> void:
	if _hero == null or _hero.in_backrooms or _done:
		return
	var p := to_local(_hero.global_position)
	for i in range(_reached + 1, checkpoints.size()):
		if p.z < float(checkpoints[i].z) and _hero.is_on_floor():
			_reached = i
			checkpoint_reached.emit(i)
	var f := to_local(finish_pos)
	if Vector2(p.x - f.x, p.z - f.z).length() < 2.4 and absf(p.y - f.y) < 3.0:
		_done = true
		finished.emit()
	# sinking tiles: start sinking a moment after the hero lands on one
	for t in tiles:
		t.check_stand(_hero)


# ------------------------------------------------------------------ moving pieces
class Tile:
	extends AnimatableBody3D
	var kind := "S"
	var home := Vector3.ZERO
	var _t := 0.0
	var _sink_at := -1.0
	var _mesh: MeshInstance3D
	var _rw: RealWorld

	func setup(p: Vector3, rw: RealWorld) -> void:
		_rw = rw
		home = p
		position = p
		collision_layer = Layers.FLOOR
		sync_to_physics = true
		var size := Vector3(2.0, 0.5, 2.0) if kind != "B" else Vector3(2.4, 0.35, 1.8)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		add_child(cs)
		_mesh = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		_mesh.mesh = bm
		match kind:
			"S":
				_mesh.material_override = rw.mat_rock
			"B":
				_mesh.material_override = MatUtil.flat(Color("#7A5534"), 0.85)
			"K":
				_mesh.material_override = MatUtil.flat(Color("#9AA7A0"), 0.7)
		add_child(_mesh)
		_t = randf() * TAU

	func reset() -> void:
		_sink_at = -1.0
		position = home
		visible = true

	func check_stand(h: Hero) -> void:
		if kind != "K" or _sink_at >= 0.0:
			return
		var d := h.global_position - global_position
		if absf(d.x) < 1.15 and absf(d.z) < 1.15 and d.y > 0.0 and d.y < 1.0 and h.is_on_floor():
			_sink_at = Time.get_ticks_msec() / 1000.0 + RW.TILE_SINK_DELAY
			AudioDirector.sfx("squeak", 0.55, -6.0)

	func _physics_process(delta: float) -> void:
		_t += delta
		match kind:
			"B":
				position = home + Vector3(0, sin(_t * 1.6) * 0.35, sin(_t * 0.8) * 0.6)
				rotation.z = sin(_t * 1.3) * 0.05
			"K":
				if _sink_at >= 0.0:
					var now := Time.get_ticks_msec() / 1000.0
					var k := clampf((now - _sink_at) / RW.TILE_SINK_TIME, 0.0, 1.0)
					# shudder first, then go under
					position = home + Vector3(sin(now * 40.0) * 0.03 * (1.0 - k), -k * 2.6, 0)
					if now - _sink_at > RW.TILE_SINK_TIME + 3.0:
						reset()
				else:
					position = home + Vector3(0, sin(_t * 2.0) * 0.04, 0)


class Mover:
	extends AnimatableBody3D
	var a := Vector3.ZERO
	var span := Vector3.ZERO
	var period := 3.0
	var _t := 0.0

	func setup(p: Vector3, travel: Vector3, seconds: float, mat: Material) -> void:
		a = p
		span = travel
		period = seconds
		position = p
		collision_layer = Layers.FLOOR
		sync_to_physics = true
		var size := Vector3(2.4, 0.5, 2.4)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		add_child(mi)

	func _physics_process(delta: float) -> void:
		_t += delta
		position = a + span * (0.5 - 0.5 * cos(_t * TAU / period))
