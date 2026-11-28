class_name Maze
extends Node3D
# The set. A 9 x 9 grid of cells, generated from a seed, mirrored left/right so both
# spawns are the same distance from the ON AIR door. Rigbot moves the walls at runtime,
# so the grid data here is always the truth and the nodes just follow it.
#
# h[x][z] = wall on the north side of cell (x, z), z goes 0..N (N is the south boundary)
# v[x][z] = wall on the west side of cell (x, z), x goes 0..N (N is the east boundary)

const N := Tuning.GRID
const C := Tuning.CELL
const MODELS := "res://assets/models/"
const MID := (Tuning.GRID - 1) >> 1
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var rng := RandomNumberGenerator.new()
var seed_used := 0
var h: Array = []
var v: Array = []
var h_nodes: Array = []
var v_nodes: Array = []

var spawn_cells: Array[Vector2i] = [Vector2i(0, N - 1), Vector2i(N - 1, N - 1)]
var door_col := MID
var tape_cells: Array[Vector2i] = []
var box_cells: Array[Vector2i] = []
var trap_cells: Array[Vector2i] = []
var trampoline_spots: Array[Vector3] = []

var door: OnAirDoor
var under: FloodedFloor
var floor_body: StaticBody3D
var floor_mesh: MeshInstance3D
var lids: MultiMeshInstance3D
var lid_shapes: Dictionary = {}
var holes: Dictionary = {}          # cell -> {"until": float, "nodes": Array}
var _creaking: Dictionary = {}

var mat_carpet: StandardMaterial3D
var mat_wet: StandardMaterial3D
var mat_paper: StandardMaterial3D
var mat_pad: StandardMaterial3D
var mat_ceiling: StandardMaterial3D
var mat_panel: StandardMaterial3D
var mat_hazard: StandardMaterial3D
var mat_shaft: StandardMaterial3D
var _flash_slots: Array = []
var _lights_on := true
var _flicker := 0.0
var _flicker_t := 0.0
var _ceiling_energy := 2.2
var wet := false
var net_replay := false      # true while the client is replaying an op the host sent


# ------------------------------------------------------------------ build
func build(maze_seed: int) -> void:
	seed_used = maze_seed
	rng.seed = maze_seed
	_make_materials()
	_generate()
	_place_features()
	_build_floor()
	_build_ceiling()
	_build_walls()
	door = OnAirDoor.new()
	add_child(door)
	door.setup(self)
	_build_studio()
	under = FloodedFloor.new()
	add_child(under)
	under.build(self)
	_dress()


func _make_materials() -> void:
	mat_carpet = MatUtil.pbr("carpet", Color(0.86, 0.78, 0.6), 2.2, true)
	mat_wet = MatUtil.pbr("tiles_pool", Color(0.9, 0.97, 1.0), 2.0, true)
	mat_wet = mat_wet.duplicate()
	mat_wet.roughness = 0.25
	mat_wet.metallic_specular = 0.9
	mat_paper = MatUtil.pbr("wallpaper", Color(1.0, 0.9, 0.55), 1.6)
	mat_pad = MatUtil.pbr("padding", Color(0.78, 0.68, 0.42), 0.9)
	mat_ceiling = MatUtil.pbr("ceiling", Color(0.78, 0.74, 0.6), 3.6).duplicate()
	# the fluorescent panels are separate quads; this is the material that flickers
	mat_panel = MatUtil.flat(Color(1.0, 0.97, 0.86), 0.4, _ceiling_energy)
	mat_hazard = MatUtil.flat(Color("#FF7A1A"), 0.6, 1.5)
	mat_shaft = MatUtil.pbr("concrete", Color(0.35, 0.33, 0.3), 2.0)


