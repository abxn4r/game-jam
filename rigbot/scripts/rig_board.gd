class_name RigBoard
extends Node
# Rigbot's control desk. Every so often he pulls a lever and the set changes around the leader.
# Everything is telegraphed: orange walls and a siren first, then it happens in front of you.

# Phase 1 polish: only rigs a new player can read at a glance. TURNTABLE, SIZE SWAP and SWAP
# still work (add them back here) but they were the most confusing in playtests.
const POOL := ["REROUTE", "REROUTE", "REROUTE", "TRAPDOORS", "LIGHTS OUT", "WET FLOOR"]

var maze: Maze
var running := false
var next_at := 0.0
var next_rig := ""
var _last := ""
var _commercial_done := false
var _active: Dictionary = {}      # rig -> ends at


func start(m: Maze) -> void:
	maze = m
	running = true
	_commercial_done = false
	_active.clear()
	next_at = Game.now() + Tuning.RIG_FIRST
	next_rig = _choose()


func stop() -> void:
	running = false
	for r in _active.keys():
		_end(r)


func time_to_next() -> float:
	return maxf(0.0, next_at - Game.now()) if running else -1.0


func _physics_process(_delta: float) -> void:
	if not running or Net.is_client():
		return
	for r in _active.keys():
		if Game.now() > float(_active[r]):
			_end(r)
	if Game.now() >= next_at:
		var rig := next_rig
		next_at = Game.now() + (Tuning.RIG_EVERY_ACT3 if Game.act >= 3 else Tuning.RIG_EVERY)
		next_rig = _choose()
		_fire(rig)


func _choose() -> String:
	var r: String = POOL[randi() % POOL.size()]
	if r == _last and r != "REROUTE":
		r = "REROUTE"
	# one fake ad break per match, somewhere in the middle
	if not _commercial_done and Game.match_time > 45.0 and randf() < 0.35:
		r = "COMMERCIAL"
		_commercial_done = true
	_last = r
	return r


func _target() -> Cat:
	var s := Game.leader_slot()
	if s < 0:
		s = randi() % 2
	var c: Cat = Game.cats[s]
	if c.under or c.out_of_play:
		c = Game.cats[1 - s]
	return c


func _fire(rig: String) -> void:
	var cat := _target()
	Events.rig_warn.emit(rig, cat.slot)
	match rig:
		"REROUTE":
			await _reroute(cat)
		"TURNTABLE":
			await _turntable(cat)
		"TRAPDOORS":
			await _wait(Tuning.RIG_WARN)
			var ahead := _route_ahead(cat, 4)
			var n := 0
			for c in ahead.slice(1):
				if n >= 3:
					break
				maze.open_trapdoor(c, Tuning.RIG_TRAPDOOR_TIME, 0.3)
				n += 1
			Events.rig_started.emit(rig, cat.slot)
		"LIGHTS OUT":
			await _wait(Tuning.RIG_WARN)
			maze.set_lights(false)
			_active[rig] = Game.now() + Tuning.LIGHTS_OUT_TIME
			Events.rig_started.emit(rig, cat.slot)
		"WET FLOOR":
			await _wait(Tuning.RIG_WARN)
			maze.set_wet(true)
			for c in Game.cats:
				c.set_icy(true)
			_active[rig] = Game.now() + Tuning.WET_TIME
			Events.rig_started.emit(rig, cat.slot)
		"SIZE SWAP":
			await _wait(Tuning.RIG_WARN)
			cat.set_size(0.6)
			Game.cats[1 - cat.slot].set_size(1.35)
			_active[rig] = Game.now() + Tuning.SIZE_TIME
			Events.rig_started.emit(rig, cat.slot)
		"SWAP":
			await _wait(Tuning.RIG_WARN)
			var a: Cat = Game.cats[0]
			var b: Cat = Game.cats[1]
			if not a.out_of_play and not b.out_of_play and not a.under and not b.under:
				var pa := a.global_position
				var pb := b.global_position
				var ya := a.yaw
				a.teleport(pb, b.linear_velocity)
				b.teleport(pa, a.linear_velocity)
				a.yaw = b.yaw
				b.yaw = ya
			Events.rig_started.emit(rig, cat.slot)
		"COMMERCIAL":
			_commercial_done = true
			await _commercial(cat)


func _end(rig: String) -> void:
	_active.erase(rig)
	match rig:
		"LIGHTS OUT":
			if Game.state != "OVERTIME":
				maze.set_lights(true)
		"WET FLOOR":
			maze.set_wet(false)
			for c in Game.cats:
				c.set_icy(false)
		"SIZE SWAP":
			for c in Game.cats:
				c.set_size(1.0)
	Events.rig_ended.emit(rig)


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


