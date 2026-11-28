class_name Cat
extends RigidBody3D
# A contestant. An invisible sphere does all the physics, the meme cat on top is just a visual.
# Input comes from any node with get_drive() / get_slam_count() / get_item_count(),
# so the keyboard, the bot and (later) the network all plug in the same way.

var slot := 0
var def: Dictionary = {}
var input_source: Node
var team_color := Color.WHITE
var radius := Tuning.CAT_RADIUS
var base_mass := Tuning.CAT_MASS
var move_mult := 1.0
var size_scale := 1.0
var input_enabled := false

var yaw := 0.0
var tapes := 0
var item := ""
var out_of_play := false
var under := false
var icy := false
var ghost_until := 0.0
var locked_until := 0.0
var invuln_until := 0.0
var spring_ready := false
var last_hit_by: Cat = null
var last_hit_time := -100.0
var pre_vel := Vector3.ZERO
var spawn_point := Vector3.ZERO

var puppet := false              # client side of Head-to-Head: moved by snapshots only
var _net_pos := Vector3.ZERO
var _net_vel := Vector3.ZERO
var _net_at := 0.0
var _net_slam := 1.0

var visual: CatVisual
var shape: SphereShape3D
var light: OmniLight3D
var _col: CollisionShape3D
var _slam_seen := 0
var _item_seen := 0
var _slam_ready_at := 0.0
var _bounced_at := -100.0
var _wall_cd: Dictionary = {}
var _pair_cd := -100.0
var _combo := 0
var _combo_until := 0.0
var _token := 0


func setup(cat_def: Dictionary, cat_slot: int, source: Node) -> void:
	def = cat_def
	slot = cat_slot
	input_source = source
	name = "Cat%d_%s" % [slot, def.id]
	team_color = Tuning.TEAM_COLORS[slot]
	base_mass = Tuning.CAT_MASS * float(def.get("mass", 1.0))
	mass = base_mass
	move_mult = float(def.get("force", 1.0))
	gravity_scale = Tuning.GRAVITY_SCALE
	lock_rotation = true
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = Tuning.LINEAR_DAMP
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	pm.bounce = 0.4
	physics_material_override = pm
	collision_layer = Layers.CATS
	collision_mask = Layers.CAT_MASK
	shape = SphereShape3D.new()
	shape.radius = radius
	_col = CollisionShape3D.new()
	_col.shape = shape
	add_child(_col)
	visual = CatVisual.new()
	add_child(visual)
	visual.setup(self)
	# a little warm light that travels with you; it's most of what you see when the lights die
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.9, 0.75).lerp(team_color, 0.25)
	light.light_energy = 0.9
	light.omni_range = 6.5
	light.omni_attenuation = 1.4
	light.position = Vector3(0, 1.4, 0)
	add_child(light)
	body_entered.connect(_on_body_entered)
	add_to_group("cats")
	if Net.is_client():
		puppet = true
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		contact_monitor = false
		collision_mask = 0


## Client: take the host's word for where this cat is.
func net_apply(d: Array) -> void:
	var p: Vector3 = d[0]
	if p.distance_to(global_position) > 4.0:
		global_position = p
	_net_pos = p
	_net_vel = d[1]
	_net_at = Time.get_ticks_msec() / 1000.0
	yaw = lerp_angle(yaw, float(d[2]), 0.5)
	tapes = int(d[3])
	item = str(d[4])
	under = bool(d[5])
	out_of_play = bool(d[6])
	var ghost_left := float(d[7])
	if (ghost_left > 0.0) != is_ghost():
		visual.set_ghost(ghost_left > 0.0)
	ghost_until = Game.now() + ghost_left if ghost_left > 0.0 else 0.0
	if absf(float(d[8]) - size_scale) > 0.01:
		size_scale = float(d[8])
		visual.set_size(size_scale)
	icy = bool(d[9])
	locked_until = Game.now() + float(d[10])
	invuln_until = Game.now() + float(d[11])
	spring_ready = bool(d[12])
	_net_slam = float(d[13])
	visible = bool(d[14])


func _puppet_step(delta: float) -> void:
	var ahead := clampf(Time.get_ticks_msec() / 1000.0 - _net_at, 0.0, 0.12)
	var want := _net_pos + _net_vel * ahead
	global_position = global_position.lerp(want, 1.0 - exp(-18.0 * delta))
	linear_velocity = _net_vel
	pre_vel = _net_vel