# ------------------------------------------------------------------ generation
func _generate() -> void:
	h = []
	v = []
	for x in N:
		h.append([])
		for z in N + 1:
			h[x].append(true)
	for x in N + 1:
		v.append([])
		for z in N:
			v[x].append(true)
	var half := MID + 1
	# recursive backtracker over the left half (columns 0..half-1)
	var seen := {}
	var stack: Array[Vector2i] = [spawn_cells[0]]
	seen[spawn_cells[0]] = true
	while not stack.is_empty():
		var cur: Vector2i = stack.back()
		var options: Array[Vector2i] = []
		for d in DIRS:
			var nb: Vector2i = cur + d
			if nb.x >= 0 and nb.x < half and nb.y >= 0 and nb.y < N and not seen.has(nb):
				options.append(nb)
		if options.is_empty():
			stack.pop_back()
			continue
		var nxt: Vector2i = options[rng.randi() % options.size()]
		set_open(cur, nxt, true)
		seen[nxt] = true
		stack.append(nxt)
	# loops, so there's always more than one way round
	for x in half:
		for z in range(1, N):
			if h[x][z] and rng.randf() < Tuning.EXTRA_OPENINGS:
				h[x][z] = false
	for x in range(1, half):
		for z in N:
			if v[x][z] and rng.randf() < Tuning.EXTRA_OPENINGS:
				v[x][z] = false
	# two 2x2 halls per side, room to brawl
	for i in 2:
		var hx := rng.randi_range(0, half - 3)
		var hz := rng.randi_range(1, N - 3)
		h[hx][hz + 1] = false
		h[hx + 1][hz + 1] = false
		v[hx + 1][hz] = false
		v[hx + 1][hz + 1] = false
	# mirror onto the right half
	for x in range(half, N):
		for z in N + 1:
			h[x][z] = h[N - 1 - x][z]
	for x in range(half, N + 1):
		for z in N:
			v[x][z] = v[N - x][z]


func _place_features() -> void:
	var dist := distances(spawn_cells[0])
	var used := {spawn_cells[0]: true, spawn_cells[1]: true, Vector2i(door_col, 0): true}
	# tapes: three far-ish cells on the left (mirrored), two contested ones in the middle column
	var cands: Array[Vector2i] = []
	for x in MID:
		for z in N:
			var c := Vector2i(x, z)
			if not used.has(c) and int(dist.get(c, 0)) >= 6:
				cands.append(c)
	_shuffle(cands)
	var picked: Array[Vector2i] = []
	for c in cands:
		if picked.size() >= 3:
			break
		var ok := true
		for p in picked:
			if absi(p.x - c.x) + absi(p.y - c.y) < 4:
				ok = false
		if ok:
			picked.append(c)
	for c in picked:
		tape_cells.append(c)
		tape_cells.append(Vector2i(N - 1 - c.x, c.y))
		used[c] = true
		used[Vector2i(N - 1 - c.x, c.y)] = true
	var mid := [rng.randi_range(1, MID - 1), rng.randi_range(MID + 1, N - 3)]
	for z in mid:
		tape_cells.append(Vector2i(door_col, z))
		used[Vector2i(door_col, z)] = true
	# prop boxes and loose trapdoor tiles, mirrored pairs
	box_cells = _mirrored_pick(3, used, dist, 3, 14)
	trap_cells = _mirrored_pick(Tuning.RANDOM_TRAPDOORS >> 1, used, dist, 3, 20)


func _mirrored_pick(count: int, used: Dictionary, dist: Dictionary, dmin: int, dmax: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cands: Array[Vector2i] = []
	for x in MID:
		for z in N:
			var c := Vector2i(x, z)
			var d := int(dist.get(c, 0))
			if not used.has(c) and d >= dmin and d <= dmax:
				cands.append(c)
	_shuffle(cands)
	for c in cands:
		if out.size() >= count * 2:
			break
		out.append(c)
		out.append(Vector2i(N - 1 - c.x, c.y))
		used[c] = true
		used[Vector2i(N - 1 - c.x, c.y)] = true
	return out


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


# ------------------------------------------------------------------ grid queries
func cell_center(c: Vector2i) -> Vector3:
	return Vector3((c.x - (N - 1) * 0.5) * C, 0.0, (c.y - (N - 1) * 0.5) * C)


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x / C + N * 0.5)), 0, N - 1), clampi(int(floor(p.z / C + N * 0.5)), 0, N - 1))


func in_maze(p: Vector3) -> bool:
	var e := N * C * 0.5
	return absf(p.x) < e and absf(p.z) < e and p.y > -3.0


func is_open(a: Vector2i, b: Vector2i) -> bool:
	var d := b - a
	if b.x < 0 or b.y < 0 or b.x >= N or b.y >= N:
		return false
	if d == Vector2i(1, 0):
		return not v[a.x + 1][a.y]
	if d == Vector2i(-1, 0):
		return not v[a.x][a.y]
	if d == Vector2i(0, 1):
		return not h[a.x][a.y + 1]
	if d == Vector2i(0, -1):
		return not h[a.x][a.y]
	return false


## Returns [kind, x, z] for the wall between two neighbouring cells.
func wall_between(a: Vector2i, b: Vector2i) -> Array:
	var d := b - a
	if d == Vector2i(1, 0):
		return ["v", a.x + 1, a.y]
	if d == Vector2i(-1, 0):
		return ["v", a.x, a.y]
	if d == Vector2i(0, 1):
		return ["h", a.x, a.y + 1]
	return ["h", a.x, a.y]


