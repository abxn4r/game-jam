class_name PlayerInput
extends Node
# Keyboard. Steer with A/D or the arrows, drive with W/S or up/down.

var _slams := 0
var _items := 0


func get_drive() -> Vector2:
	var turn := Input.get_action_strength("right") - Input.get_action_strength("left")
	var throttle := Input.get_action_strength("up") - Input.get_action_strength("down")
	return Vector2(turn, throttle)


func get_slam_count() -> int:
	return _slams


func get_item_count() -> int:
	return _items


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.is_action_pressed("slam"):
		_slams += 1
	elif event.is_action_pressed("item"):
		_items += 1
