extends Node
# Game feel: hit-stop, slow-mo, sparks, dust, floating text, floor rings.
# Sprites are from the Kenney particle pack (CC0). `world` is set by main.

var world: Node3D
var base_time_scale := 1.0
var _hitstop_until := 0.0
var _slowmo_until := 0.0
var _spark_mesh: QuadMesh
var _dust_mesh: QuadMesh
var _ring_tex: Texture2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2(0.35, 0.35)
	var sm := MatUtil.glow("star_06", Color.WHITE)
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_spark_mesh.material = sm
	_dust_mesh = QuadMesh.new()
	_dust_mesh.size = Vector2(1.2, 1.2)
	var dm := MatUtil.unshaded(Color(1, 1, 1, 1))
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_texture = load("res://assets/textures/particles/smoke_07.png")
	dm.vertex_color_use_as_albedo = true
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_dust_mesh.material = dm
	_ring_tex = load("res://assets/textures/particles/circle_05.png")


func _real_now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(_delta: float) -> void:
	var now := _real_now()
	if _slowmo_until > 0.0 and now >= _slowmo_until:
		_slowmo_until = 0.0
		base_time_scale = 1.0
	if _hitstop_until > 0.0 and now >= _hitstop_until:
		_hitstop_until = 0.0
	if get_tree().paused:
		return
	Engine.time_scale = 0.05 if _hitstop_until > 0.0 else base_time_scale


func hitstop(duration: float) -> void:
	if Game.autotest:
		return
	_hitstop_until = maxf(_hitstop_until, _real_now() + duration)
	Engine.time_scale = 0.05


func slowmo(scale: float, duration: float) -> void:
	base_time_scale = scale
	_slowmo_until = _real_now() + duration
	Engine.time_scale = scale


func reset_time() -> void:
	_hitstop_until = 0.0
	_slowmo_until = 0.0
	base_time_scale = 1.0
	Engine.time_scale = 1.0


func shake(trauma: float) -> void:
	Events.shake.emit(trauma)


func _burst(mesh: Mesh, point: Vector3, dir: Vector3, amount: int, speed: Vector2, life: float, color: Color, gravity: float, spread: float) -> void:
	if world == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.mesh = mesh
	p.direction = dir if dir.length() > 0.01 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, -gravity, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.angle_min = 0.0
	p.angle_max = 360.0
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color, 0.0))
	p.color_ramp = g
	world.add_child(p)
	p.global_position = point
	p.emitting = true
	_free_later(p, life + 0.3)


func sparks(point: Vector3, normal: Vector3, speed: float, color: Color = Color(1.0, 0.85, 0.45)) -> void:
	var n := int(clampf(5.0 + speed * 0.9, 5.0, 28.0))
	_burst(_spark_mesh, point, normal, n, Vector2(2.5 + speed * 0.12, 5.0 + speed * 0.3), 0.4, color, 12.0, 65.0)


func dust(point: Vector3, amount: int = 6, color: Color = Color(0.85, 0.78, 0.6, 0.45)) -> void:
	_burst(_dust_mesh, point, Vector3.UP, amount, Vector2(0.4, 1.4), 0.9, color, -0.6, 80.0)


var _popups: Array[Label3D] = []
var _keyed_popups: Dictionary = {}   # key -> Label3D


## Floating text that pops up and fades. Popups with the same `key` replace each other
## (e.g. a cat's bounce combo counting up); others that spawn close together stack upward.
func popup(text: String, point: Vector3, color: Color = Color.WHITE, size: int = 64, rise: float = 1.2, key: String = "") -> void:
	if world == null:
		return
	if key != "" and is_instance_valid(_keyed_popups.get(key)):
		var old: Label3D = _keyed_popups[key]
		_popups.erase(old)
		old.queue_free()
	_popups = _popups.filter(func(p) -> bool: return is_instance_valid(p) and not p.is_queued_for_deletion())
	var lift := 0.0
	for p in _popups:
		var d := Vector2(p.global_position.x - point.x, p.global_position.z - point.z).length()
		if d < 2.0:
			lift += 0.7
	var l := Label3D.new()
	_popups.append(l)
	if key != "":
		_keyed_popups[key] = l
	l.text = text
	l.font = UIKit.font("display")
	l.font_size = size
	l.outline_size = 16
	l.outline_modulate = Color(0.06, 0.05, 0.08)
	l.modulate = color
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	l.outline_render_priority = 9
	world.add_child(l)
	l.global_position = point + Vector3(0, 1.0 + minf(lift, 2.1), 0)
	l.scale = Vector3.ONE * 0.4
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y + rise, 1.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)


## Soft ring spreading on the floor.
func ring(point: Vector3, radius: float, color: Color, duration: float = 0.45) -> void:
	if world == null:
		return
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	var mat := MatUtil.unshaded(color, true)
	mat.albedo_texture = _ring_tex
	q.material = mat
	m.mesh = q
	world.add_child(m)
	var ground := Tuning.UNDER_Y if point.y < -4.0 else 0.0
	m.global_position = Vector3(point.x, ground + 0.06, point.z)
	m.scale = Vector3.ONE * 0.3
	var tw := m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3.ONE * radius, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(m.queue_free)


func _free_later(n: Node, t: float) -> void:
	get_tree().create_timer(t, false).timeout.connect(func() -> void:
		if is_instance_valid(n):
			n.queue_free()
	)
