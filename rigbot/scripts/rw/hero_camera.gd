class_name HeroCamera
extends Camera3D
# Third-person camera behind the hero. Follows the hero's camera heading (A/D or mouse),
# pulls in front of anything between it and the hero, shakes on demand.

var hero: Hero
var _pos := Vector3.ZERO
var _trauma := 0.0
var _t := 0.0
var _noise := FastNoiseLite.new()
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	fov = RW.CAM_FOV
	near = 0.05
	far = 400.0
	_noise.frequency = 1.4
	_ray.collision_mask = Layers.FLOOR | Layers.WALLS | Layers.BOUNDARY
	Events.shake.connect(func(t: float) -> void: _trauma = clampf(_trauma + t, 0.0, 1.0))


func snap() -> void:
	_pos = _desired()
	global_position = _pos


func _pivot() -> Vector3:
	return hero.global_position + Vector3(0, RW.CAM_HEIGHT, 0)


func _desired() -> Vector3:
	var back := -hero.forward()
	var dir := (back * cos(RW.CAM_PITCH) + Vector3.UP * -sin(RW.CAM_PITCH)).normalized()
	return _pivot() + dir * RW.CAM_DIST


func _process(delta: float) -> void:
	if hero == null:
		return
	_t += delta
	_trauma = maxf(0.0, _trauma - 1.5 * delta)
	var want := _desired()
	var pivot := _pivot()
	_ray.from = pivot
	_ray.to = want
	_ray.exclude = [hero.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		want = hit.position + (pivot - want).normalized() * 0.25
	if hero.in_backrooms:
		want.y = minf(want.y, Tuning.WALL_H - 0.2)
	_pos = _pos.lerp(want, 1.0 - exp(-14.0 * delta))
	var s := _trauma * _trauma
	var shake := Vector3(_noise.get_noise_2d(_t * 40.0, 0), _noise.get_noise_2d(0, _t * 40.0), 0) * 0.3 * s
	global_position = _pos + shake
	look_at(pivot + hero.forward() * 2.0 + Vector3(0, -0.25, 0), Vector3.UP)
