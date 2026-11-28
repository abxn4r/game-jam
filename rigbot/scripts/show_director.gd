class_name ShowDirector
extends Node
# Runs the episode while it's live: acts, Rejects, the Fan, overtime, and all the
# feedback (sounds, sparks, popups, Rigbot's barks, scares). Listens to Events only.

signal finished(winner: int)

var maze: Maze
var rig_board: RigBoard
var fan: Fan
var rejects: Array = []
var playing := false
var _scared: Dictionary = {}
var _reject_pool: Array = []
var _overtime := false
var _reject_ids := 0


func _ready() -> void:
	Events.toy_hit.connect(_on_toy_hit)
	Events.bump.connect(func(a, _b, p: Vector3) -> void:
		AudioDirector.sfx("squeak", float(a.def.get("squeak", 1.0)) * 1.1, -12.0)
		Juice.sparks(p + Vector3.UP * 0.3, Vector3.UP, 2.0))
	Events.wall_hit.connect(_on_wall_hit)
	Events.combo.connect(_on_combo)
	Events.slam_used.connect(func(_c) -> void: AudioDirector.sfx("slam_whoosh", randf_range(0.95, 1.1), -6.0))
	Events.tape_picked.connect(_on_tape)
	Events.tape_dropped.connect(_on_tape_dropped)
	Events.door_hit.connect(_on_door_hit)
	Events.door_dodged.connect(_on_door_dodged)
	Events.caught.connect(_on_caught)
	Events.reject_flattened.connect(_on_flattened)
	Events.fan_touched.connect(_on_fan)
	Events.fell.connect(_on_fell)
	Events.bounced_up.connect(_on_bounced_up)
	Events.item_got.connect(_on_item_got)
	Events.item_used.connect(_on_item_used)
	Events.rig_warn.connect(_on_rig_warn)
	Events.rig_started.connect(_on_rig_started)
	Events.act_changed.connect(_on_act_changed)
	Events.overtime.connect(func() -> void:
		AudioDirector.music_stop()
		Events.banner.emit("OVERTIME", "the lights aren't coming back", Color("#FF5A4E"), 2.5))


## Runs on both laptops (the client gets act changes relayed), so it only does sound and screen.
func _on_act_changed(a: int) -> void:
	if a == 2:
		AudioDirector.music_pitch(0.94)
		AudioDirector.hum(true, -24.0)
	elif a == 3:
		AudioDirector.music_stop()
		AudioDirector.hum(true, -16.0)
		var who := ""
		for c in Game.cats:
			if is_instance_valid(c) and c.tapes >= Tuning.TAPES_NEEDED:
				who = c.def.name
		Events.banner.emit("ON AIR", "%s has all three tapes. Find the door." % who, Color("#FF2A2A"), 2.6)


func begin(m: Maze, board: RigBoard, the_fan: Fan) -> void:
	maze = m
	rig_board = board
	fan = the_fan
	playing = true
	_overtime = false
	_scared.clear()
	_reject_pool = Tuning.CATS.duplicate()
	for c in Game.cats:
		_reject_pool = _reject_pool.filter(func(d) -> bool: return d.id != c.def.id)
	_reject_pool.shuffle()
	# Act 1 is calm: no Rejects until Act 2, so new players learn to drive first
	maze.set_flicker(0.0)
	rig_board.start(m)


func end() -> void:
	playing = false
	if rig_board:
		rig_board.stop()
	if fan and is_instance_valid(fan):
		fan.sleep()
	for r in rejects:
		if is_instance_valid(r):
			r.queue_free()
	rejects.clear()


func _spawn_reject(c: Vector2i) -> void:
	if _reject_pool.is_empty():
		_reject_pool = Tuning.CATS.duplicate()
	var r := Reject.new()
	_reject_ids += 1
	r.net_id = _reject_ids
	maze.add_child(r)
	r.setup(maze, _reject_pool.pop_back(), maze.cell_center(c) + Vector3(1.5, 0, 1.5))
	r.speed = Tuning.REJECT_SPEED_ACT3 if Game.act >= 3 else Tuning.REJECT_SPEED
	rejects.append(r)
	AudioDirector.sfx("static", 0.45, -6.0)


