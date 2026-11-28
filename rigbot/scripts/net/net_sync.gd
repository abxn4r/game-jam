class_name NetSync
extends Node
# Packs the host's match into snapshots and unpacks them on the client.
# The client's cats, Rejects, Fan and tapes are puppets: they ease toward the latest snapshot,
# extrapolating a little with the velocity so 30 Hz still looks smooth.

var active := false
var maze: Maze
var rig_board: RigBoard
var fan: Fan
var director: ShowDirector
var rejects: Dictionary = {}       # net id -> Reject (client side)
var _last_walls := 0.0
var _seq := 0


func setup(m: Maze, board: RigBoard, the_fan: Fan, dir: ShowDirector) -> void:
	maze = m
	rig_board = board
	fan = the_fan
	director = dir
	rejects.clear()
	active = true


# ------------------------------------------------------------------ host
func build_snapshot() -> Dictionary:
	_seq += 1
	var cats := []
	for c in Game.cats:
		cats.append([c.global_position, c.linear_velocity, c.yaw, c.tapes, c.item, c.under, c.out_of_play,
			maxf(0.0, c.ghost_until - Game.now()), c.size_scale, c.icy, maxf(0.0, c.locked_until - Game.now()),
			maxf(0.0, c.invuln_until - Game.now()), c.spring_ready, c.slam_ready_frac(), c.visible])
	var rej := []
	for r in director.rejects:
		if is_instance_valid(r):
			rej.append([r.net_id, r.def.id, r.global_position, r.rotation.y, r.is_flat(), r.hunting])
	var tapes := []
	for t in Game.pickups.tapes:
		if is_instance_valid(t):
			tapes.append([t.net_id, t.global_position])
	var boxes := []
	for b in Game.pickups.boxes:
		boxes.append(b.ready_to_take())
	var snap := {
		"seq": _seq,
		"t": Game.match_time,
		"act": Game.act,
		"state": Game.state,
		"cats": cats,
		"rej": rej,
		"tapes": tapes,
		"boxes": boxes,
		"fan": [fan.active, fan.global_position, fan.rotation.y] if is_instance_valid(fan) else [false, Vector3.ZERO, 0.0],
		"door": [maze.door.col, maze.door.broken, maze.door.armed],
		# during the ending each laptop does its own lighting (the loser's goes dark)
		"env": [maze.lights_are_on() or Game.state == "ENDING", maze.wet, maze._flicker],
		"rig": [rig_board.running, rig_board.next_rig, rig_board.time_to_next()],
	}
	# every two seconds the whole wall grid goes over the reliable channel, so a lost or
	# reordered wall move can never leave the two sets different for long
	if Game.now() - _last_walls > 2.0:
		_last_walls = Game.now()
		Net.send_world("walls", [pack_walls()])
	return snap


func pack_walls() -> PackedByteArray:
	var out := PackedByteArray()
	for col in maze.h:
		for b in col:
			out.append(1 if b else 0)
	for col in maze.v:
		for b in col:
			out.append(1 if b else 0)
	return out


func _unpack_walls(bytes: PackedByteArray) -> void:
	var n := Tuning.GRID
	var hh := []
	var vv := []
	var i := 0
	for x in n:
		hh.append([])
		for z in n + 1:
			hh[x].append(bytes[i] == 1)
			i += 1
	for x in n + 1:
		vv.append([])
		for z in n:
			vv[x].append(bytes[i] == 1)
			i += 1
	maze.net_fix_walls(hh, vv)


# ------------------------------------------------------------------ client
var _last_seq := -1