func set_open(a: Vector2i, b: Vector2i, open: bool) -> void:
	var w := wall_between(a, b)
	if w[0] == "h":
		h[w[1]][w[2]] = not open
	else:
		v[w[1]][w[2]] = not open


func is_boundary(kind: String, x: int, z: int) -> bool:
	return (kind == "h" and (z == 0 or z == N)) or (kind == "v" and (x == 0 or x == N))


func neighbours(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in DIRS:
		if is_open(c, c + d):
			out.append(c + d)
	return out


func distances(from: Vector2i) -> Dictionary:
	var dist := {from: 0}
	var q: Array[Vector2i] = [from]
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for nb in neighbours(c):
			if not dist.has(nb):
				dist[nb] = int(dist[c]) + 1
				q.append(nb)
	return dist


## Cell path from a to b, both included. Empty if unreachable.
func path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var prev := {a: a}
	var q: Array[Vector2i] = [a]
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		if c == b:
			break
		for nb in neighbours(c):
			if not prev.has(nb):
				prev[nb] = c
				q.append(nb)
	var out: Array[Vector2i] = []
	if not prev.has(b):
		return out
	var c2 := b
	while c2 != a:
		out.push_front(c2)
		c2 = prev[c2]
	out.push_front(a)
	return out


func all_connected() -> bool:
	return distances(Vector2i(0, 0)).size() == N * N


func door_cell() -> Vector2i:
	return Vector2i(door_col, 0)


func door_distance(p: Vector3) -> float:
	return float(distances(door_cell()).get(cell_of(p), 99)) * C


# ------------------------------------------------------------------ floor and trapdoors
func _build_floor() -> void:
	var centres: Array = []
	for x in N:
		for z in N:
			centres.append(cell_center(Vector2i(x, z)))
	floor_mesh = MeshInstance3D.new()
	floor_mesh.name = "Floor"
	floor_mesh.mesh = MazeMesher.floor_frames(centres, C, Tuning.HOLE)
	floor_mesh.material_override = mat_carpet
	add_child(floor_mesh)
	lids = MultiMeshInstance3D.new()
	lids.name = "Lids"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := PlaneMesh.new()
	q.size = Vector2(Tuning.HOLE, Tuning.HOLE)
	mm.mesh = q
	mm.instance_count = N * N
	for i in N * N:
		mm.set_instance_transform(i, Transform3D(Basis(), cell_center(Vector2i(i % N, i / N))))
	lids.multimesh = mm
	lids.material_override = mat_carpet
	add_child(lids)

	floor_body = StaticBody3D.new()
	floor_body.name = "FloorBody"
	floor_body.collision_layer = Layers.FLOOR
	floor_body.collision_mask = 0
	floor_body.add_to_group("floor")
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	floor_body.physics_material_override = pm
	add_child(floor_body)
	var hh := C * 0.5
	var hq := Tuning.HOLE * 0.5
	var ring := (hh - hq)
	for x in N:
		for z in N:
			var o := cell_center(Vector2i(x, z))
			# frame around the trapdoor square
			for s in [[Vector3(0, 0, -(hq + ring * 0.5)), Vector3(C, 0.4, ring)], [Vector3(0, 0, hq + ring * 0.5), Vector3(C, 0.4, ring)],
					[Vector3(-(hq + ring * 0.5), 0, 0), Vector3(ring, 0.4, Tuning.HOLE)], [Vector3(hq + ring * 0.5, 0, 0), Vector3(ring, 0.4, Tuning.HOLE)]]:
				_floor_shape(o + s[0], s[1])
			lid_shapes[Vector2i(x, z)] = _floor_shape(o, Vector3(Tuning.HOLE, 0.4, Tuning.HOLE))


func _floor_shape(centre: Vector3, size: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = centre + Vector3(0, -0.2, 0)
	floor_body.add_child(cs)
	return cs


func set_wet(on: bool) -> void:
	wet = on
	var m := mat_wet if on else mat_carpet
	floor_mesh.material_override = m
	lids.material_override = m


func hole_open(c: Vector2i) -> bool:
	return holes.has(c)


## Drop a floor tile open for `seconds`. `creak` = short warning wobble first.
func open_trapdoor(c: Vector2i, seconds: float, creak: float = 0.0) -> void:
	if holes.has(c) or _creaking.has(c) or c == spawn_cells[0] or c == spawn_cells[1]:
		return
	_send("open_trapdoor", [c, seconds, creak])
	if creak > 0.0:
		_creaking[c] = true
		AudioDirector.sfx("squeak", 0.5, -6.0)
		var t := create_tween()
		var i := c.y * N + c.x
		var base := cell_center(c)
		for k in 4:
			t.tween_callback(func() -> void: lids.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, 0.04 * (1 if k % 2 == 0 else -1)), base + Vector3(0, -0.02, 0))))
			t.tween_interval(creak / 4.0)
		await t.finished
		_creaking.erase(c)
	var idx := c.y * N + c.x
	var centre := cell_center(c)
	lids.multimesh.set_instance_transform(idx, Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), centre + Vector3(0, -50, 0)))
	(lid_shapes[c] as CollisionShape3D).set_deferred("disabled", true)
	var nodes: Array = []
	var shaft := MeshInstance3D.new()
	shaft.mesh = MazeMesher.shaft(Tuning.HOLE, 8.5)
	shaft.material_override = mat_shaft
	add_child(shaft)
	shaft.position = centre
	nodes.append(shaft)
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		add_child(hinge)
		hinge.position = centre + Vector3(side * Tuning.HOLE * 0.5, -0.02, 0)
		var flap := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(Tuning.HOLE * 0.5, 0.05, Tuning.HOLE)
		flap.mesh = bm
		flap.material_override = floor_mesh.material_override
		hinge.add_child(flap)
		flap.position = Vector3(-side * Tuning.HOLE * 0.25, 0, 0)
		hinge.create_tween().tween_property(hinge, "rotation:z", side * -1.45, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		nodes.append(hinge)
	holes[c] = {"until": Game.now() + seconds, "nodes": nodes}
	AudioDirector.sfx("hit_thump", 0.6, -2.0)


func close_trapdoor(c: Vector2i) -> void:
	if not holes.has(c):
		return
	_send("close_trapdoor", [c])
	for n in holes[c].nodes:
		if is_instance_valid(n):
			n.queue_free()
	holes.erase(c)
	var idx := c.y * N + c.x
	lids.multimesh.set_instance_transform(idx, Transform3D(Basis(), cell_center(c)))
	(lid_shapes[c] as CollisionShape3D).set_deferred("disabled", false)


## Host: tell the client's maze to do the same thing. Skipped while replaying the host's ops.
func _send(op: String, args: Array) -> void:
	if not net_replay and Net.is_host():
		Net.send_world(op, args)


## Client: every couple of seconds the host sends the whole grid; snap any wall that disagrees.
func net_fix_walls(hh: Array, vv: Array) -> void:
	for x in N:
		for z in N + 1:
			if bool(hh[x][z]) != bool(h[x][z]) and not (x == door_col and z == 0):
				h[x][z] = bool(hh[x][z])
				_park(h_nodes[x][z], not h[x][z])
	for x in N + 1:
		for z in N:
			if bool(vv[x][z]) != bool(v[x][z]):
				v[x][z] = bool(vv[x][z])
				_park(v_nodes[x][z], not v[x][z])


func _physics_process(_delta: float) -> void:
	if Net.is_client():
		return
	for c in holes.keys():
		if Game.now() > float(holes[c].until):
			close_trapdoor(c)
	# loose tiles: creak, then drop, when a cat rolls over them
	for c in trap_cells:
		if holes.has(c) or _creaking.has(c):
			continue
		for cat in Game.cats:
			if is_instance_valid(cat) and not cat.out_of_play:
				var p: Vector3 = cat.global_position
				var o := cell_center(c)
				if absf(p.x - o.x) < Tuning.HOLE * 0.5 and absf(p.z - o.z) < Tuning.HOLE * 0.5 and p.y < 1.5:
					open_trapdoor(c, Tuning.TRAPDOOR_OPEN, Tuning.TRAPDOOR_CREAK)
					break


# ------------------------------------------------------------------ ceiling and lights
func _build_ceiling() -> void:
	var m := MeshInstance3D.new()
	m.name = "Ceiling"
	var p := PlaneMesh.new()
	var size := N * C + 1.0
	p.size = Vector2(size, size)
	p.flip_faces = true
	m.mesh = p
	var mat := mat_ceiling
	mat.uv1_scale = Vector3(size / 3.6, size / 3.6, 1)
	m.material_override = mat
	m.position.y = Tuning.WALL_H
	add_child(m)
	# two fluorescent panels per cell, a few missing, like a real office ceiling
	var panels := MultiMeshInstance3D.new()
	panels.name = "LightPanels"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := PlaneMesh.new()
	q.size = Vector2(1.2, 0.6)
	q.flip_faces = true
	mm.mesh = q
	var spots: Array[Transform3D] = []
	for x in N:
		for z in N:
			for k in [-1.0, 1.0]:
				if rng.randf() < 0.12:
					continue
				var o := cell_center(Vector2i(x, z)) + Vector3(k * 1.2, Tuning.WALL_H - 0.01, 0)
				spots.append(Transform3D(Basis(), o))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	panels.multimesh = mm
	panels.material_override = mat_panel
	panels.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panels)