func _far_cell() -> Vector2i:
	var best := Vector2i(Maze.MID, 2)
	var bd := -1.0
	for i in 16:
		var c := Vector2i(randi() % Tuning.GRID, randi() % Tuning.GRID)
		var d := INF
		for cat in Game.cats:
			d = minf(d, maze.cell_center(c).distance_to(cat.global_position))
		if d > bd:
			bd = d
			best = c
	return best


func _physics_process(delta: float) -> void:
	if not playing:
		return
	Game.match_time += delta
	var t := Game.match_time
	if Game.act == 1 and t >= Tuning.ACT2_AT:
		Game.set_act(2)
		_spawn_reject(_far_cell())
		if Game.mode != Game.Mode.ATTRACT:
			fan.wake(maze.cell_center(_far_cell()) + Vector3(1.6, 0, -1.6))
		maze.set_flicker(0.5)
		AudioDirector.say("act2", 2)
	if Game.act < 3:
		for c in Game.cats:
			if c.tapes >= Tuning.TAPES_NEEDED:
				_start_act3(c)
				break
	if not _overtime and t >= Tuning.OVERTIME_AT:
		_overtime = true
		Game.state = "OVERTIME"
		maze.set_lights(false)
		maze.set_flicker(0.0)
		AudioDirector.say("overtime", 3)
		Events.overtime.emit()
		for r in rejects:
			r.speed = Tuning.REJECT_SPEED_ACT3 * 1.15
	if t >= Tuning.HARD_CAP:
		_finish_by_tapes()
		return
	# made it through the door?
	var line := -Tuning.GRID * Tuning.CELL * 0.5 - 0.7
	for c in Game.cats:
		if is_instance_valid(c) and not c.out_of_play and c.global_position.z < line and maze.door.broken and c.tapes >= Tuning.TAPES_NEEDED:
			_escape(c)
			return


func _start_act3(_leader: Cat) -> void:
	Game.set_act(3)
	maze.door.set_armed(true)
	maze.set_flicker(0.9)
	AudioDirector.say("on_air", 3)
	if rejects.size() < Tuning.MAX_REJECTS:
		_spawn_reject(_far_cell())
	for r in rejects:
		r.speed = Tuning.REJECT_SPEED_ACT3


func _escape(c: Cat) -> void:
	playing = false
	Game.winner = c.slot
	Events.escaped.emit(c)
	AudioDirector.sfx("crowd_ooh", 1.0, 2.0)
	AudioDirector.say("escaped", 3)
	finished.emit(c.slot)


func _finish_by_tapes() -> void:
	playing = false
	var a: int = Game.cats[0].tapes
	var b: int = Game.cats[1].tapes
	Game.winner = -1 if a == b else (0 if a > b else 1)
	AudioDirector.say("cancelled" if Game.winner < 0 else "time_up", 3)
	finished.emit(Game.winner)


# ------------------------------------------------------------------ feedback
func _local(c) -> bool:
	return is_instance_valid(c) and c.slot == Game.local_slot


func _on_toy_hit(att: Cat, vic: Cat, speed: float, point: Vector3) -> void:
	AudioDirector.sfx("hit_thump", randf_range(0.9, 1.1), -2.0 + minf(speed / 4.0, 4.0))
	AudioDirector.sfx("squeak", float(vic.def.get("squeak", 1.0)) * randf_range(0.92, 1.08), -4.0)
	Juice.sparks(point + Vector3.UP * 0.4, (vic.global_position - att.global_position).normalized() + Vector3.UP * 0.5, speed, att.team_color.lightened(0.3))
	if _local(att) or _local(vic):
		Juice.shake(clampf(speed / 30.0, 0.12, 0.55))
	if speed >= 10.0:
		Juice.hitstop(Tuning.HITSTOP_LONG if speed > 17.0 else Tuning.HITSTOP_SHORT)