func apply_snapshot(s: Dictionary) -> void:
	if not active or maze == null:
		return
	if int(s.seq) <= _last_seq:
		return
	_last_seq = int(s.seq)
	Game.match_time = float(s.t)
	Game.act = int(s.act)
	if Game.state != "RESULTS" and Game.state != "ENDING":
		Game.state = str(s.state)
	for i in mini(s.cats.size(), Game.cats.size()):
		var c: Cat = Game.cats[i]
		var d: Array = s.cats[i]
		c.net_apply(d)
	_apply_rejects(s.rej)
	Game.pickups.apply_snapshot(s.tapes, s.boxes)
	var f: Array = s.fan
	if bool(f[0]) and not fan.active:
		fan.wake(f[1])
	elif not bool(f[0]) and fan.active:
		fan.sleep()
	fan.net_target = f[1]
	fan.net_yaw = float(f[2])
	maze.door.net_apply(int(s.door[0]), bool(s.door[1]), bool(s.door[2]))
	if Game.state != "ENDING":
		maze.set_lights(bool(s.env[0]))
	if bool(s.env[1]) != maze.wet:
		maze.set_wet(bool(s.env[1]))
	maze.set_flicker(float(s.env[2]))
	rig_board.running = bool(s.rig[0])
	rig_board.next_rig = str(s.rig[1])
	rig_board.next_at = Game.now() + float(s.rig[2])



func _apply_rejects(list: Array) -> void:
	var seen := {}
	for e in list:
		var id := int(e[0])
		seen[id] = true
		var r: Reject = rejects.get(id)
		if r == null or not is_instance_valid(r):
			var def := _cat_def(str(e[1]))
			r = Reject.new()
			r.net_id = id
			maze.add_child(r)
			r.setup(maze, def, e[2])
			rejects[id] = r
		r.net_apply(e[2], float(e[3]), bool(e[4]), bool(e[5]))
	for id in rejects.keys():
		if not seen.has(id):
			if is_instance_valid(rejects[id]):
				rejects[id].queue_free()
			rejects.erase(id)


func _cat_def(id: String) -> Dictionary:
	for d in Tuning.CATS:
		if d.id == id:
			return d
	return Tuning.INTERN if id == "intern" else Tuning.CATS[0]


func apply_world(op: String, args: Array) -> void:
	if maze == null:
		return
	maze.net_replay = true
	match op:
		"move_wall":
			maze.move_wall(args[0], args[1], args[2], args[3], args[4])
		"flash_walls":
			maze.flash_walls(args[0], args[1])
		"turntable":
			maze.turntable(args[0], args[1])
		"open_trapdoor":
			maze.open_trapdoor(args[0], args[1], args[2])
		"close_trapdoor":
			maze.close_trapdoor(args[0])
		"door_dodge":
			maze.door.dodge_to(int(args[0]))
		"door_break":
			maze.door.show_broken()
		"walls":
			_unpack_walls(args[0])
	maze.net_replay = false


# ------------------------------------------------------------------ event args
## Nodes can't cross the wire, so cats go as their slot, Rejects as their id, anything else
## (tapes, walls) as a position.
func encode(v: Variant) -> Variant:
	if v is Cat:
		# tape count rides along so "TAPE 2/3" is right even if the snapshot hasn't landed yet
		return {"cat": v.slot, "tapes": v.tapes}
	if v is Reject:
		return {"rej": v.net_id, "pos": v.global_position}
	if v is Node3D:
		return {"pos": (v as Node3D).global_position}
	if v is Node:
		return null
	return v


func decode(v: Variant) -> Variant:
	if v is Dictionary:
		if v.has("cat"):
			var s := int(v.cat)
			if s >= Game.cats.size():
				return null
			Game.cats[s].tapes = int(v.get("tapes", Game.cats[s].tapes))
			return Game.cats[s]
		if v.has("rej") and rejects.has(int(v.rej)) and is_instance_valid(rejects[int(v.rej)]):
			return rejects[int(v.rej)]
		if v.has("pos"):
			var m := Marker3D.new()
			add_child(m)
			m.global_position = v.pos
			get_tree().create_timer(0.5).timeout.connect(m.queue_free)
			return m
	return v


func stop() -> void:
	active = false
	for id in rejects:
		if is_instance_valid(rejects[id]):
			rejects[id].queue_free()
	rejects.clear()
	_last_seq = -1
