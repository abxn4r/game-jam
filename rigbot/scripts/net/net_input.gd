class_name NetInput
extends Node
# Host side: drives the other laptop's cat from the keys it sends over.


func get_drive() -> Vector2:
	return Net.remote_input.drive


func get_slam_count() -> int:
	return int(Net.remote_input.slams)


func get_item_count() -> int:
	return int(Net.remote_input.items)