func _on_wall_hit(cat: Cat, _wall: Node, speed_in: float, point: Vector3) -> void:
	AudioDirector.bounce(speed_in)
	var n := cat.global_position - point
	n.y = 0.0
	Juice.sparks(point + Vector3.UP * 0.3, n.normalized() + Vector3.UP * 0.5, speed_in * 0.6)
	if speed_in > 12.0:
		Juice.dust(point + Vector3.UP * 0.4, 5)
		AudioDirector.sfx("wall_slam", randf_range(0.9, 1.1), -5.0)
	if _local(cat):
		Juice.shake(clampf(speed_in / 45.0, 0.04, 0.4))


func _on_combo(cat: Cat, count: int) -> void:
	var words := {3: "TRIPLE BOUNCE", 4: "QUAD BOUNCE", 5: "PINBALL WIZARD"}
	var text: String = words.get(count, "x%d BOUNCE" % count)
	Juice.popup(text, cat.global_position + Vector3.UP * 0.4, Color("#FFD23F"), 60, 1.2, "combo_%d" % cat.slot)
	if count == 3:
		AudioDirector.say("combo", 1, true)


func _on_tape(cat: Cat, tape: Node3D) -> void:
	AudioDirector.sfx("aura_ding", 1.0 + cat.tapes * 0.12, -2.0)
	Juice.sparks(tape.global_position, Vector3.UP, 10.0, Color("#FFE08A"))
	Juice.popup("TAPE %d/%d" % [cat.tapes, Tuning.TAPES_NEEDED], tape.global_position, cat.team_color.lightened(0.3), 56)
	if cat.tapes < Tuning.TAPES_NEEDED:
		AudioDirector.say("tape", 1, true)


func _on_tape_dropped(cat: Cat, reason: String) -> void:
	if reason == "STOLEN":
		Juice.popup("STOLEN!", cat.global_position + Vector3.UP * 0.6, Color("#FF6B6B"), 64)
		AudioDirector.say("tape_steal", 2, true)
		Events.feed.emit("%s knocked a tape off %s" % [Game.cat_name(1 - cat.slot), cat.def.name], Color("#FF6B6B"))


func _on_door_hit(cat: Cat, speed: float, opened: bool) -> void:
	if opened:
		Juice.hitstop(0.12)
		Juice.shake(0.8)
		Juice.dust(cat.global_position, 14, Color(1, 1, 1, 0.6))
		AudioDirector.sfx("wall_slam", 0.7, 3.0)
		return
	Game.stat_add(cat.slot, "door_fails")
	if not _local(cat):
		return
	if cat.tapes < Tuning.TAPES_NEEDED:
		Juice.popup("NEED %d TAPES" % Tuning.TAPES_NEEDED, cat.global_position + Vector3.UP * 0.5, Color.WHITE, 52)
	else:
		Juice.popup("TOO SLOW: %d m/s" % int(speed), cat.global_position + Vector3.UP * 0.5, Color("#FFD23F"), 52)
		Juice.popup("bounce or SLAM into it", cat.global_position, Color(1, 1, 1, 0.85), 34)
		AudioDirector.say("door_too_slow", 2, true)


func _on_door_dodged() -> void:
	Juice.shake(0.3)
	AudioDirector.sfx("squeak", 0.6, -2.0)
	AudioDirector.say("door_dodge", 3)
	Events.banner.emit("NOT SO FAST", "the door moved", Color("#FFD23F"), 1.6)


