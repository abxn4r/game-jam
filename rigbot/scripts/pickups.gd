class_name Pickups
extends Node3D
# Tapes and prop boxes. Tapes knocked loose fly out of the cat and land in the same cell.

var maze: Maze
var tapes: Array = []
var boxes: Array = []
var _tape_scene: PackedScene
var _box_scene: PackedScene
var _next_id := 0


func build(m: Maze) -> void:
	maze = m
	name = "Pickups"
	_tape_scene = load("res://assets/models/noclip/tape.glb")
	_box_scene = load("res://assets/models/props/mystery_box.glb")
	for c in m.tape_cells:
		spawn_tape(m.cell_center(c) + _offset_from_hole(c), Vector3.ZERO, null)
	for c in m.box_cells:
		var b := PropBox.new()
		add_child(b)
		b.setup(_box_scene, m.cell_center(c) + _offset_from_hole(c))
		boxes.append(b)


## Things sit next to the trapdoor square, never on it.
func _offset_from_hole(c: Vector2i) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(c) + maze.seed_used
	var a := rng.randf() * TAU
	return Vector3(cos(a), 0, sin(a)) * (Tuning.HOLE * 0.5 + 0.7)


func spawn_tape(at: Vector3, fling: Vector3, dropped_by: Cat, id: int = -1) -> Tape:
	var t := Tape.new()
	t.net_id = _next_id if id < 0 else id
	_next_id = maxi(_next_id, t.net_id) + 1
	add_child(t)
	t.setup(_tape_scene, at, fling, dropped_by, maze)
	tapes.append(t)
	t.tree_exited.connect(func() -> void: tapes.erase(t))
	return t


## Client: make the tapes and boxes match the host's.
func apply_snapshot(list: Array, box_ready: Array) -> void:
	var seen := {}
	for e in list:
		var id := int(e[0])
		seen[id] = true
		var found: Tape = null
		for t in tapes:
			if is_instance_valid(t) and t.net_id == id:
				found = t
				break
		if found == null:
			found = spawn_tape(e[1], Vector3.ZERO, null, id)
		found.net_target = e[1]
	for t in tapes.duplicate():
		if is_instance_valid(t) and not seen.has(t.net_id):
			t.queue_free()
	for i in mini(box_ready.size(), boxes.size()):
		boxes[i].net_ready(bool(box_ready[i]))