func forward() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func speed_xz() -> float:
	return Vector2(linear_velocity.x, linear_velocity.z).length()


func is_invulnerable() -> bool:
	return out_of_play or Game.now() < invuln_until


func is_ghost() -> bool:
	return Game.now() < ghost_until


func cell() -> Vector2i:
	return Game.maze.cell_of(global_position)


# ------------------------------------------------------------------ driving
func _physics_process(delta: float) -> void:
	if puppet:
		_puppet_step(delta)
		return
	if out_of_play:
		return
	pre_vel = linear_velocity
	var p := global_position
	if p.y < -4.0 and not under:
		under = true
		Game.stat_add(slot, "falls")
		Events.fell.emit(self)
	if p.y < Tuning.NOCLIP_Y:
		respawn_at(spawn_point)
		return
	if under:
		linear_damp = Tuning.WATER_DAMP if p.y < Tuning.UNDER_Y + 0.8 else Tuning.LINEAR_DAMP
	if ghost_until > 0.0 and Game.now() > ghost_until:
		_end_ghost()

	var v := linear_velocity
	var vxz := Vector3(v.x, 0, v.z)
	var spd := vxz.length()
	var drive := Vector2.ZERO
	if input_enabled and input_source and Game.now() >= locked_until:
		drive = input_source.get_drive()
	var turn := clampf(drive.x, -1.0, 1.0)
	var throttle := clampf(drive.y, -1.0, 1.0)
	yaw -= turn * Tuning.TURN_RATE * delta
	var fwd := forward()
	var bouncing := Game.now() - _bounced_at < Tuning.BOUNCE_NO_GRIP
	# after a hard bounce the heading swings round to where you're actually flying,
	# so the camera follows the pinball instead of staring at the wall
	if spd > Tuning.MAX_DRIVE_SPEED * 1.1 and (bouncing or spd > Tuning.MAX_DRIVE_SPEED * 1.4):
		var vel_yaw := atan2(vxz.x, vxz.z)
		var diff := wrapf(vel_yaw - yaw, -PI, PI)
		if absf(diff) < deg_to_rad(115.0):
			yaw += diff * (1.0 - exp(-7.0 * delta))
			fwd = forward()
	if absf(throttle) > 0.05:
		var force := fwd * throttle * Tuning.MOVE_FORCE * move_mult * mass
		if icy:
			force *= 0.45
		var along := vxz.dot(fwd) * signf(throttle)
		if along < 0.0:
			force *= Tuning.BRAKE_MULT
		if along < Tuning.MAX_DRIVE_SPEED * size_scale ** 0.3:
			apply_central_force(force)
	# grip: bleed off sideways speed so turns carve, unless we just bounced
	if not bouncing:
		var grip := Tuning.ICE_GRIP if icy else Tuning.GRIP
		var side := vxz - fwd * vxz.dot(fwd)
		linear_velocity -= side * minf(1.0, grip * delta)
	var sc: int = input_source.get_slam_count() if input_source else 0
	if sc > _slam_seen:
		_slam_seen = sc
		if input_enabled and Game.now() >= _slam_ready_at and Game.now() >= locked_until:
			_slam()
	var ic: int = input_source.get_item_count() if input_source else 0
	if ic > _item_seen:
		_item_seen = ic
		if input_enabled and item != "":
			Items.use(self)
	if spd > Tuning.SPEED_CAP:
		var capped := vxz.normalized() * Tuning.SPEED_CAP
		linear_velocity = Vector3(capped.x, linear_velocity.y, capped.z)
	Game.stat_max(slot, "max_speed", spd)


func slam_ready_frac() -> float:
	if puppet:
		return _net_slam
	return clampf(1.0 - (_slam_ready_at - Game.now()) / Tuning.SLAM_COOLDOWN, 0.0, 1.0)


func _slam() -> void:
	var d := forward()
	var boost := Tuning.SLAM_IMPULSE
	if spring_ready:
		spring_ready = false
		boost *= Tuning.SPRING_MULT
		Juice.ring(global_position, 3.0, Color("#FFD23F"), 0.4)
	linear_velocity += d * boost
	_slam_ready_at = Game.now() + Tuning.SLAM_COOLDOWN
	visual.stretch(d, 0.35)
	Events.slam_used.emit(self)


