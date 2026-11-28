class_name Hero
extends CharacterBody3D
# The playable human. Walks, runs (SHIFT) and jumps (SPACE). W/S move, A/D turn, the mouse
# can also turn the camera. The model is a rigged low-poly character with Idle/Walk/Run clips.

signal fell_out
signal landed

var cam_yaw := 0.0                  # the camera's heading; movement is relative to it
var in_backrooms := false
var input_enabled := true
var speed_mult := 1.0
var model: Node3D
var anim: AnimationPlayer
var _coyote := 0.0
var _buffer := 0.0
var _was_on_floor := true
var _current_anim := ""
var _face_yaw := 0.0
var _mouse_dx := 0.0
var platform_vel := Vector3.ZERO     # set by moving tiles we stand on


func _ready() -> void:
	collision_layer = Layers.CATS
	collision_mask = Layers.FLOOR | Layers.WALLS | Layers.BOUNDARY | Layers.PROPS
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RW.HERO_RADIUS
	cap.height = RW.HERO_HEIGHT
	cs.shape = cap
	cs.position.y = RW.HERO_HEIGHT * 0.5
	add_child(cs)
	model = (load("res://assets/models/hero/hero.glb") as PackedScene).instantiate()
	add_child(model)
	# the character's colours live in its vertex colours; Godot's default material ignores them
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.8
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = skin
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		for n in ["Idle", "Walk", "Run"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_play("Idle")
	# a soft warm light that follows you: it's what you see by in the dark Backrooms
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.9, 0.75)
	l.light_energy = 0.0
	l.omni_range = 7.0
	l.position = Vector3(0, 2.2, 0)
	l.name = "Lamp"
	add_child(l)


func set_lamp(on: bool) -> void:
	var l := get_node("Lamp") as OmniLight3D
	l.light_energy = 1.1 if on else 0.0
	l.shadow_enabled = on and RW.HIGH_QUALITY


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_dx += (event as InputEventMouseMotion).relative.x


func forward() -> Vector3:
	return Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))


func _physics_process(delta: float) -> void:
	var turn := 0.0
	var move := 0.0
	var want_run := false
	if input_enabled:
		turn = Input.get_action_strength("right") - Input.get_action_strength("left")
		move = Input.get_action_strength("up") - Input.get_action_strength("down")
		want_run = Input.is_action_pressed("sprint")
		if Input.is_action_just_pressed("jump"):
			_buffer = RW.JUMP_BUFFER
	cam_yaw -= turn * RW.TURN_SPEED * delta + _mouse_dx * RW.MOUSE_SENS
	_mouse_dx = 0.0

	var top := (RW.RUN_SPEED if want_run else RW.WALK_SPEED) * speed_mult
	var wish := forward() * move * top
	var on_floor := is_on_floor()
	var accel := RW.ACCEL if on_floor else RW.AIR_ACCEL
	var hv := Vector3(velocity.x, 0, velocity.z)
	hv = hv.move_toward(wish + Vector3(platform_vel.x, 0, platform_vel.z), accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	if on_floor:
		_coyote = RW.COYOTE_TIME
	else:
		_coyote -= delta
		velocity.y -= RW.GRAVITY * delta
	_buffer -= delta
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = RW.JUMP_VELOCITY
		_buffer = 0.0
		_coyote = 0.0
		AudioDirector.sfx("slam_whoosh", 1.25, -10.0)
	move_and_slide()
	if is_on_floor() and not _was_on_floor:
		landed.emit()
		AudioDirector.sfx("hit_thump", 1.3, -14.0)
	_was_on_floor = is_on_floor()

	# face where we're going
	var flat := Vector3(velocity.x - platform_vel.x, 0, velocity.z - platform_vel.z)
	if flat.length() > 0.4:
		_face_yaw = lerp_angle(_face_yaw, atan2(flat.x, flat.z), 1.0 - exp(-12.0 * delta))
	model.rotation.y = _face_yaw

	# animation
	var spd := flat.length()
	if not is_on_floor():
		_play("Run", 0.55)
	elif spd > RW.WALK_SPEED * speed_mult + 0.5:
		_play("Run", clampf(spd / RW.RUN_SPEED, 0.7, 1.3))
	elif spd > 0.4:
		_play("Walk", clampf(spd / RW.WALK_SPEED, 0.6, 1.3))
	else:
		_play("Idle")

	if not in_backrooms and global_position.y < RW.REAL_Y + RW.FALL_LIMIT:
		fell_out.emit()


func _play(n: String, speed: float = 1.0) -> void:
	if anim == null or not anim.has_animation(n):
		return
	if _current_anim != n:
		anim.play(n, 0.18)
		_current_anim = n
	anim.speed_scale = speed


## Put the hero somewhere instantly, facing `yaw_toward` (camera heading).
func place(at: Vector3, yaw: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	platform_vel = Vector3.ZERO
	cam_yaw = yaw
	_face_yaw = yaw + PI
	model.rotation.y = _face_yaw
	_was_on_floor = false