func nearest_box(p: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for b in boxes:
		if b.ready_to_take() and p.distance_to(b.global_position) < bd:
			bd = p.distance_to(b.global_position)
			best = b.global_position
	return best


## Somewhere random in the maze that isn't a hole and isn't next to a Reject.
func safe_drop_point(cat: Cat) -> Vector3:
	var best := maze.cell_center(maze.spawn_cells[cat.slot])
	for i in 30:
		var c := Vector2i(randi() % Tuning.GRID, randi() % Tuning.GRID)
		if maze.hole_open(c) or maze.trap_cells.has(c):
			continue
		var p := maze.cell_center(c) + _offset_from_hole(c)
		var ok := true
		for r in get_tree().get_nodes_in_group("rejects"):
			if r.global_position.distance_to(p) < 9.0:
				ok = false
		if ok:
			return p
	return best


# ------------------------------------------------------------------ tape
class Tape:
	extends Area3D
	var vel := Vector3.ZERO
	var flying := false
	var dropped_by: Cat
	var block_until := 0.0
	var maze: Maze
	var _model: Node3D
	var _glow: MeshInstance3D
	var _t := 0.0
	var _rest_y := 0.75
	var _cell_centre := Vector3.ZERO
	var net_id := 0
	var net_target := Vector3.INF

	func setup(scene: PackedScene, at: Vector3, fling: Vector3, by: Cat, m: Maze) -> void:
		maze = m
		collision_layer = 0
		collision_mask = Layers.CATS
		monitoring = true
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.9
		cs.shape = sp
		add_child(cs)
		_model = scene.instantiate()
		add_child(_model)
		_model.scale = Vector3.ONE * 1.15
		_model.position.y = -0.18
		MatUtil.set_shadows_off(_model)
		var label := MatUtil.flat(Color("#EFE6CC"), 0.8, 0.6)
		MatUtil.override_named(_model, "mat_tape_label", label)
		_glow = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.2, 2.2)
		_glow.mesh = q
		_glow.material_override = MatUtil.glow("light_01", Color(1.0, 0.85, 0.45, 0.45))
		add_child(_glow)
		global_position = at
		_rest_y = (Tuning.UNDER_Y if at.y < -4.0 else 0.0) + 0.75
		_cell_centre = m.cell_center(m.cell_of(at))
		dropped_by = by
		if by != null:
			block_until = Game.now() + 1.0
			vel = fling
			flying = true
		body_entered.connect(_on_body)

	func available_for(cat: Cat) -> bool:
		return not flying and (cat != dropped_by or Game.now() > block_until) and cat.tapes < Tuning.TAPES_NEEDED

	func _physics_process(delta: float) -> void:
		_t += delta
		if Net.is_client():
			if net_target != Vector3.INF:
				global_position = global_position.lerp(net_target, 1.0 - exp(-15.0 * delta))
			_model.position.y = -0.18 + sin(_t * 2.4) * 0.08
			_model.rotation.y += delta * 1.6
			return
		if flying:
			vel.y -= 22.0 * delta
			var p := global_position + vel * delta
			# stay inside the cell it was dropped in, so it never ends up in a wall
			var lim := Tuning.CELL * 0.5 - 0.7
			p.x = clampf(p.x, _cell_centre.x - lim, _cell_centre.x + lim)
			p.z = clampf(p.z, _cell_centre.z - lim, _cell_centre.z + lim)
			if p.y <= _rest_y and vel.y < 0.0:
				p.y = _rest_y
				flying = false
			global_position = p
		else:
			_model.position.y = -0.18 + sin(_t * 2.4) * 0.08
		_model.rotation.y += delta * 1.6
		if not flying:
			for b in get_overlapping_bodies():
				_on_body(b)

	func _on_body(b: Node) -> void:
		if is_queued_for_deletion() or not (b is Cat) or Net.is_client():
			return
		var cat := b as Cat
		if cat.out_of_play or not available_for(cat):
			return
		cat.add_tape()
		Events.tape_picked.emit(cat, self)
		queue_free()


# ------------------------------------------------------------------ prop box
class PropBox:
	extends Area3D
	var _model: Node3D
	var _back_at := 0.0
	var _t := 0.0

	func setup(scene: PackedScene, at: Vector3) -> void:
		collision_layer = 0
		collision_mask = Layers.CATS
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.95
		cs.shape = sp
		add_child(cs)
		_model = scene.instantiate()
		add_child(_model)
		_model.scale = Vector3.ONE * 0.8
		MatUtil.set_shadows_off(_model)
		global_position = at
		body_entered.connect(_on_body)

	func ready_to_take() -> bool:
		return Game.now() >= _back_at

	func net_ready(on: bool) -> void:
		_back_at = 0.0 if on else INF

	func _process(delta: float) -> void:
		_t += delta
		_model.visible = ready_to_take()
		_model.rotation.y += delta * 0.9
		_model.position.y = 0.1 + absf(sin(_t * 3.0)) * 0.12

	func _physics_process(_delta: float) -> void:
		if ready_to_take() and not Net.is_client():
			for b in get_overlapping_bodies():
				_on_body(b)

	func _on_body(b: Node) -> void:
		if not (b is Cat) or not ready_to_take() or Net.is_client():
			return
		var cat := b as Cat
		if cat.item != "" or cat.out_of_play:
			return
		_back_at = Game.now() + Tuning.PROP_RESPAWN
		cat.item = Items.roll(cat)
		Game.stat_add(cat.slot, "items")
		Events.item_got.emit(cat, cat.item)