# ------------------------------------------------------------------ collisions
func _on_body_entered(body: Node) -> void:
	if out_of_play:
		return
	if body is Cat:
		if slot < body.slot:
			Cat.resolve_hit(self, body)
	elif body.is_in_group("walls"):
		_wall_bounce(body)


func _wall_bounce(body: Node) -> void:
	var now := Game.now()
	if now - float(_wall_cd.get(body.get_instance_id(), -100.0)) < Tuning.WALL_HIT_COOLDOWN:
		return
	var n := _wall_normal(body)
	var v_in := Vector3(pre_vel.x, 0, pre_vel.z)
	var into := -v_in.dot(n)
	if into < Tuning.WALL_MIN_NORMAL:
		return
	_wall_cd[body.get_instance_id()] = now
	var speed_in := v_in.length()
	if body.has_meta("door") and Game.maze.door.try_break(self, speed_in):
		# straight through, keep all the speed
		linear_velocity = pre_vel
		return
	var mult := float(body.get_meta("bounce_mult", Tuning.WALL_MULT))
	var speed := clampf(speed_in * mult, Tuning.WALL_MIN_EXIT, Tuning.SPEED_CAP)
	var v_out := v_in.bounce(n).normalized() * speed
	linear_velocity = Vector3(v_out.x, maxf(linear_velocity.y, 0.0), v_out.z)
	_bounced_at = now
	visual.squash(n, clampf(speed_in / 18.0, 0.15, 0.55))
	if now < _combo_until:
		_combo += 1
	else:
		_combo = 1
	_combo_until = now + 1.6
	Game.stat_add(slot, "bounces")
	Game.stat_max(slot, "best_combo", _combo)
	if _combo >= 3:
		Events.combo.emit(self, _combo)
	Events.wall_hit.emit(self, body, speed_in, global_position - n * radius)


func _wall_normal(body: Node) -> Vector3:
	var n: Vector3 = global_position - (body as Node3D).global_position
	n.y = 0.0
	if body.has_meta("box_half"):
		var hb: Vector2 = body.get_meta("box_half")
		n = Vector3(n.x, 0, 0) if absf(n.x) / hb.x > absf(n.z) / hb.y else Vector3(0, 0, n.z)
	return n.normalized() if n.length() > 0.001 else -forward()


## Cat vs cat: whoever was moving harder into the other is the attacker.
## A hard enough hit knocks a tape loose.
static func resolve_hit(a: Cat, b: Cat) -> void:
	var now := Game.now()
	if now - a._pair_cd < 0.2:
		return
	a._pair_cd = now
	var d := b.global_position - a.global_position
	d.y = 0.0
	if d.length() < 0.001:
		return
	d = d.normalized()
	var a_to := a.pre_vel.dot(d)
	var b_to := b.pre_vel.dot(-d)
	var att := a if a_to >= b_to else b
	var vic := b if att == a else a
	var spd := maxf(a_to, b_to)
	var dir := d if att == a else -d
	var point := a.global_position + d * a.radius
	att.visual.squash(dir, clampf(spd / 20.0, 0.1, 0.4))
	vic.visual.squash(-dir, clampf(spd / 14.0, 0.15, 0.55))
	if spd < Tuning.HIT_MIN_SPEED:
		Events.bump.emit(a, b, point)
		return
	vic.linear_velocity += dir * spd * Tuning.HIT_PUNCH
	vic._bounced_at = now
	vic.last_hit_by = att
	vic.last_hit_time = now
	Events.toy_hit.emit(att, vic, spd, point)
	if spd >= Tuning.STEAL_SPEED and vic.tapes > 0 and not vic.is_invulnerable():
		Game.stat_add(att.slot, "steals")
		vic.drop_tape(dir * 6.0 + Vector3.UP * 5.0, "STOLEN")


# ------------------------------------------------------------------ tapes
func add_tape() -> void:
	tapes = mini(tapes + 1, Tuning.TAPES_NEEDED)


func drop_tape(fling: Vector3, reason: String) -> void:
	if tapes <= 0:
		return
	tapes -= 1
	Game.pickups.spawn_tape(global_position + Vector3.UP * 0.8, fling, self)
	Events.tape_dropped.emit(self, reason)


