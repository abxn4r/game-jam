class_name BotDriver
extends Node
# The Intern (and both attract-mode bots). Picks a goal, walks the maze grid with BFS,
# steers like a player would. Not smart, just keen.

var me: Cat
var rival: Cat
var maze: Maze
var skill := 0.8

var _slams := 0
var _items := 0
var _think := 0.0
var _goal := Vector3.ZERO
var _goal_cell := Vector2i.ZERO
var _waypoint := Vector3.ZERO
var _path: Array[Vector2i] = []
var _stuck := 0.0
var _reverse_until := 0.0
var _mode := "tape"
var _item_at := 0.0
var _visited: Dictionary = {}
var _explore := Vector2i(-1, -1)

const SIGHT_CELLS := 3


func get_slam_count() -> int:
	return _slams


func get_item_count() -> int:
	return _items


func get_drive() -> Vector2:
	if me == null:
		return Vector2.ZERO
	if Game.now() < _reverse_until:
		return Vector2(0.7, -1.0)
	var to := _waypoint - me.global_position
	to.y = 0.0
	if to.length() < 0.2:
		return Vector2(0, 0.3)
	var want := atan2(to.x, to.z)
	var diff := wrapf(want - me.yaw, -PI, PI)
	var turn := clampf(-diff * 2.4, -1.0, 1.0)
	var throttle := 1.0 if absf(diff) < 0.9 else 0.25
	return Vector2(turn, throttle)


func _physics_process(delta: float) -> void:
	if me == null or maze == null or not me.input_enabled or me.out_of_play:
		return
	_think -= delta
	if _think <= 0.0:
		_think = Tuning.BOT_THINK
		_plan()
	_follow()
	# unstick: if we're shoving a wall, back up and turn
	if me.speed_xz() < 1.0:
		_stuck += delta
		if _stuck > 1.2:
			_stuck = 0.0
			_reverse_until = Game.now() + 0.6
	else:
		_stuck = 0.0
	if me.item != "" and Game.now() > _item_at:
		_maybe_use_item()


func _plan() -> void:
	var pos := me.global_position
	if me.under:
		_mode = "trampoline"
		_goal = maze.under.nearest_trampoline(pos)
		_waypoint = _goal
		_path.clear()
		return
	if me.tapes >= Tuning.TAPES_NEEDED:
		_mode = "door"
		_goal = maze.door.world_point()
	else:
		_mode = "tape"
		_goal = _nearest_tape(pos)
		if rival and is_instance_valid(rival) and not rival.out_of_play and rival.tapes > 0:
			if pos.distance_to(rival.global_position) < 7.0 and randf() < skill * 0.6:
				_mode = "ram"
				_goal = rival.global_position + rival.linear_velocity * 0.25
		if me.item == "" and _mode == "tape":
			var bx := Game.pickups.nearest_box(pos)
			if bx != Vector3.INF and pos.distance_to(bx) < Tuning.CELL * 2.2:
				_goal = bx
	_goal_cell = maze.cell_of(_goal)
	_path = maze.path(maze.cell_of(pos), _goal_cell)


## The bot only "knows" tapes a few cells away, like a player would. Otherwise it explores.
func _nearest_tape(pos: Vector3) -> Vector3:
	var here := maze.cell_of(pos)
	_visited[here] = true
	var dist := maze.distances(here)
	var best := Vector3.INF
	var bd := 999
	for t in Game.pickups.tapes:
		if not is_instance_valid(t) or not t.available_for(me) or t.global_position.y < -4.0:
			continue
		var d := int(dist.get(maze.cell_of(t.global_position), 999))
		if d <= SIGHT_CELLS and d < bd:
			bd = d
			best = t.global_position
	if best != Vector3.INF:
		return best
	if _explore == Vector2i(-1, -1) or _visited.has(_explore) or not dist.has(_explore):
		_explore = _pick_explore(dist)
	return maze.cell_center(_explore)


func _pick_explore(dist: Dictionary) -> Vector2i:
	var best := Vector2i(randi() % Tuning.GRID, randi() % Tuning.GRID)
	var score := -INF
	for i in 14:
		var c := Vector2i(randi() % Tuning.GRID, randi() % Tuning.GRID)
		if _visited.has(c) or not dist.has(c):
			continue
		var d := float(dist[c])
		var s := -absf(d - 6.0) + randf() * 3.0
		if s > score:
			score = s
			best = c
	return best


func _follow() -> void:
	var pos := me.global_position
	if _mode == "door" and (_path.size() <= 1 or maze.door.broken):
		# in front of the door: drive straight into it, and through once it's open
		_waypoint = maze.studio_point() if maze.door.broken else maze.door.global_position
	elif _mode == "trampoline" or _path.size() <= 1:
		_waypoint = _goal
	else:
		var here := maze.cell_of(pos)
		var i := _path.find(here)
		var nxt: Vector2i = _path[mini(i + 1, _path.size() - 1)] if i >= 0 else _path[1]
		_waypoint = maze.cell_center(nxt)
		# don't drive into an open trapdoor: aim for the doorway instead of the middle
		if maze.hole_open(nxt) or maze.trap_cells.has(nxt):
			_waypoint = (maze.cell_center(here) + maze.cell_center(nxt)) * 0.5 + Vector3(randf_range(-0.3, 0.3), 0, 0)
		# cut corners: if the cell after next is in line, aim further ahead
		if i >= 0 and i + 2 < _path.size():
			var a: Vector2i = _path[i + 1] - here
			var b: Vector2i = _path[i + 2] - _path[i + 1]
			if a == b and not maze.hole_open(_path[i + 2]):
				_waypoint = maze.cell_center(_path[i + 2])
	var to := _waypoint - pos
	to.y = 0.0
	var aligned := absf(wrapf(atan2(to.x, to.z) - me.yaw, -PI, PI)) < 0.25
	if me.slam_ready_frac() >= 1.0 and aligned:
		var go := false
		match _mode:
			"door":
				go = pos.distance_to(_goal) < 7.0 and me.speed_xz() > 5.0
			"ram":
				go = pos.distance_to(_goal) < 4.5
			_:
				go = to.length() > 6.0 and randf() < 0.04 * skill
		if go:
			_slams += 1


func _maybe_use_item() -> void:
	_item_at = Game.now() + randf_range(0.6, 2.0)
	match me.item:
		"CUE CARD":
			if rival and rival.tapes > 0:
				_items += 1
		"LAUGH TRACK":
			for r in get_tree().get_nodes_in_group("rejects"):
				if r.global_position.distance_to(me.global_position) < 8.0:
					_items += 1
					return
		"NOCLIP":
			if _path.size() > 4:
				_items += 1
		_:
			_items += 1
