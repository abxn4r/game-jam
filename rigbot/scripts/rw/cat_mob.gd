class_name CatMob
extends CharacterBody3D
# A meme cat as an enemy. Outdoors it guards a spot and chases you if you come close.
# In the Backrooms it's a grey "Reject" that hunts you through the maze with BFS.
# Touching the hero emits `caught`; the game decides what that means.

signal caught(mob: CatMob)

var backrooms := false
var home := Vector3.ZERO
var hero: Hero
var maze: Maze
var speed := RW.MOB_OUTDOOR_SPEED
var _model: Node3D
var _foot := 0.0
var _t := 0.0
var _think := 0.0
var _path: Array[Vector2i] = []
var _cool := 0.0
var _eye: OmniLight3D
var _steps: AudioStreamPlayer3D
var _step_t := 0.0
var _wander_to := Vector3.ZERO


func setup(def: Dictionary, at: Vector3, target: Hero, in_backrooms: bool, the_maze: Maze = null) -> void:
	backrooms = in_backrooms
	hero = target
	maze = the_maze
	home = at
	_wander_to = at
	speed = RW.MOB_BACKROOMS_SPEED if backrooms else RW.MOB_OUTDOOR_SPEED
	collision_layer = Layers.MOBS
	collision_mask = Layers.FLOOR | Layers.WALLS | Layers.BOUNDARY
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.6
	cs.shape = cap
	cs.position.y = 0.8
	add_child(cs)
	_model = (load(def.glb) as PackedScene).instantiate()
	add_child(_model)
	var s := Tuning.CAT_VISUAL_SCALE * RW.MOB_SCALE
	_model.scale = Vector3.ONE * s
	_foot = -CatVisual._lowest_point(_model) * s
	_model.position.y = _foot
	MatUtil.fix_faces(_model)
	if backrooms:
		MatUtil.override_except_faces(_model, MatUtil.flat(Tuning.REJECT_TINT, 0.95))
		MatUtil.fix_faces(_model, Color(0.62, 0.6, 0.58))
	_eye = OmniLight3D.new()
	_eye.light_color = Color("#FF2A2A")
	_eye.light_energy = 0.0
	_eye.omni_range = 4.0
	_eye.position = Vector3(0, 1.6, 0.4)
	add_child(_eye)
	_steps = AudioStreamPlayer3D.new()
	_steps.stream = load("res://assets/audio/sfx/hit_thump.wav")
	_steps.volume_db = -8.0
	_steps.max_distance = 22.0
	add_child(_steps)
	global_position = at


func _physics_process(delta: float) -> void:
	if hero == null or not is_inside_tree():
		return
	_t += delta
	_cool -= delta
	var same_world := hero.in_backrooms == backrooms
	var to_hero := hero.global_position - global_position
	to_hero.y = 0.0
	var dist := to_hero.length()
	var hunting := same_world and (backrooms or dist < RW.MOB_OUTDOOR_NOTICE) and hero.input_enabled
	var goal := global_position
	if hunting:
		goal = hero.global_position
		if backrooms and maze:
			_think -= delta
			if _think <= 0.0:
				_think = 0.3
				_path = maze.path(maze.cell_of(global_position), maze.cell_of(hero.global_position))
			var here := maze.cell_of(global_position)
			var i := _path.find(here)
			if i >= 0 and i + 1 < _path.size():
				goal = maze.cell_center(_path[i + 1])
	else:
		# outdoors: amble around home; in the Backrooms: drift
		if global_position.distance_to(_wander_to) < 1.0:
			_wander_to = home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		goal = _wander_to
	var dir := goal - global_position
	dir.y = 0.0
	var want := dir.normalized() * (speed if hunting else speed * 0.4) if dir.length() > 0.2 else Vector3.ZERO
	velocity.x = lerpf(velocity.x, want.x, 1.0 - exp(-6.0 * delta))
	velocity.z = lerpf(velocity.z, want.z, 1.0 - exp(-6.0 * delta))
	if backrooms:
		velocity.y = 0.0
	elif not is_on_floor():
		velocity.y -= RW.GRAVITY * delta
	move_and_slide()
	if backrooms:
		global_position.y = 0.0
	if Vector2(velocity.x, velocity.z).length() > 0.4:
		rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.z), 1.0 - exp(-8.0 * delta))
		_model.position.y = _foot + absf(sin(_t * 7.0)) * 0.12
		_model.rotation.z = sin(_t * 7.0) * 0.08
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.42
			_steps.pitch_scale = randf_range(0.42, 0.5)
			_steps.play()
	_eye.light_energy = clampf((9.0 - dist) / 9.0, 0.0, 1.0) * 2.5 if hunting else 0.0
	if hunting and dist < RW.MOB_CATCH and _cool <= 0.0 and absf(hero.global_position.y - global_position.y) < 1.6:
		_cool = 4.0
		caught.emit(self)


func danger_to(h: Hero) -> float:
	if h.in_backrooms != backrooms:
		return 99.0
	return global_position.distance_to(h.global_position)