# ------------------------------------------------------------------ getting sent places
## Caught by a Reject: flung up through the ceiling, dropped back on your own spawn pad.
func bounce_back() -> void:
	_token += 1
	var token := _token
	input_enabled = false
	linear_velocity = Vector3(0, 24.0, 0)
	collision_mask = 0
	visual.stretch(Vector3.UP, 0.5)
	await get_tree().create_timer(0.55, false).timeout
	if token != _token or not is_inside_tree():
		return
	respawn_at(spawn_point)
	input_enabled = true


## Trampoline in the flooded floor: up, out, and back into the maze somewhere random.
func bounce_up() -> void:
	_token += 1
	var token := _token
	linear_velocity = Vector3(linear_velocity.x * 0.3, 22.0, linear_velocity.z * 0.3)
	collision_mask = 0
	visual.stretch(Vector3.UP, 0.6)
	Events.bounced_up.emit(self)
	await get_tree().create_timer(0.5, false).timeout
	if token != _token or not is_inside_tree():
		return
	respawn_at(Game.pickups.safe_drop_point(self))


## Drop in from the ceiling at `p`.
func respawn_at(p: Vector3) -> void:
	_token += 1
	under = false
	linear_damp = Tuning.ICE_DAMP if icy else Tuning.LINEAR_DAMP
	teleport(Vector3(p.x, Tuning.WALL_H - 0.4, p.z), Vector3(0, -3.0, 0))
	invuln_until = Game.now() + 1.4
	last_hit_by = null
	Juice.ring(Vector3(p.x, 0, p.z), 1.6, Color(team_color, 0.8), 0.5)


## Safe teleport for a rigid body: move while frozen, release next physics frame.
func teleport(pos: Vector3, vel: Vector3 = Vector3.ZERO) -> void:
	if puppet:
		global_position = pos
		_net_pos = pos
		_net_vel = vel
		return
	out_of_play = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	global_position = pos
	linear_velocity = Vector3.ZERO
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	global_position = pos
	freeze = false
	out_of_play = false
	collision_layer = Layers.CATS
	collision_mask = Layers.CAT_MASK & ~Layers.WALLS if is_ghost() else Layers.CAT_MASK
	linear_velocity = vel
	pre_vel = vel


func set_out_of_play(out: bool) -> void:
	out_of_play = out
	freeze = out
	visible = not out
	collision_layer = 0 if out else Layers.CATS
	collision_mask = 0 if out else Layers.CAT_MASK


# ------------------------------------------------------------------ rigs and items
func set_icy(on: bool) -> void:
	icy = on
	linear_damp = Tuning.ICE_DAMP if on else Tuning.LINEAR_DAMP


func set_size(mult: float) -> void:
	size_scale = mult
	radius = Tuning.CAT_RADIUS * mult
	shape.radius = radius
	mass = base_mass * pow(mult, 2.0)
	visual.set_size(mult)


func start_ghost(seconds: float) -> void:
	ghost_until = Game.now() + seconds
	collision_mask = Layers.CAT_MASK & ~Layers.WALLS
	visual.set_ghost(true)


func _end_ghost() -> void:
	ghost_until = 0.0
	collision_mask = Layers.CAT_MASK
	visual.set_ghost(false)
	# if NOCLIP ran out inside a wall, pop out to the middle of the nearest cell
	var c := Game.maze.cell_center(cell())
	var off := global_position - c
	if absf(off.x) > Tuning.CELL * 0.5 - 0.8 or absf(off.z) > Tuning.CELL * 0.5 - 0.8:
		teleport(Vector3(c.x, global_position.y + 0.2, c.z), linear_velocity * 0.5)


func lock_input(seconds: float) -> void:
	locked_until = Game.now() + seconds


func reset_for_match(spawn: Vector3, facing_yaw: float) -> void:
	spawn_point = spawn
	tapes = 0
	item = ""
	under = false
	spring_ready = false
	ghost_until = 0.0
	locked_until = 0.0
	set_icy(false)
	set_size(1.0)
	visual.set_ghost(false)
	yaw = facing_yaw
	if input_source and input_source.has_method("get_slam_count"):
		_slam_seen = input_source.get_slam_count()
		_item_seen = input_source.get_item_count()
	teleport(spawn + Vector3(0, 0.7, 0))
