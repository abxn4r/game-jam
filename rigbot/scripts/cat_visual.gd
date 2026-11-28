class_name CatVisual
extends Node3D
# The meme cat on top of the physics sphere: turns to the heading, leans into turns,
# squashes on impacts. Also the blob shadow, the name tag (only on the other cat),
# the speed trail and the NOCLIP ghost look.

var cat: Cat
var model: Node3D
var shadow: MeshInstance3D
var tag: Label3D
var trail: CPUParticles3D
var _ghost_mat: StandardMaterial3D
var _size := 1.0
var _size_vis := 1.0
var _sq := 0.0
var _sq_v := 0.0
var _sq_axis := Vector3.UP
var _lean := 0.0
var _yaw_vis := 0.0
var _t := 0.0
var _ghost := false
var _foot_offset := 0.0
var _face_only := false
var _face_foot := 0.0     # lift for face-only mode: the face card's own bottom on the floor


## Your own cat: hide the body and show just the meme face, enlarged, so it doesn't block
## the view ahead. Opponents, bots and Rejects keep their full bodies.
func set_face_only(on: bool) -> void:
	if on == _face_only:
		return
	_face_only = on
	var face_low := INF
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var is_face := String(m.name).contains("face_")
		m.visible = is_face or not on
		if is_face:
			var xf: Transform3D = model.global_transform.affine_inverse() * (m as Node3D).global_transform
			var box := (m as MeshInstance3D).mesh.get_aabb()
			for i in 8:
				face_low = minf(face_low, (xf * box.get_endpoint(i)).y)
	var s := Tuning.CAT_VISUAL_SCALE * (Tuning.OWN_FACE_SCALE if on else 1.0)
	model.scale = Vector3.ONE * s
	if on and face_low != INF:
		_face_foot = -face_low * s
	model.position.y = -Tuning.CAT_RADIUS + (_face_foot if on else _foot_offset)


## Lowest y of every mesh in `root`, in root's own (unscaled) space.
static func _lowest_point(root: Node3D) -> float:
	var lowest := INF
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node3D = item[0]
		var xf: Transform3D = item[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var box := (n as MeshInstance3D).mesh.get_aabb()
			for i in 8:
				lowest = minf(lowest, (xf * box.get_endpoint(i)).y)
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	return 0.0 if lowest == INF else lowest


func setup(owner_cat: Cat) -> void:
	cat = owner_cat
	model = (load(cat.def.glb) as PackedScene).instantiate()
	add_child(model)
	model.scale = Vector3.ONE * Tuning.CAT_VISUAL_SCALE
	# The cat GLBs have their origin in the middle of the body (~0.6 m above the paws), so
	# measure the model and put its lowest point on the bottom of the physics sphere.
	# (Placing the origin there sank half of every body into the floor.)
	_foot_offset = -_lowest_point(model) * Tuning.CAT_VISUAL_SCALE
	model.position.y = -Tuning.CAT_RADIUS + _foot_offset
	MatUtil.fix_faces(model)
	MatUtil.set_shadows_off(model)
	_yaw_vis = cat.yaw
	_build_shadow()
	_build_tag()
	_build_trail()
	_ghost_mat = MatUtil.unshaded(Color(cat.team_color, 0.35))


func _build_shadow() -> void:
	shadow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	q.orientation = PlaneMesh.FACE_Y
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.5))
	g.set_color(1, Color(0, 0, 0, 0.0))
	gt.gradient = g
	sm.albedo_texture = gt
	q.material = sm
	shadow.mesh = q
	shadow.top_level = true
	add_child(shadow)


func _build_tag() -> void:
	tag = Label3D.new()
	tag.text = cat.def.name
	tag.font = UIKit.font("display")
	tag.font_size = 40
	tag.outline_size = 12
	tag.modulate = cat.team_color
	tag.outline_modulate = Color(0.05, 0.04, 0.06)
	tag.pixel_size = 0.008
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.fixed_size = false
	tag.render_priority = 5
	tag.outline_render_priority = 4
	tag.top_level = true
	add_child(tag)


