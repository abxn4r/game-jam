class_name ChaseCamera
extends Camera3D
# Third-person camera behind a cat. Spring-damped, pulled in front of walls,
# FOV opens up with speed, trauma-based shake. Can also be pointed at a fixed shot.

# All camera numbers live in tuning.gd (CAM_*) so they can be tuned in one place.
const DIST := Tuning.CAM_DIST
const HEIGHT := Tuning.CAM_HEIGHT
const LOOK_AHEAD := Tuning.CAM_LOOK_AHEAD
const LOOK_Y := Tuning.CAM_LOOK_Y
const FOV_SLOW := Tuning.CAM_FOV_SLOW
const FOV_FAST := Tuning.CAM_FOV_FAST

var target: Cat
var shot_pos := Vector3.ZERO     # used when there's no target (title flythrough, endings)
var shot_look := Vector3.FORWARD
var use_shot := false
var _yaw := 0.0
var _pos := Vector3.ZERO
var _trauma := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	near = 0.08
	far = 70.0
	fov = FOV_SLOW
	_noise.frequency = 1.6
	_ray.collision_mask = Layers.WALLS | Layers.BOUNDARY | Layers.FLOOR
	_ray.hit_back_faces = false
	Events.shake.connect(func(t: float) -> void: _trauma = clampf(_trauma + t, 0.0, 1.0))


func follow(c: Cat, snap: bool = true) -> void:
	target = c
	use_shot = false
	if snap and c:
		_yaw = c.yaw
		_pos = _desired()
		global_position = _pos


func _focus() -> Vector3:
	# when a cat gets flung through the ceiling, the camera stays in the room and watches it go
	var p := target.global_position
	if p.y > -4.0:
		p.y = minf(p.y, 1.2)
	return p


func _desired() -> Vector3:
	var p := _focus()
	var back := -Vector3(sin(_yaw), 0, cos(_yaw))
	return p + back * DIST * clampf(target.size_scale, 0.8, 1.4) + Vector3(0, HEIGHT, 0)


func _process(delta: float) -> void:
	_t += delta
	_trauma = maxf(0.0, _trauma - 1.4 * delta)
	var s := _trauma * _trauma
	var shake := Vector3(_noise.get_noise_2d(_t * 40.0, 0.0), _noise.get_noise_2d(0.0, _t * 40.0), _noise.get_noise_2d(_t * 40.0, 77.0)) * 0.35 * s
	if use_shot or target == null or not is_instance_valid(target):
		global_position = global_position.lerp(shot_pos, 1.0 - exp(-3.0 * delta)) + shake
		look_at(shot_look, Vector3.UP)
		return
	_yaw = lerp_angle(_yaw, target.yaw, 1.0 - exp(-6.0 * delta))
	var want := _desired()
	var pivot := _focus() + Vector3(0, 1.1, 0)
	# keep the camera on our side of walls
	_ray.from = pivot
	_ray.to = want
	_ray.exclude = [target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		want = hit.position + (pivot - want).normalized() * 0.3
	# never above the ceiling in the maze
	if target.global_position.y > -4.0:
		want.y = minf(want.y, Tuning.WALL_H - 0.25)
	_pos = _pos.lerp(want, 1.0 - exp(-10.0 * delta))
	global_position = _pos + shake
	var look := _focus() + Vector3(sin(_yaw), 0, cos(_yaw)) * LOOK_AHEAD + Vector3(0, LOOK_Y, 0)
	if global_position.distance_to(look) > 0.05:
		look_at(look + shake * 0.5, Vector3.UP)
	rotate_object_local(Vector3.FORWARD, _noise.get_noise_2d(_t * 30.0, 50.0) * 0.04 * s)
	var spd := target.speed_xz()
	fov = lerpf(fov, lerpf(FOV_SLOW, FOV_FAST, clampf((spd - 8.0) / 12.0, 0.0, 1.0)), 1.0 - exp(-3.0 * delta))