func set_lights(on: bool) -> void:
	if on == _lights_on:
		return
	_lights_on = on
	Events.lights.emit(on)


func lights_are_on() -> bool:
	return _lights_on


## 0..1, how often the panels stutter (rises with the act).
func set_flicker(amount: float) -> void:
	_flicker = amount


func _process(delta: float) -> void:
	var target := _ceiling_energy if _lights_on else 0.0
	_flicker_t -= delta
	if _lights_on and _flicker > 0.0 and _flicker_t <= 0.0:
		_flicker_t = randf_range(0.4, 3.0) / _flicker
		if randf() < 0.5 * _flicker:
			mat_panel.emission_energy_multiplier = 0.1
			AudioDirector.sfx("static", randf_range(1.6, 2.2), -26.0)
	mat_panel.emission_energy_multiplier = lerpf(mat_panel.emission_energy_multiplier, target, 1.0 - exp(-9.0 * delta))
	var lit := clampf(mat_panel.emission_energy_multiplier / _ceiling_energy, 0.0, 1.0)
	mat_panel.albedo_color = Color(0.25, 0.25, 0.22).lerp(Color(1.0, 0.97, 0.86), lit)
	if not _flash_slots.is_empty():
		mat_hazard.emission_energy_multiplier = 1.0 + 1.5 * absf(sin(Time.get_ticks_msec() / 90.0))