func _on_caught(cat: Cat, _by: Node, served: Cat) -> void:
	Juice.hitstop(Tuning.HITSTOP_LONG)
	AudioDirector.sfx("noclip", 1.2, 0.0)
	AudioDirector.sfx("crowd_ooh", 1.1, -4.0)
	Juice.popup("BOUNCED BACK", cat.global_position + Vector3.UP * 0.6, Color("#FF5A4E"), 64)
	if served:
		Juice.popup("SERVED!", served.global_position + Vector3.UP * 0.6, served.team_color.lightened(0.3), 64)
		AudioDirector.say("served", 2)
	else:
		AudioDirector.say("caught", 2)
	if Game.is_human(cat.slot) and not _scared.has(cat.slot):
		_scared[cat.slot] = true
		Events.scare.emit(cat.slot, "reject")


func _on_flattened(r: Node3D, by: Node) -> void:
	AudioDirector.sfx("squeak", 0.55, 0.0)
	Juice.dust(r.global_position + Vector3.UP * 0.2, 8)
	Juice.popup("FLATTENED", r.global_position + Vector3.UP * 0.3, Color("#FFD23F"), 56)
	if by is Cat:
		AudioDirector.say("flattened", 1, true)


func _on_fan(cat: Cat) -> void:
	AudioDirector.sfx("static", 0.8, 2.0)
	if Game.is_human(cat.slot):
		Events.scare.emit(cat.slot, "fan")
	AudioDirector.say("fan", 2)


func _on_fell(cat: Cat) -> void:
	AudioDirector.sfx("noclip", 0.9, -1.0)
	if _local(cat):
		AudioDirector.say("flooded", 2, true)


func _on_bounced_up(cat: Cat) -> void:
	AudioDirector.sfx("bounce_2", 0.6, 2.0)
	Juice.ring(cat.global_position, 2.0, Color(0.7, 0.9, 1.0, 0.8), 0.5)


func _on_item_got(cat: Cat, it: String) -> void:
	AudioDirector.sfx("card_slam", 1.2, -4.0)
	if _local(cat):
		Events.feed.emit("PROP BOX: %s, %s" % [it, Items.BLURB.get(it, "")], Color("#9EE6FF"))


func _on_item_used(cat: Cat, it: String) -> void:
	match it:
		"LAUGH TRACK":
			AudioDirector.sfx("crowd_ooh", 1.3, 3.0)
		"CUE CARD":
			AudioDirector.sfx("buzzer", 1.4, -2.0)
			Events.feed.emit("%s held up a CUE CARD" % cat.def.name, Color("#9EE6FF"))
		"NOCLIP":
			AudioDirector.sfx("noclip", 1.6, -2.0)
		"SPRING":
			AudioDirector.sfx("bounce_3", 1.4, 0.0)


func _on_rig_warn(rig: String, slot: int) -> void:
	var titles := {
		"REROUTE": ["REROUTE", "Rigbot is moving walls"],
		"TURNTABLE": ["TURNTABLE", "this part of the set is rotating"],
		"TRAPDOORS": ["TRAPDOORS", "watch the floor"],
		"LIGHTS OUT": ["LIGHTS OUT", "budget cuts"],
		"WET FLOOR": ["WET FLOOR", "someone spilled the pool"],
		"SIZE SWAP": ["SIZE SWAP", "the leader shrinks"],
		"SWAP": ["CONTESTANT SWAP", "you're switching places"],
		"COMMERCIAL": ["COMMERCIAL BREAK", ""],
	}
	var t: Array = titles.get(rig, [rig, ""])
	var who := "" if slot < 0 else "  ·  aimed at %s" % Game.cat_name(slot)
	if rig != "COMMERCIAL":
		Events.banner.emit(t[0], str(t[1]) + who, Color("#FF7A1A"), 2.0)
	AudioDirector.say("rig_" + rig.to_lower().replace(" ", "_"), 2)


func _on_rig_started(rig: String, _slot: int) -> void:
	if rig == "LIGHTS OUT":
		AudioDirector.sfx("static", 0.6, -2.0)
