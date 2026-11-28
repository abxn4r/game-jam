class_name Reject
extends CharacterBody3D
# Cats from cancelled seasons. They walk the maze toward the leader. Touch one and you're
# bounced back to your start, minus a tape. Ram one hard enough and it's flattened for a bit.

var maze: Maze
var def: Dictionary
var speed := Tuning.REJECT_SPEED
var target: Cat
var flat_until := 0.0
var rest_until := 0.0
var _model: Node3D
var _foot := 0.0        # how far the model is lifted so its lowest point sits on the floor
var _stamp: Label3D
var _eye: OmniLight3D
var _steps: AudioStreamPlayer3D
var _path: Array[Vector2i] = []
var _think := 0.0
var _step_t := 0.0
var _t := 0.0
var _rising := true
var hunting := false
var _wander := Vector2i(-1, -1)
var net_id := 0
var _net_pos := Vector3.INF
var _net_yaw := 0.0
var _net_flat := false


## Client: follow the host's Reject.
func net_apply(pos: Vector3, yaw: float, flat: bool, is_hunting: bool) -> void:
	_net_pos = pos
	_net_yaw = yaw
	hunting = is_hunting
	if flat and not _net_flat:
		flatten(null)
	_net_flat = flat
	flat_until = Game.now() + 0.5 if flat else 0.0


func _puppet_step(delta: float) -> void:
	if _net_pos == Vector3.INF:
		return
	var moved := global_position.distance_to(_net_pos)
	global_position = global_position.lerp(_net_pos, 1.0 - exp(-15.0 * delta))
	rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-10.0 * delta))
	if not is_flat() and _model.scale.y < 0.5:
		_model.scale.y = Tuning.CAT_VISUAL_SCALE * 1.05
	if moved > 0.01 and not is_flat():
		_model.position.y = _foot + absf(sin(_t * 7.0)) * 0.12
		_model.rotation.z = sin(_t * 7.0) * 0.09
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.42
			_steps.pitch_scale = randf_range(0.42, 0.5)
			_steps.play()
	var me: Cat = Game.local_cat()
	if me:
		_eye.light_energy = clampf((8.0 - global_position.distance_to(me.global_position)) / 8.0, 0.0, 1.0) * 2.5 if hunting else 0.0


func setup(m: Maze, cat_def: Dictionary, at: Vector3) -> void:
	maze = m
	def = cat_def
	name = "Reject_" + str(def.id)
	add_to_group("rejects")
	collision_layer = Layers.MOBS
	collision_mask = Layers.MOB_MASK
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.62
	cap.height = 2.0
	cs.shape = cap
	cs.position.y = 1.0
	add_child(cs)
	_model = (load(def.glb) as PackedScene).instantiate()
	add_child(_model)
	_model.scale = Vector3.ONE * Tuning.CAT_VISUAL_SCALE * 1.05
	# the GLB origin is mid-body: lift the model so its paws stand on the floor
	_foot = -CatVisual._lowest_point(_model) * Tuning.CAT_VISUAL_SCALE * 1.05
	_model.position.y = _foot
	MatUtil.set_shadows_off(_model)
	var grey := MatUtil.flat(Tuning.REJECT_TINT, 0.95)
	MatUtil.override_except_faces(_model, grey)
	MatUtil.fix_faces(_model, Color(0.62, 0.6, 0.58))
	_stamp = Label3D.new()
	_stamp.text = "CANCELLED"
	_stamp.font = UIKit.font("display")
	_stamp.font_size = 64
	_stamp.modulate = Color("#D3202E")
	_stamp.outline_size = 0
	_stamp.pixel_size = 0.0055
	_stamp.position = Vector3(0, 1.0, 0.62)
	_stamp.rotation.z = deg_to_rad(-14)
	_stamp.double_sided = false
	add_child(_stamp)
	_eye = OmniLight3D.new()
	_eye.light_color = Color(1.0, 0.15, 0.1)
	_eye.light_energy = 0.0
	_eye.omni_range = 4.0
	_eye.position = Vector3(0, 1.1, 0.8)
	add_child(_eye)
	_steps = AudioStreamPlayer3D.new()
	_steps.stream = load("res://assets/audio/sfx/hit_thump.wav")
	_steps.unit_size = 5.0
	_steps.max_distance = 24.0
	_steps.bus = &"SFX"
	add_child(_steps)
	global_position = Vector3(at.x, -1.8, at.z)
	var t := create_tween()
	t.tween_property(self, "global_position:y", 0.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void: _rising = false)


func is_flat() -> bool:
	return Game.now() < flat_until