# ------------------------------------------------------------------ walls
func _build_walls() -> void:
	var seg_len := C + Tuning.WALL_T
	var mesh := MazeMesher.wall(seg_len)
	h_nodes = []
	v_nodes = []
	for x in N:
		h_nodes.append([])
		for z in N + 1:
			var w := _wall_node(mesh, seg_len, is_boundary("h", x, z))
			w.position = Vector3((x - (N - 1) * 0.5) * C, 0, (z - N * 0.5) * C)
			h_nodes[x].append(w)
			if x == door_col and z == 0:
				_park(w, true)
			else:
				_park(w, not h[x][z])
	for x in N + 1:
		v_nodes.append([])
		for z in N:
			var w := _wall_node(mesh, seg_len, is_boundary("v", x, z))
			w.position = Vector3((x - N * 0.5) * C, 0, (z - (N - 1) * 0.5) * C)
			w.rotation.y = PI * 0.5
			w.set_meta("box_half", Vector2(Tuning.WALL_T * 0.5 + 0.06, seg_len * 0.5))
			v_nodes[x].append(w)
			_park(w, not v[x][z])


func _wall_node(mesh: Mesh, seg_len: float, boundary: bool) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = Layers.BOUNDARY if boundary else Layers.WALLS
	b.collision_mask = 0
	b.add_to_group("walls")
	b.set_meta("box_half", Vector2(seg_len * 0.5, Tuning.WALL_T * 0.5 + 0.06))
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(seg_len, Tuning.WALL_H + 1.0, Tuning.WALL_T + 0.12)
	cs.shape = box
	cs.position.y = (Tuning.WALL_H + 1.0) * 0.5
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_surface_override_material(0, mat_pad)
	mi.set_surface_override_material(1, mat_paper)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mi)
	add_child(b)
	return b


## Instantly put a wall up or down (no animation).
func _park(w: AnimatableBody3D, down: bool) -> void:
	w.position.y = -Tuning.WALL_H - 0.2 if down else 0.0
	w.visible = not down
	(w.get_child(0) as CollisionShape3D).disabled = down


func wall_node(kind: String, x: int, z: int) -> AnimatableBody3D:
	return h_nodes[x][z] if kind == "h" else v_nodes[x][z]


func wall_up(kind: String, x: int, z: int) -> bool:
	return h[x][z] if kind == "h" else v[x][z]