## The cells the cat is about to drive through, toward whatever it's after.
func _route_ahead(cat: Cat, count: int) -> Array[Vector2i]:
	var from := cat.cell()
	var goal := maze.door_cell()
	if cat.tapes < Tuning.TAPES_NEEDED:
		var best := 999
		var dist := maze.distances(from)
		for t in Game.pickups.tapes:
			if is_instance_valid(t) and t.available_for(cat):
				var d := int(dist.get(maze.cell_of(t.global_position), 999))
				if d < best:
					best = d
					goal = maze.cell_of(t.global_position)
	var p := maze.path(from, goal)
	# if the target is right here, block the way they're facing instead
	if p.size() < 3:
		var f := cat.forward()
		var step := Vector2i(roundi(f.x), roundi(f.z))
		if step == Vector2i.ZERO:
			step = Vector2i(0, -1)
		p.clear()
		p.append(from)
		var c := from
		for i in count:
			var nb := c + step
			if not maze.is_open(c, nb):
				break
			p.append(nb)
			c = nb
	return p.slice(0, count + 1)


## Raise a wall 1-2 cells ahead of the leader, on the way they were going,
## and sink one somewhere else so the maze never closes off.
func _reroute(cat: Cat) -> void:
	var route := _route_ahead(cat, 4)
	var block := []
	for i in range(1, mini(route.size() - 1, 3)):
		var w := maze.wall_between(route[i], route[i + 1])
		if not maze.wall_up(w[0], w[1], w[2]):
			block = w
			break
	if block.is_empty() and route.size() >= 2:
		block = maze.wall_between(route[0], route[1])
	var open := _random_closed_near(cat.cell(), 4)
	var flash := []
	if not block.is_empty():
		flash.append(block)
	if not open.is_empty():
		flash.append(open)
	maze.flash_walls(flash, true)
	AudioDirector.sfx("buzzer", 1.6, -8.0)
	await _wait(Tuning.RIG_WARN)
	maze.flash_walls(flash, false)
	if not open.is_empty():
		maze.move_wall(open[0], open[1], open[2], false)
	if not block.is_empty():
		maze.move_wall(block[0], block[1], block[2], true, 0.7)
		if not maze.all_connected():
			maze.repair(cat.cell())
	Juice.shake(0.35)
	AudioDirector.sfx("hit_thump", 0.45, 0.0)
	Events.rig_started.emit("REROUTE", cat.slot)


func _random_closed_near(c: Vector2i, radius: int) -> Array:
	var cands := []
	for w in maze.inner_walls():
		if not maze.wall_up(w[0], w[1], w[2]):
			continue
		var wc := Vector2i(w[1], w[2])
		if absi(wc.x - c.x) + absi(wc.y - c.y) <= radius:
			cands.append(w)
	if cands.is_empty():
		return []
	return cands[randi() % cands.size()]


func _turntable(cat: Cat) -> void:
	var c := cat.cell()
	var origin := Vector2i(clampi(c.x - 1, 0, Tuning.GRID - 3), clampi(c.y - 1, 1, Tuning.GRID - 3))
	var slots := []
	for x in range(origin.x, origin.x + 3):
		for z in range(origin.y + 1, origin.y + 3):
			if maze.wall_up("h", x, z):
				slots.append(["h", x, z])
	for x in range(origin.x + 1, origin.x + 3):
		for z in range(origin.y, origin.y + 3):
			if maze.wall_up("v", x, z):
				slots.append(["v", x, z])
	maze.flash_walls(slots, true)
	AudioDirector.sfx("buzzer", 1.3, -8.0)
	await _wait(Tuning.RIG_WARN)
	maze.flash_walls(slots, false)
	Events.rig_started.emit("TURNTABLE", cat.slot)
	Juice.shake(0.25)
	await maze.turntable(origin)


## Both screens cut to a fake ad. Behind it, the maze gets shuffled hard.
func _commercial(cat: Cat) -> void:
	Events.rig_started.emit("COMMERCIAL", cat.slot)
	get_tree().paused = true
	await get_tree().create_timer(0.4, true, false, true).timeout
	var walls := maze.inner_walls()
	walls.shuffle()
	var opened := 0
	var closed := 0
	for w in walls:
		var up := maze.wall_up(w[0], w[1], w[2])
		if up and opened < 5:
			maze.move_wall(w[0], w[1], w[2], false, 0.01)
			opened += 1
		elif not up and closed < 5 and not _cat_near_wall(w):
			maze.move_wall(w[0], w[1], w[2], true, 0.01)
			closed += 1
	maze.repair(cat.cell())
	await get_tree().create_timer(2.4, true, false, true).timeout
	get_tree().paused = false
	Events.rig_ended.emit("COMMERCIAL")


func _cat_near_wall(w: Array) -> bool:
	var centre: Vector3
	if w[0] == "h":
		centre = Vector3((w[1] - (Tuning.GRID - 1) * 0.5) * Tuning.CELL, 0, (w[2] - Tuning.GRID * 0.5) * Tuning.CELL)
	else:
		centre = Vector3((w[1] - Tuning.GRID * 0.5) * Tuning.CELL, 0, (w[2] - (Tuning.GRID - 1) * 0.5) * Tuning.CELL)
	for c in Game.cats:
		if c.global_position.distance_to(centre) < Tuning.CELL * 0.75:
			return true
	for r in get_tree().get_nodes_in_group("rejects"):
		if r.global_position.distance_to(centre) < Tuning.CELL * 0.6:
			return true
	return false
