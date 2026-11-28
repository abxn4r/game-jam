class_name OnAirDoor
extends Node3D
# The way out. A padded door in the north wall that only breaks if you hit it with
# 3 tapes at DOOR_BREAK_SPEED or more. It slides away once, the first time someone gets close.

var maze: Maze
var col := 4
var broken := false
var dodged := false
var armed := false
var panel: Node3D
var panel_body: StaticBody3D
var _light: StandardMaterial3D
var _bodies: Array[StaticBody3D] = []
var _model: Node3D
var _t := 0.0
var _moving := false
var _shown_broken := false


func setup(m: Maze) -> void:
	maze = m
	col = m.door_col
	name = "OnAirDoor"
	_model = (load("res://assets/models/noclip/on_air_door.glb") as PackedScene).instantiate()
	add_child(_model)
	MatUtil.override_named(_model, "mat_wallpaper", m.mat_paper)
	MatUtil.set_shadows_off(_model)
	panel = _model.find_child("door_panel", true, false)
	_light = MatUtil.flat(Color("#FF2A2A"), 0.3, 0.2)
	MatUtil.override_named(_model, "mat_onair_light", _light)
	var seg := Tuning.CELL + Tuning.WALL_T
	var opening := 2.96
	var side := (seg - opening) * 0.5
	var mesh := MazeMesher.wall(side)
	for s in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.set_surface_override_material(0, m.mat_pad)
		mi.set_surface_override_material(1, m.mat_paper)
		mi.position.x = s * (opening + side) * 0.5
		add_child(mi)
		_bodies.append(_box_body(Vector3(s * (opening + side) * 0.5, 0, 0), Vector3(side, Tuning.WALL_H + 1.0, Tuning.WALL_T + 0.12), false))
	panel_body = _box_body(Vector3.ZERO, Vector3(opening, Tuning.WALL_H + 1.0, Tuning.WALL_T + 0.12), true)
	position = _slot_pos(col)


func _slot_pos(c: int) -> Vector3:
	return Vector3((c - (Tuning.GRID - 1) * 0.5) * Tuning.CELL, 0, -Tuning.GRID * Tuning.CELL * 0.5)


func _box_body(at: Vector3, size: Vector3, is_door: bool) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.BOUNDARY
	b.add_to_group("walls")
	b.set_meta("box_half", Vector2(size.x * 0.5, size.z * 0.5))
	if is_door:
		b.set_meta("door", true)
		b.set_meta("bounce_mult", 1.2)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = Vector3(0, size.y * 0.5, 0)
	b.add_child(cs)
	add_child(b)
	b.position = at
	return b


func world_point() -> Vector3:
	return global_position + Vector3(0, 0.6, 1.5)


## Called by a cat that just hit the panel. Returns true if the door gave way.
func try_break(cat: Cat, speed: float) -> bool:
	if broken:
		return true
	if cat.tapes < Tuning.TAPES_NEEDED or speed < Tuning.DOOR_BREAK_SPEED:
		Events.door_hit.emit(cat, speed, false)
		return false
	show_broken()
	Events.door_hit.emit(cat, speed, true)
	return true


func show_broken() -> void:
	if _shown_broken:
		return
	_shown_broken = true
	broken = true
	if Net.is_host():
		Net.send_world("door_break", [])
	(panel_body.get_child(0) as CollisionShape3D).set_deferred("disabled", true)
	var away := Vector3(randf_range(-2.0, 2.0), 1.5, -9.0)
	var t := panel.create_tween().set_parallel(true)
	t.tween_property(panel, "position", panel.position + away, 0.6).set_ease(Tween.EASE_OUT)
	t.tween_property(panel, "rotation", Vector3(randf_range(-1.2, -0.6), randf_range(-0.6, 0.6), randf_range(-0.8, 0.8)), 0.6)


## Client: follow the host's door.
func net_apply(c: int, is_broken: bool, is_armed: bool) -> void:
	armed = is_armed
	if c != col and not _moving:
		dodge_to(c)
	if is_broken and not broken:
		show_broken()


func set_armed(on: bool) -> void:
	armed = on


func _process(delta: float) -> void:
	_t += delta
	var target := 0.25
	if armed:
		target = 3.5 + 1.5 * sin(_t * 6.0)
	_light.emission_energy_multiplier = lerpf(_light.emission_energy_multiplier, target, 1.0 - exp(-8.0 * delta))


func _physics_process(_delta: float) -> void:
	if broken or dodged or not armed or Net.is_client():
		return
	for c in Game.cats:
		if is_instance_valid(c) and not c.out_of_play and c.tapes >= Tuning.TAPES_NEEDED:
			if c.global_position.distance_to(world_point()) < Tuning.DOOR_DODGE_RANGE:
				dodge()
				return


## "Not so fast." Sinks into the floor and comes back up one cell over.
func dodge() -> void:
	var to := col + (1 if randf() < 0.5 else -1)
	if Net.is_host():
		Net.send_world("door_dodge", [to])
	Events.door_dodged.emit()
	dodge_to(to)


func dodge_to(new_col: int) -> void:
	dodged = true
	_moving = true
	var old := col
	col = new_col
	var t := create_tween()
	t.tween_property(self, "position:y", -Tuning.WALL_H - 0.3, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	t.tween_callback(func() -> void:
		# the grid keeps a wall in both slots (the door counts as a wall for paths), only the visuals swap
		var ow := maze.wall_node("h", old, 0)
		maze._park(ow, false)
		ow.position.y = -Tuning.WALL_H
		ow.create_tween().tween_property(ow, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		maze._park(maze.wall_node("h", col, 0), true)
		maze.door_col = col
		position.x = _slot_pos(col).x)
	t.tween_interval(0.35)
	t.tween_property(self, "position:y", 0.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_callback(func() -> void: _moving = false)
