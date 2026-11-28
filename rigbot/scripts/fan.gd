class_name Fan
extends Node3D
# "Meet my biggest fan." A cardboard cutout that only moves when no player's camera
# can see it. In the dark it doesn't care whether you're looking.

var maze: Maze
var active := false
var target: Cat
var _model: Node3D
var _path: Array[Vector2i] = []
var _think := 0.0
var _cool := 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var net_target := Vector3.ZERO
var net_yaw := 0.0


func setup(m: Maze) -> void:
	maze = m
	name = "TheFan"
	_model = (load("res://assets/models/props/cutout.glb") as PackedScene).instantiate()
	add_child(_model)
	_model.scale = Vector3.ONE * 1.1
	MatUtil.fix_faces(_model)
	MatUtil.set_shadows_off(_model)
	_ray.collision_mask = Layers.WALLS | Layers.BOUNDARY
	visible = false


func wake(at: Vector3) -> void:
	active = true
	visible = true
	global_position = Vector3(at.x, 0, at.z)


func sleep() -> void:
	active = false
	visible = false


func _physics_process(delta: float) -> void:
	if not active:
		return
	if Net.is_client():
		# it only ever moves when you can't see it, so snapping is fine (and creepier)
		global_position = net_target
		rotation.y = net_yaw
		return
	_cool -= delta
	target = _pick_target()
	if target == null:
		return
	if maze.lights_are_on() and _seen():
		return
	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		_path = maze.path(maze.cell_of(global_position), maze.cell_of(target.global_position))
	var goal := target.global_position
	var here := maze.cell_of(global_position)
	var i := _path.find(here)
	if i >= 0 and i + 1 < _path.size():
		goal = maze.cell_center(_path[i + 1])
	var to := goal - global_position
	to.y = 0.0
	if to.length() > 0.05:
		global_position += to.normalized() * minf(Tuning.FAN_SPEED * delta, to.length())
	var face := target.global_position - global_position
	rotation.y = atan2(face.x, face.z)
	var d := Vector2(face.x, face.z).length()
	if d < Tuning.FAN_TOUCH and _cool <= 0.0 and not target.is_invulnerable():
		_cool = 6.0
		Events.fan_touched.emit(target)
		target.drop_tape(Vector3(randf_range(-3, 3), 6.0, randf_range(-3, 3)), "THE FAN")
		target.lock_input(0.8)
		target.invuln_until = Game.now() + 2.0
		_vanish()


func _pick_target() -> Cat:
	var best: Cat = null
	var bd := INF
	for c in Game.cats:
		if not is_instance_valid(c) or c.out_of_play or c.under:
			continue
		if not Game.is_human(c.slot) and Game.mode != Game.Mode.ATTRACT:
			continue
		var d: float = c.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = c
	return best


func _seen() -> bool:
	var space := get_world_3d().direct_space_state
	for cam in Game.viewers:
		if not is_instance_valid(cam):
			continue
		for hgt in [0.4, 1.0, 1.7]:
			var p := global_position + Vector3(0, hgt, 0)
			if not cam.is_position_in_frustum(p):
				continue
			if cam.global_position.distance_to(p) > 46.0:
				continue
			_ray.from = cam.global_position
			_ray.to = p
			if space.intersect_ray(_ray).is_empty():
				return true
	return false


## Leaves while nobody's looking. Ends up somewhere far.
func _vanish() -> void:
	var far := maze.cell_center(Vector2i(randi() % Tuning.GRID, randi() % Tuning.GRID))
	for i in 12:
		var c := Vector2i(randi() % Tuning.GRID, randi() % Tuning.GRID)
		var p := maze.cell_center(c)
		if target and p.distance_to(target.global_position) > 18.0:
			far = p
			break
	global_position = far + Vector3(1.6, 0, 1.6)
