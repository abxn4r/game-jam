extends Node
# Match state in one place, so the network layer can snapshot it later.

enum Mode { SOLO, ATTRACT, HOST, JOIN }

var mode: int = Mode.SOLO
var state := "BOOT"
var cats: Array = []
var local_slot := 0          # whose camera and HUD this screen shows
var maze: Maze               # set by main
var pickups: Pickups         # tapes and prop boxes, set by main
var viewers: Array = []      # cameras of human players (the Fan freezes when one sees it)
var scares_on := true
var autotest := false

var act := 1
var match_time := 0.0
var winner := -1
var stats: Array = []

# game clock: follows physics and Engine.time_scale (hit-stop, slow-mo)
var clock := 0.0


func _physics_process(delta: float) -> void:
	clock += delta


func now() -> float:
	return clock


func reset_match(m: int) -> void:
	mode = m
	act = 1
	match_time = 0.0
	winner = -1
	stats = [_new_stats(), _new_stats()]


func _new_stats() -> Dictionary:
	return {"caught": 0, "steals": 0, "bounces": 0, "max_speed": 0.0, "falls": 0, "flattened": 0, "door_fails": 0, "items": 0, "best_combo": 0}


func stat_add(slot: int, key: String, amount: float = 1.0) -> void:
	if slot >= 0 and slot < stats.size():
		stats[slot][key] = float(stats[slot][key]) + amount


func stat_max(slot: int, key: String, value: float) -> void:
	if slot >= 0 and slot < stats.size():
		stats[slot][key] = maxf(float(stats[slot][key]), value)


func set_act(a: int) -> void:
	if a != act:
		act = a
		Events.act_changed.emit(a)


func local_cat() -> Node:
	if local_slot < cats.size() and is_instance_valid(cats[local_slot]):
		return cats[local_slot]
	return null


func other(slot: int) -> int:
	return 1 - slot


func cat_name(slot: int) -> String:
	if slot < 0 or slot >= cats.size() or not is_instance_valid(cats[slot]):
		return Tuning.TEAM_NAMES[clampi(slot, 0, 1)]
	return str(cats[slot].def.name)


## Leader = more tapes, then closer to the door. -1 when it's dead even.
func leader_slot() -> int:
	if cats.size() < 2:
		return -1
	var a: int = cats[0].tapes
	var b: int = cats[1].tapes
	if a != b:
		return 0 if a > b else 1
	if maze == null:
		return -1
	var da := maze.door_distance(cats[0].global_position)
	var db := maze.door_distance(cats[1].global_position)
	if absf(da - db) < 2.0:
		return -1
	return 0 if da < db else 1


func is_human(slot: int) -> bool:
	match mode:
		Mode.SOLO:
			return slot == 0
		Mode.HOST, Mode.JOIN:
			return true
	return false