## Raise or sink one wall, animated. The grid changes right away so paths update.
func move_wall(kind: String, x: int, z: int, up: bool, seconds: float = 0.9) -> void:
	if wall_up(kind, x, z) == up:
		return
	_send("move_wall", [kind, x, z, up, seconds])
	if kind == "h":
		h[x][z] = up
	else:
		v[x][z] = up
	var w := wall_node(kind, x, z)
	var cs := w.get_child(0) as CollisionShape3D
	w.visible = true
	var t := w.create_tween()
	if up:
		cs.disabled = false
		w.position.y = -Tuning.WALL_H - 0.2
		t.tween_property(w, "position:y", 0.0, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		t.tween_property(w, "position:y", -Tuning.WALL_H - 0.2, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void:
			if not wall_up(kind, x, z):
				w.visible = false
				cs.disabled = true)
	Events.walls_changed.emit([[kind, x, z]])


## Orange pulse on walls that are about to move, so nobody gets surprised unfairly.
func flash_walls(slots: Array, on: bool) -> void:
	_send("flash_walls", [slots, on])
	for s in slots:
		var w := wall_node(s[0], s[1], s[2])
		var mi := w.get_child(1) as MeshInstance3D
		mi.set_surface_override_material(0, mat_hazard if on else mat_pad)
		if on:
			w.visible = true
			if not wall_up(s[0], s[1], s[2]):
				# a wall that's about to rise peeks out of the floor
				w.position.y = -Tuning.WALL_H + 0.25
		elif not wall_up(s[0], s[1], s[2]):
			_park(w, true)
	if on:
		_flash_slots.append_array(slots)
	else:
		_flash_slots.clear()


## Internal walls whose cells are both inside the maze, as [kind, x, z].
func inner_walls() -> Array:
	var out := []
	for x in N:
		for z in range(1, N):
			out.append(["h", x, z])
	for x in range(1, N):
		for z in N:
			out.append(["v", x, z])
	return out


## After walls move: open walls next to cut-off cells until everything is reachable again.
func repair(prefer_near: Vector2i) -> Array:
	var opened := []
	for _i in 20:
		var dist := distances(prefer_near)
		if dist.size() == N * N:
			break
		var best := []
		var best_d := 999
		for x in N:
			for z in N:
				var c := Vector2i(x, z)
				if dist.has(c):
					continue
				for d in DIRS:
					var nb: Vector2i = c + d
					if nb.x >= 0 and nb.y >= 0 and nb.x < N and nb.y < N and dist.has(nb) and int(dist[nb]) < best_d:
						best_d = int(dist[nb])
						best = wall_between(c, nb)
		if best.is_empty():
			break
		move_wall(best[0], best[1], best[2], false)
		opened.append(best)
	return opened


# ------------------------------------------------------------------ turntable
## Rotates the inner walls of a 3x3 block by 90 degrees, like a revolving stage.
func turntable(origin: Vector2i, seconds: float = 1.6) -> void:
	_send("turntable", [origin, seconds])
	var replaying := net_replay
	var slots := []
	for x in range(origin.x, origin.x + 3):
		for z in range(origin.y + 1, origin.y + 3):
			slots.append(["h", x, z])
	for x in range(origin.x + 1, origin.x + 3):
		for z in range(origin.y, origin.y + 3):
			slots.append(["v", x, z])
	var centre := (cell_center(origin) + cell_center(origin + Vector2i(2, 2))) * 0.5
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = centre
	var states := {}
	for s in slots:
		var w := wall_node(s[0], s[1], s[2])
		states[_slot_key(s)] = wall_up(s[0], s[1], s[2])
		w.reparent(pivot, true)
	AudioDirector.sfx("static", 0.5, -8.0)
	var t := pivot.create_tween()
	t.tween_property(pivot, "rotation:y", PI * 0.5, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t.finished
	# hand the walls back to the grid and rotate the data the same way
	var keys := {}
	for s in slots:
		keys[_slot_centre(s)] = s
	var new_states := {}
	for s in slots:
		var p: Vector2 = _slot_centre(s) - Vector2(centre.x, centre.z)
		var r := Vector2(p.y, -p.x) + Vector2(centre.x, centre.z)
		var target = _find_slot(keys, r)
		if target != null:
			new_states[_slot_key(target)] = states[_slot_key(s)]
	for s in slots:
		var w := wall_node(s[0], s[1], s[2])
		w.reparent(self, false)
		w.rotation.y = PI * 0.5 if s[0] == "v" else 0.0
		if s[0] == "h":
			w.position = Vector3((s[1] - (N - 1) * 0.5) * C, 0, (s[2] - N * 0.5) * C)
			h[s[1]][s[2]] = bool(new_states.get(_slot_key(s), false))
		else:
			w.position = Vector3((s[1] - N * 0.5) * C, 0, (s[2] - (N - 1) * 0.5) * C)
			v[s[1]][s[2]] = bool(new_states.get(_slot_key(s), false))
		_park(w, not wall_up(s[0], s[1], s[2]))
	pivot.queue_free()
	# the client gets the host's repairs as wall moves
	if not replaying:
		repair(origin + Vector2i(1, 1))
	Events.walls_changed.emit(slots)


func _slot_key(s: Array) -> String:
	return "%s%d_%d" % [s[0], s[1], s[2]]


func _slot_centre(s: Array) -> Vector2:
	if s[0] == "h":
		return Vector2((s[1] - (N - 1) * 0.5) * C, (s[2] - N * 0.5) * C)
	return Vector2((s[1] - N * 0.5) * C, (s[2] - (N - 1) * 0.5) * C)


func _find_slot(keys: Dictionary, p: Vector2):
	for k in keys:
		if (k as Vector2).distance_to(p) < 0.1:
			return keys[k]
	return null


# ------------------------------------------------------------------ the studio behind the door
func _build_studio() -> void:
	var studio := Node3D.new()
	studio.name = "Studio"
	add_child(studio)
	var z0 := -N * C * 0.5
	var w := C * 3.0
	var d := 9.0
	var white := MatUtil.pbr("tiles_white", Color(1, 1, 1), 1.2, true)
	var plaster := MatUtil.pbr("plaster", Color(1, 1, 1), 2.0, true)
	var floor_mi := MeshInstance3D.new()
	var fp := PlaneMesh.new()
	fp.size = Vector2(w, d)
	floor_mi.mesh = fp
	floor_mi.material_override = white
	floor_mi.position = Vector3(0, 0.0, z0 - d * 0.5)
	studio.add_child(floor_mi)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.FLOOR
	studio.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, 0.4, d)
	cs.shape = bs
	cs.position = Vector3(0, -0.2, z0 - d * 0.5)
	body.add_child(cs)
	for s in [[Vector3(-w * 0.5, 0, z0 - d * 0.5), Vector3(0.3, Tuning.WALL_H, d)], [Vector3(w * 0.5, 0, z0 - d * 0.5), Vector3(0.3, Tuning.WALL_H, d)], [Vector3(0, 0, z0 - d), Vector3(w, Tuning.WALL_H, 0.3)]]:
		var wb := StaticBody3D.new()
		wb.collision_layer = Layers.BOUNDARY
		wb.add_to_group("walls")
		wb.set_meta("box_half", Vector2(s[1].x * 0.5, s[1].z * 0.5))
		var wcs := CollisionShape3D.new()
		var wbs := BoxShape3D.new()
		wbs.size = s[1]
		wcs.shape = wbs
		wcs.position.y = Tuning.WALL_H * 0.5
		wb.add_child(wcs)
		var wall := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s[1]
		wall.mesh = bm
		wall.material_override = plaster
		wall.position.y = Tuning.WALL_H * 0.5
		wb.add_child(wall)
		studio.add_child(wb)
		wb.position = s[0]
	var roof := MeshInstance3D.new()
	var cp := PlaneMesh.new()
	cp.size = Vector2(w, d)
	cp.flip_faces = true
	roof.mesh = cp
	roof.material_override = MatUtil.flat(Color(1, 1, 1), 0.9, 2.5)
	roof.position = Vector3(0, Tuning.WALL_H, z0 - d * 0.5)
	studio.add_child(roof)
	var applause: Node3D = (load(MODELS + "noclip/applause_sign.glb") as PackedScene).instantiate()
	studio.add_child(applause)
	applause.position = Vector3(0, 0, z0 - d + 1.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.97, 0.9)
	light.light_energy = 3.0
	light.omni_range = 10.0
	light.position = Vector3(0, 2.5, z0 - d * 0.5)
	studio.add_child(light)


func studio_point() -> Vector3:
	return Vector3(door.position.x, 0.6, -N * C * 0.5 - 5.0)


# ------------------------------------------------------------------ set dressing
func _dress() -> void:
	var dress := Node3D.new()
	dress.name = "Dressing"
	add_child(dress)
	var busy := {}
	for c in tape_cells + box_cells + trap_cells + spawn_cells:
		busy[c] = true
	busy[door_cell()] = true
	var statics := ["ph_cabinet", "ph_office_desk", "ph_utility_box", "set_flat", "filing_cabinet", "set_flat"]
	var wall_bits := ["ph_wall_clock", "ph_wall_clock", "applause_sign"]
	for x in N:
		for z in N:
			var c := Vector2i(x, z)
			var o := cell_center(c)
			var walls_here: Array[Vector2i] = []
			for d in DIRS:
				if not is_open(c, c + d):
					walls_here.append(d)
			# dead ends get a piece of furniture against the back wall
			if walls_here.size() == 3 and not busy.has(c) and rng.randf() < 0.75:
				var back: Vector2i = walls_here[rng.randi() % walls_here.size()]
				var pick: String = statics[rng.randi() % statics.size()]
				_place_against(dress, pick, o, back)
				busy[c] = true
			elif walls_here.size() >= 1 and rng.randf() < 0.16:
				var back2: Vector2i = walls_here[rng.randi() % walls_here.size()]
				_place_against(dress, wall_bits[rng.randi() % wall_bits.size()], o, back2)
			# CRTs on the floor, facing the corridor, showing nothing
			if not busy.has(c) and rng.randf() < 0.05 and walls_here.size() >= 1:
				_place_against(dress, "ph_crt_tv", o, walls_here[0])
	# physics props: chairs and boxes you can smash around
	var loose := ["ph_plastic_chair", "ph_school_chair", "cardboard_box", "ph_plastic_chair", "wet_floor_sign", "cardboard_box"]
	var placed := 0
	for i in 60:
		if placed >= 10:
			break
		var c := Vector2i(rng.randi_range(0, N - 1), rng.randi_range(0, N - 1))
		if busy.has(c):
			continue
		var off := Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
		if absf(off.x) < Tuning.HOLE * 0.6 and absf(off.z) < Tuning.HOLE * 0.6:
			off.x = signf(off.x + 0.01) * 1.8
		_loose_prop(dress, loose[placed % loose.size()], cell_center(c) + off)
		placed += 1


func _model(model_name: String) -> Node3D:
	var path := MODELS + "props/%s.glb" % model_name
	if not ResourceLoader.exists(path):
		path = MODELS + "noclip/%s.glb" % model_name
	var n: Node3D = (load(path) as PackedScene).instantiate()
	MatUtil.override_named(n, "mat_plywood", MatUtil.pbr("plywood", Color.WHITE, 1.2))
	MatUtil.override_named(n, "mat_wallpaper", mat_paper)
	MatUtil.set_shadows_off(n)
	return n


## Puts a model against the wall on side `d` of a cell, facing into the cell.
func _place_against(parent: Node3D, model_name: String, centre: Vector3, d: Vector2i) -> void:
	var n := _model(model_name)
	parent.add_child(n)
	var out := Vector3(d.x, 0, d.y)
	var gap := C * 0.5 - Tuning.WALL_T * 0.5 - 0.1
	var depth := {"ph_cabinet": 0.35, "ph_office_desk": 0.45, "ph_utility_box": 0.3, "set_flat": 0.08, "filing_cabinet": 0.4, "ph_crt_tv": 0.3, "ph_wall_clock": 0.04, "applause_sign": 0.3, "boom_mic": 1.6}
	var along := Vector3(-out.z, 0, out.x) * rng.randf_range(-0.8, 0.8)
	n.position = centre + out * (gap - float(depth.get(model_name, 0.3))) + along
	# models face +Z; turn them to face away from the wall
	n.rotation.y = atan2(-out.x, -out.z)
	if model_name == "ph_wall_clock":
		n.position.y = 2.1
	elif model_name == "set_flat":
		# flats show their braced back to the corridor: it's the wrong side of the set
		n.rotation.y += PI
	elif model_name == "applause_sign" or model_name == "boom_mic":
		n.position = centre + along * 0.3
		n.rotation.y = atan2(out.x, out.z) + PI * 0.5
	n.rotation.y += rng.randf_range(-0.05, 0.05)


func _loose_prop(parent: Node3D, model_name: String, pos: Vector3) -> void:
	var body := RigidBody3D.new()
	body.add_to_group("props")
	body.collision_layer = Layers.PROPS
	body.collision_mask = Layers.PROP_MASK
	body.mass = 2.0 if model_name == "cardboard_box" else 3.0
	body.linear_damp = 0.8
	body.angular_damp = 1.0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.35
	body.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.6, 0.65, 0.6) if model_name == "cardboard_box" or model_name == "wet_floor_sign" else Vector3(0.55, 0.9, 0.55)
	cs.shape = b
	cs.position.y = b.size.y * 0.5
	body.add_child(cs)
	var vis := _model(model_name)
	body.add_child(vis)
	parent.add_child(body)
	body.global_position = pos
	body.rotation.y = rng.randf_range(0, TAU)