func flatten(by: Node) -> void:
	if is_flat():
		return
	flat_until = Game.now() + Tuning.REJECT_FLAT_TIME
	var t := _model.create_tween().set_parallel(true)
	t.tween_property(_model, "scale:y", 0.12, 0.12).set_trans(Tween.TRANS_BACK)
	# keep the pancake on the floor (the lift shrinks with the squash)
	t.tween_property(_model, "position:y", _foot * 0.12 / (Tuning.CAT_VISUAL_SCALE * 1.05), 0.12)
	if Net.is_client():
		return
	if by is Cat:
		Game.stat_add(by.slot, "flattened")
	Events.reject_flattened.emit(self, by)


func _physics_process(delta: float) -> void:
	_t += delta
	if Net.is_client():
		if not _rising:
			_puppet_step(delta)
		return
	if _rising:
		return
	if is_flat():
		velocity = Vector3.ZERO
		_eye.light_energy = 0.0
		if flat_until - Game.now() < 0.25 and _model.scale.y < 0.5:
			_model.create_tween().tween_property(_model, "scale:y", Tuning.CAT_VISUAL_SCALE * 1.05, 0.25).set_trans(Tween.TRANS_BACK)
		return
	_pick_target()
	if target == null or Game.now() < rest_until:
		velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
		move_and_slide()
		return
	var here := maze.cell_of(global_position)
	_think -= delta
	if _think <= 0.0:
		_think = 0.3
		_path = maze.path(here, maze.cell_of(target.global_position))
		var was := hunting
		# they only come for you once you're close; otherwise they shuffle around
		hunting = _path.size() > 0 and _path.size() - 1 <= Tuning.REJECT_NOTICE_CELLS
		if hunting and not was:
			_steps.pitch_scale = 0.3
			_steps.play()
		if not hunting and (here == _wander or _wander == Vector2i(-1, -1)):
			var nbs := maze.neighbours(here)
			_wander = nbs[randi() % nbs.size()] if not nbs.is_empty() else here
	var goal := target.global_position
	if hunting:
		var i := _path.find(here)
		if i >= 0 and i + 1 < _path.size():
			goal = maze.cell_center(_path[i + 1])
	else:
		goal = maze.cell_center(_wander) if _wander.x >= 0 else global_position
	var to := goal - global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.05 else Vector3.ZERO
	if not hunting and to.length() < 0.4:
		_wander = Vector2i(-1, -1)
	velocity = velocity.lerp(dir * (speed if hunting else Tuning.REJECT_WANDER_SPEED), 1.0 - exp(-5.0 * delta))
	move_and_slide()
	global_position.y = 0.0
	if velocity.length() > 0.5:
		rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.z), 1.0 - exp(-8.0 * delta))
	# shuffle-walk: a hop and a sway, no skeleton needed
	_model.position.y = _foot + absf(sin(_t * 7.0)) * 0.12
	_model.rotation.z = sin(_t * 7.0) * 0.09
	_step_t -= delta
	if _step_t <= 0.0:
		_step_t = 0.42
		_steps.pitch_scale = randf_range(0.42, 0.5)
		_steps.volume_db = -4.0
		_steps.play()
	var d := global_position.distance_to(target.global_position)
	_eye.light_energy = clampf((8.0 - d) / 8.0, 0.0, 1.0) * 2.5 if hunting else 0.0
	_check_touch()


func _pick_target() -> void:
	var lead := Game.leader_slot()
	var best: Cat = null
	if lead >= 0 and lead < Game.cats.size():
		var c: Cat = Game.cats[lead]
		if _huntable(c):
			best = c
	if best == null:
		var bd := INF
		for c in Game.cats:
			if _huntable(c) and c.global_position.distance_to(global_position) < bd:
				bd = c.global_position.distance_to(global_position)
				best = c
	target = best


func _huntable(c) -> bool:
	return c != null and is_instance_valid(c) and not c.out_of_play and not c.under and c.input_enabled


func _check_touch() -> void:
	for c in Game.cats:
		if not is_instance_valid(c) or c.out_of_play or c.is_invulnerable():
			continue
		var off: Vector3 = c.global_position - global_position
		off.y = 0.0
		if off.length() > Tuning.REJECT_CATCH_DIST:
			continue
		var into: float = -c.pre_vel.dot(off.normalized())
		if into >= Tuning.REJECT_FLATTEN_SPEED:
			flatten(c)
			c.linear_velocity = c.pre_vel.bounce(off.normalized()) * 0.7
			Juice.hitstop(Tuning.HITSTOP_SHORT)
			return
		var served: Cat = null
		if c.last_hit_by != null and is_instance_valid(c.last_hit_by) and Game.now() - c.last_hit_time < Tuning.SERVED_WINDOW:
			served = c.last_hit_by
		rest_until = Game.now() + Tuning.REJECT_COOLDOWN
		Game.stat_add(c.slot, "caught")
		c.drop_tape(off.normalized() * -4.0 + Vector3.UP * 6.0, "CAUGHT")
		Events.caught.emit(c, self, served)
		c.bounce_back()
		return