func _build_trail() -> void:
	trail = CPUParticles3D.new()
	trail.amount = 20
	trail.lifetime = 0.35
	trail.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	q.material = MatUtil.glow("circle_05", Color(cat.team_color, 0.5))
	q.material.vertex_color_use_as_albedo = true
	trail.mesh = q
	trail.direction = Vector3.ZERO
	trail.spread = 0.0
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.0
	trail.gravity = Vector3.ZERO
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.15))
	trail.scale_amount_curve = curve
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.7))
	g.set_color(1, Color(1, 1, 1, 0.0))
	trail.color_ramp = g
	trail.emitting = false
	add_child(trail)


func set_size(s: float) -> void:
	_size = s


func set_ghost(on: bool) -> void:
	_ghost = on
	if on:
		MatUtil.override_except_faces(model, _ghost_mat)
	else:
		MatUtil.override_except_faces(model, null)
		MatUtil.fix_faces(model)


func squash(normal: Vector3, amount: float) -> void:
	_sq_axis = Vector3(absf(normal.x), absf(normal.y), absf(normal.z)).normalized()
	_sq = maxf(_sq, amount)
	_sq_v = 0.0


func stretch(dir: Vector3, amount: float) -> void:
	_sq_axis = Vector3(absf(dir.x), absf(dir.y), absf(dir.z)).normalized()
	_sq = -amount
	_sq_v = 0.0


func _process(delta: float) -> void:
	if cat == null:
		return
	_t += delta
	var v := cat.linear_velocity
	var spd := Vector2(v.x, v.z).length()
	_sq_v += (-260.0 * _sq - 14.0 * _sq_v) * delta
	_sq += _sq_v * delta
	_size_vis = lerpf(_size_vis, _size, 1.0 - exp(-10.0 * delta))
	var a := _sq_axis
	var sx := 1.0 - _sq * a.x + _sq * 0.5 * (1.0 - a.x)
	var sy := 1.0 - _sq * a.y + _sq * 0.5 * (1.0 - a.y)
	var sz := 1.0 - _sq * a.z + _sq * 0.5 * (1.0 - a.z)
	var breathe := 1.0 + 0.025 * sin(_t * 3.1 + cat.slot)
	scale = Vector3(sx, sy * breathe, sz) * _size_vis
	# squash/stretch scales around the sphere's centre; shift up or down so the paws stay
	# on the floor instead of sinking into it when the cat stretches
	position.y = Tuning.CAT_RADIUS * (sy * breathe * _size_vis - cat.size_scale)
	# face the heading, lean into the turn
	var prev := _yaw_vis
	_yaw_vis = lerp_angle(_yaw_vis, cat.yaw, 1.0 - exp(-14.0 * delta))
	var turn_rate := wrapf(_yaw_vis - prev, -PI, PI) / maxf(delta, 0.001)
	_lean = lerpf(_lean, clampf(-turn_rate * spd * 0.012, -0.35, 0.35), 1.0 - exp(-8.0 * delta))
	var fwd_speed := cat.forward().dot(v)
	global_rotation = Vector3(clampf(fwd_speed * 0.012, -0.2, 0.2), _yaw_vis, _lean)
	set_face_only(cat.slot == Game.local_slot and Game.is_human(cat.slot) and Game.mode != Game.Mode.ATTRACT)
	if cat.is_invulnerable() and not cat.out_of_play:
		model.visible = int(_t * 14.0) % 2 == 0
	else:
		model.visible = true
	var gp := cat.global_position
	var ground := Tuning.UNDER_Y if cat.under else 0.0
	var hgt := clampf(gp.y - cat.radius - ground, 0.0, 6.0)
	shadow.global_position = Vector3(gp.x, ground + 0.03, gp.z)
	shadow.scale = Vector3.ONE * _size_vis * clampf(1.0 - hgt / 4.0, 0.2, 1.0)
	shadow.visible = not cat.out_of_play
	tag.global_position = gp + Vector3(0, 1.5 * _size_vis + 0.2, 0)
	tag.visible = cat.slot != Game.local_slot and not cat.out_of_play
	trail.emitting = spd > 11.0 and not cat.out_of_play
