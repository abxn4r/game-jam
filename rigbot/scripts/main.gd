extends Node3D
# Game flow: title (bots driving round a live maze) -> mode select -> cold open -> the episode
# -> ending -> results -> rematch. Also pause, attract mode when nobody's touched a key,
# and a self-test: `-- --autotest [--shots]` plays a bot-vs-bot Solo match and saves screenshots.

var world: Node3D
var env: Environment
var sun: DirectionalLight3D
var maze: Maze
var pickups: Pickups
var director: ShowDirector
var rig_board: RigBoard
var fan: Fan
var cam: ChaseCamera
var hud: HUD
var screens: Screens
var debug_overlay: DebugOverlay
var tv: RigbotTV
var sync: NetSync
var remote_view: Camera3D       # host's stand-in for the other laptop's camera (the Fan checks it)
var _cutins := 0
var _shot_prefix := ""

var _flow := 0
var _idle := 0.0
var _match_nodes: Array[Node] = []
var _paused_from := ""
var _shots := false
var _under_blend := 0.0
var _dark := false

const AMBIENT := Color("#E3CF96")
const AMBIENT_UNDER := Color("#9CC9D6")
const FOG := Color("#7A6A3E")
const FOG_UNDER := Color("#5D8792")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	var args := OS.get_cmdline_user_args()
	Game.autotest = args.has("--autotest")
	_shots = args.has("--shots")
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	Juice.world = world
	_build_environment()
	cam = ChaseCamera.new()
	world.add_child(cam)
	cam.current = true
	Game.viewers = [cam]
	rig_board = RigBoard.new()
	rig_board.add_to_group("rig_board")
	world.add_child(rig_board)
	director = ShowDirector.new()
	world.add_child(director)
	director.finished.connect(_on_finished)
	hud = HUD.new()
	add_child(hud)
	screens = Screens.new()
	add_child(screens)
	debug_overlay = DebugOverlay.new()
	add_child(debug_overlay)
	Events.lights.connect(_on_lights)
	Events.rig_warn.connect(_maybe_cut_in)
	sync = NetSync.new()
	sync.name = "NetSync"
	world.add_child(sync)
	Net.sync = sync
	remote_view = Camera3D.new()
	world.add_child(remote_view)
	Net.hosting_started.connect(func(ip: String) -> void:
		screens.show_lobby("HOSTING", "On %s. On the other laptop, press J." % ip))
	Net.host_found.connect(func(ip: String) -> void:
		screens.show_lobby("FOUND A HOST", "Connecting to %s ..." % ip))
	Net.connected_to_host.connect(func() -> void:
		screens.show_lobby("CONNECTED", "Waiting for the host to start."))
	Net.peer_joined.connect(func() -> void:
		if Game.state == "LOBBY":
			start_match(Game.Mode.HOST))
	Net.match_start_received.connect(_client_start)
	Net.finished_received.connect(_client_finished)
	Net.rematch_requested.connect(func() -> void:
		if Game.state == "RESULTS":
			start_match(Game.Mode.HOST))
	Net.connection_lost.connect(_on_connection_lost)
	AudioDirector.hum(true, -30.0)
	AudioDirector.music("elevator_loop", -17.0)
	if args.has("--autohost") or args.has("--autojoin"):
		_run_net_test(args.has("--autohost"))
	elif Game.autotest:
		_run_autotest()
	else:
		go_title()


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#15120A")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = FOG
	env.fog_density = 0.034
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.95
	env.adjustment_contrast = 1.05
	we.environment = env
	world.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 35, 0)
	sun.light_color = Color("#FFF0C8")
	sun.light_energy = 0.38
	sun.shadow_enabled = false
	world.add_child(sun)


# ------------------------------------------------------------------ setup
func _new_flow() -> int:
	_flow += 1
	return _flow


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func _real_wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _clear_match() -> void:
	director.end()
	sync.stop()
	_cutins = 0
	Game.viewers = [cam]
	for n in _match_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_match_nodes.clear()
	Game.cats = []
	AudioDirector.stop_voice()
	Juice.reset_time()
	get_tree().paused = false


func _build_set(maze_seed: int) -> void:
	if maze:
		maze.queue_free()
		maze = null
	if pickups:
		pickups.queue_free()
	if fan:
		fan.queue_free()
	maze = Maze.new()
	maze.name = "Maze"
	world.add_child(maze)
	maze.build(maze_seed)
	Game.maze = maze
	pickups = Pickups.new()
	world.add_child(pickups)
	pickups.build(maze)
	Game.pickups = pickups
	fan = Fan.new()
	world.add_child(fan)
	fan.setup(maze)
	for s in 2:
		var pad: Node3D = (load("res://assets/models/noclip/spawn_pad.glb") as PackedScene).instantiate()
		MatUtil.override_named(pad, "mat_team", MatUtil.flat(Tuning.TEAM_COLORS[s].darkened(0.15), 0.6))
		maze.add_child(pad)
		pad.position = maze.cell_center(maze.spawn_cells[s])
	tv = RigbotTV.new()
	maze.add_child(tv)
	tv.position = Vector3(0, 0.2, -Tuning.GRID * Tuning.CELL * 0.5 - 8.4)
	tv.scale = Vector3.ONE * 0.5
	tv.build()
	_dark = false
	_on_lights(true)


func _pick_defs(mode: int) -> Array:
	var pool: Array = Tuning.CATS.duplicate()
	pool.shuffle()
	var defs: Array = [pool[0], pool[1]]
	if mode == Game.Mode.SOLO:
		defs[1] = Tuning.INTERN
	return defs


func _spawn_cats(mode: int, defs: Array = []) -> void:
	if defs.is_empty():
		defs = _pick_defs(mode)
	var sources: Array = []
	for slot in 2:
		var src: Node
		match mode:
			Game.Mode.SOLO:
				src = PlayerInput.new() if slot == 0 and not Game.autotest else BotDriver.new()
			Game.Mode.HOST:
				if slot == 0:
					src = BotDriver.new() if Game.autotest else PlayerInput.new()
				else:
					src = NetInput.new()
			Game.Mode.JOIN:
				# the client only drives its own cat, through the network; the other is a puppet
				if slot == 1:
					src = BotDriver.new() if Game.autotest else PlayerInput.new()
				else:
					src = Node.new()
			_:
				src = BotDriver.new()
		src.name = "Input%d" % slot
		world.add_child(src)
		_match_nodes.append(src)
		sources.append(src)
	var cats := []
	for slot in 2:
		var c := Cat.new()
		world.add_child(c)
		c.setup(defs[slot], slot, sources[slot])
		c.reset_for_match(maze.cell_center(maze.spawn_cells[slot]), PI)
		_match_nodes.append(c)
		cats.append(c)
	for slot in 2:
		if sources[slot] is BotDriver:
			var b: BotDriver = sources[slot]
			b.me = cats[slot]
			b.rival = cats[1 - slot]
			b.maze = maze
			b.skill = 0.75 if defs[slot].id == "intern" else 0.9
	Game.cats = cats
	Game.local_slot = 1 if mode == Game.Mode.JOIN else 0
	if mode == Game.Mode.JOIN:
		Net.local_source = sources[1]
		Net.local_camera = cam
		# a self-test bot on the client steers from the puppet's position, so let it run
		cats[1].input_enabled = Game.autotest


func _set_input(on: bool) -> void:
	for c in Game.cats:
		c.input_enabled = on


# ------------------------------------------------------------------ screens
func go_title() -> void:
	_new_flow()
	if Net.role != Net.Role.OFF:
		Net.stop()
	_clear_match()
	Game.state = "TITLE"
	Game.reset_match(Game.Mode.ATTRACT)
	_build_set(randi())
	_spawn_cats(Game.Mode.ATTRACT)
	cam.follow(Game.cats[0])
	hud.visible = false
	screens.show_only("title")
	_set_input(true)
	_idle = 0.0
	AudioDirector.music("elevator_loop", -17.0)
	AudioDirector.music_pitch(1.0)


func go_mode_select() -> void:
	Game.state = "MODE_SELECT"
	screens.show_only("mode")
	AudioDirector.sfx("card_slam", 1.1, -4.0)
	_idle = 0.0


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	_idle = 0.0
	var k: int = event.physical_keycode
	if k == KEY_F3:
		return
	match Game.state:
		"TITLE":
			go_mode_select()
		"MODE_SELECT":
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				start_match(Game.Mode.SOLO)
			elif k == KEY_H and Net.available():
				_go_lobby(true)
			elif k == KEY_J and Net.available():
				_go_lobby(false)
			elif k == KEY_S:
				Game.scares_on = not Game.scares_on
				screens.refresh_mode()
			elif k == KEY_ESCAPE:
				go_title()
		"LOBBY":
			if k == KEY_ESCAPE:
				Net.stop()
				go_mode_select()
		"ATTRACT":
			go_title()
		"RESULTS":
			if k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER:
				if Game.mode == Game.Mode.JOIN:
					Net.request_rematch()
					Events.banner.emit("REMATCH?", "waiting for the host", Color.WHITE, 1.5)
				else:
					start_match(Game.mode if Game.mode != Game.Mode.ATTRACT else Game.Mode.SOLO)
			elif k == KEY_ESCAPE:
				Net.stop()
				go_title()
		"PAUSED":
			if k == KEY_ESCAPE:
				_resume()
			elif k == KEY_Q:
				go_title()
		_:
			# no pausing a networked match: the other laptop would freeze too
			if k == KEY_ESCAPE and Game.mode == Game.Mode.SOLO:
				_pause()
			elif Game.mode == Game.Mode.ATTRACT:
				go_title()


func _pause() -> void:
	_paused_from = Game.state
	Game.state = "PAUSED"
	get_tree().paused = true
	Engine.time_scale = 1.0
	screens.show_only("pause")


func _resume() -> void:
	Game.state = _paused_from
	get_tree().paused = false
	screens.show_only("")


func _process(delta: float) -> void:
	_update_atmosphere(delta)
	if Net.is_host():
		remote_view.global_transform = Net.remote_cam
		remote_view.fov = Net.remote_fov
	if Game.autotest:
		return
	if Game.state in ["TITLE", "MODE_SELECT", "RESULTS"] and Net.role == Net.Role.OFF:
		_idle += delta / maxf(Engine.time_scale, 0.05)
		if _idle > Tuning.IDLE_TO_ATTRACT:
			_idle = 0.0
			start_match(Game.Mode.ATTRACT)


## Warm and yellow up in the maze, blue and cold in the flooded floor, black when the lights die.
func _update_atmosphere(delta: float) -> void:
	var c: Cat = Game.local_cat()
	var want_under := 1.0 if c and c.under else 0.0
	_under_blend = lerpf(_under_blend, want_under, 1.0 - exp(-4.0 * delta))
	var amb := AMBIENT.lerp(AMBIENT_UNDER, _under_blend)
	var fog := FOG.lerp(FOG_UNDER, _under_blend)
	var energy := 0.85
	if _dark and _under_blend < 0.5:
		energy = 0.06
		fog = Color("#0B0906")
	env.ambient_light_color = env.ambient_light_color.lerp(amb, 1.0 - exp(-5.0 * delta))
	env.ambient_light_energy = lerpf(env.ambient_light_energy, energy, 1.0 - exp(-6.0 * delta))
	env.fog_light_color = env.fog_light_color.lerp(fog, 1.0 - exp(-5.0 * delta))
	sun.light_energy = lerpf(sun.light_energy, 0.0 if _dark else 0.38, 1.0 - exp(-6.0 * delta))


func _on_lights(on: bool) -> void:
	_dark = not on
	if not on:
		AudioDirector.hum(false)
	else:
		AudioDirector.hum(true, -24.0 if Game.act >= 2 else -30.0)


# ------------------------------------------------------------------ the episode
func start_match(mode: int) -> void:
	var f := _new_flow()
	_clear_match()
	Game.reset_match(mode)
	Game.state = "COLD_OPEN"
	screens.show_only("")
	var maze_seed := randi()
	var defs := _pick_defs(mode)
	if mode == Game.Mode.HOST:
		Net.send_match_start({"seed": maze_seed, "defs": [defs[0].id, defs[1].id]})
	await screens.fade_to(1.0, 0.25)
	if f != _flow:
		return
	_build_set(maze_seed)
	_spawn_cats(mode, defs)
	if mode == Game.Mode.HOST:
		sync.setup(maze, rig_board, fan, director)
		Game.viewers = [cam, remote_view]
	if not await _cold_open(f, mode):
		return
	Game.state = "PLAYING"
	_set_input(true)
	director.begin(maze, rig_board, fan)
	if _shots:
		_shot_series(f)


## The first six seconds: fade in on your cat, Rigbot's intro, 3-2-1. Same on both laptops.
func _cold_open(f: int, mode: int) -> bool:
	var me: Cat = Game.local_cat()
	cam.follow(me)
	hud.bind(me)
	hud.visible = true
	AudioDirector.music("elevator_loop", -17.0)
	AudioDirector.music_pitch(1.0)
	await _wait(0.3)
	screens.fade_to(0.0, 0.5)
	var d := AudioDirector.say("cold_open_solo" if mode == Game.Mode.SOLO else "cold_open", 3)
	Events.banner.emit("LIVE", "find 3 tapes · break the ON AIR door", Color("#FF4A3A"), 2.2)
	await _wait(clampf(d, 2.2, 3.6) if d > 0.0 else 3.0)
	if f != _flow:
		return false
	_maybe_shot("cold_open")
	for s in ["3", "2", "1"]:
		Events.banner.emit(s, "", Color.WHITE, 0.4)
		AudioDirector.sfx("beep", 1.0, -4.0)
		await _wait(0.55)
		if f != _flow:
			return false
	Events.banner.emit("BOUNCE!", "", Color("#FFD23F"), 0.6)
	AudioDirector.sfx("beep_go", 1.0, -2.0)
	return true


# ------------------------------------------------------------------ head-to-head
func _go_lobby(hosting: bool) -> void:
	_new_flow()
	Game.state = "LOBBY"
	var args := OS.get_cmdline_user_args()
	if hosting:
		if Net.host() != OK:
			screens.show_lobby("COULDN'T HOST", "Port %d is busy. Is another copy running?" % Net.PORT)
		return
	screens.show_lobby("LOOKING FOR A HOST", "Both laptops on the same hotspot. On the other one, press H.")
	for a in args:
		if a.begins_with("--join="):
			Net.join(a.trim_prefix("--join="))
			return
	Net.look_for_host()


func _client_start(info: Dictionary) -> void:
	var f := _new_flow()
	_clear_match()
	Game.reset_match(Game.Mode.JOIN)
	Game.state = "COLD_OPEN"
	screens.show_only("")
	await screens.fade_to(1.0, 0.25)
	if f != _flow:
		return
	var defs := [sync._cat_def(str(info.defs[0])), sync._cat_def(str(info.defs[1]))]
	_build_set(int(info.seed))
	_spawn_cats(Game.Mode.JOIN, defs)
	sync.setup(maze, rig_board, fan, director)
	await _cold_open(f, Game.Mode.JOIN)


func _client_finished(info: Dictionary) -> void:
	Game.match_time = float(info.time)
	Game.stats = info.stats
	_on_finished(int(info.winner))


## Host: the other laptop dropped, so the Intern takes over its cat. Client: back to the title.
func _on_connection_lost(reason: String) -> void:
	if Game.mode == Game.Mode.JOIN:
		Net.stop()
		go_title()
		Events.banner.emit("SIGNAL LOST", reason, Color("#FF5A4E"), 3.0)
		return
	if Game.state == "LOBBY":
		screens.show_lobby("SIGNAL LOST", reason)
		return
	if Game.mode == Game.Mode.HOST and Game.cats.size() == 2:
		Net.stop()
		Game.mode = Game.Mode.SOLO
		Game.viewers = [cam]
		var bot := BotDriver.new()
		world.add_child(bot)
		_match_nodes.append(bot)
		var c: Cat = Game.cats[1]
		bot.me = c
		bot.rival = Game.cats[0]
		bot.maze = maze
		c.input_source = bot
		Events.banner.emit("SIGNAL LOST", "the Intern is driving %s now" % c.def.name, Color("#FF5A4E"), 3.0)


## Now and then, during a rig, your screen cuts to the other contestant for a moment.
func _maybe_cut_in(_rig: String, _slot: int) -> void:
	if not Tuning.CUT_INS or Game.state != "PLAYING" or _cutins >= 2 or randf() > 0.4 or Game.autotest:
		return
	var me: Cat = Game.local_cat()
	if me == null or Game.cats.size() < 2:
		return
	var other: Cat = Game.cats[1 - me.slot]
	if other.under or other.out_of_play:
		return
	_cutins += 1
	var f := _flow
	await _wait(Tuning.RIG_WARN + 0.1)
	if f != _flow or Game.state != "PLAYING":
		return
	cam.follow(other)
	hud.show_live(other.def.name, other.team_color)
	await _wait(1.4)
	if f == _flow:
		cam.follow(me)
		hud.show_live("", Color.WHITE)


func _on_finished(winner: int) -> void:
	var f := _flow
	if Net.is_host():
		Net.send_finished({"winner": winner, "stats": Game.stats, "time": Game.match_time})
	Game.state = "ENDING"
	director.end()
	if winner < 0:
		_set_input(false)
	var me: Cat = Game.local_cat()
	if winner >= 0:
		var w: Cat = Game.cats[winner]
		cam.follow(w, false)
		Juice.slowmo(0.35, 1.2)
		for c in Game.cats:
			if c != w:
				c.input_enabled = false
		await _real_wait(1.6)
		if f != _flow:
			return
		_maybe_shot("ending")
		if me and me.slot != winner and Game.is_human(me.slot) and Game.mode != Game.Mode.ATTRACT:
			# left behind: your lights go out, then the face
			maze.set_lights(false)
			await _real_wait(0.9)
			Events.scare.emit(me.slot, "fan")
			await _real_wait(1.2)
	else:
		maze.set_lights(false)
		await _real_wait(1.5)
	if f != _flow:
		return
	_set_input(false)
	director.end()
	Game.state = "RESULTS"
	_idle = 0.0
	screens.show_results(winner, _superlatives(winner))
	screens.show_only("results")
	hud.visible = false
	cam.use_shot = true
	var p := maze.studio_point()
	cam.shot_pos = p + Vector3(3.0, 1.6, 4.0)
	cam.shot_look = p + Vector3(0, 0.8, 0)
	_maybe_shot("results")
	print("[match] RESULT winner=%d time=%.1f tapes=%d/%d stats=%s" % [winner, Game.match_time, Game.cats[0].tapes, Game.cats[1].tapes, JSON.stringify(Game.stats)])
	sync.active = false
	if Game.autotest:
		await _real_wait(1.0)
		print("[autotest] fps ", Engine.get_frames_per_second(), "  draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		get_tree().quit()
		return
	if Game.mode == Game.Mode.ATTRACT:
		await _wait(7.0)
		if f == _flow:
			start_match(Game.Mode.ATTRACT)


func _superlatives(winner: int) -> Array:
	var s: Array = Game.stats
	var out := []
	var pick := func(key: String) -> int:
		return 0 if float(s[0][key]) >= float(s[1][key]) else 1
	var k: int = pick.call("caught")
	if float(s[k].caught) >= 2:
		out.append("MOST BOUNCED BACK: %s (caught %dx)" % [Game.cat_name(k), int(s[k].caught)])
	k = pick.call("steals")
	if float(s[k].steals) >= 1:
		out.append("TAPE THIEF: %s (%d stolen)" % [Game.cat_name(k), int(s[k].steals)])
	k = pick.call("falls")
	if float(s[k].falls) >= 1:
		out.append("WENT SWIMMING: %s (%d trapdoors)" % [Game.cat_name(k), int(s[k].falls)])
	k = pick.call("best_combo")
	if float(s[k].best_combo) >= 3:
		out.append("PINBALL: %s (%d bounces in a row)" % [Game.cat_name(k), int(s[k].best_combo)])
	k = pick.call("door_fails")
	if float(s[k].door_fails) >= 2:
		out.append("KNOCKED POLITELY: %s (bounced off the door %dx)" % [Game.cat_name(k), int(s[k].door_fails)])
	k = pick.call("max_speed")
	out.append("TOP SPEED: %s (%d m/s)" % [Game.cat_name(k), int(s[k].max_speed)])
	return out.slice(0, 3)


# ------------------------------------------------------------------ self-test
func _run_autotest() -> void:
	print("[autotest] start")
	go_title()
	await _real_wait(2.5)
	_maybe_shot("title")
	go_mode_select()
	await _real_wait(0.6)
	_maybe_shot("mode_select")
	start_match(Game.Mode.SOLO)
	Events.rig_warn.connect(func(rig: String, slot: int) -> void: print("[match] t=%.1f rig %s -> slot %d" % [Game.match_time, rig, slot]))
	Events.tape_picked.connect(func(c, _t) -> void: print("[match] t=%.1f %s tape %d" % [Game.match_time, c.def.id, c.tapes]))
	Events.caught.connect(func(c, _r, _s) -> void: print("[match] t=%.1f %s caught" % [Game.match_time, c.def.id]))
	Events.fell.connect(func(c) -> void: print("[match] t=%.1f %s fell" % [Game.match_time, c.def.id]))
	Events.door_hit.connect(func(c, s: float, o: bool) -> void: print("[match] t=%.1f %s door %.1f m/s open=%s" % [Game.match_time, c.def.id, s, str(o)]))
	await _real_wait(Tuning.HARD_CAP + 30.0)
	print("[autotest] TIMEOUT")
	get_tree().quit(1)


## Two copies on one machine: `-- --autotest --autohost --shots` and `-- --autotest --autojoin --shots`.
## Bots drive both cats; the client's bot goes through the network like a player would.
func _run_net_test(hosting: bool) -> void:
	_shot_prefix = "host_" if hosting else "client_"
	print("[net] test start, hosting=%s" % str(hosting))
	go_title()
	await _real_wait(1.0)
	Net.peer_joined.connect(func() -> void: print("[net] peer joined"))
	Net.connected_to_host.connect(func() -> void: print("[net] connected"))
	Net.match_start_received.connect(func(i) -> void: print("[net] match start seed=%d" % int(i.seed)))
	Events.rig_warn.connect(func(rig: String, slot: int) -> void: print("[match] t=%.1f rig %s -> slot %d" % [Game.match_time, rig, slot]))
	Events.tape_picked.connect(func(c, _t) -> void: print("[match] t=%.1f %s tape %d" % [Game.match_time, c.def.id, c.tapes]))
	if hosting:
		_go_lobby(true)
	else:
		Game.state = "LOBBY"
		Net.join("127.0.0.1")
	await _real_wait(Tuning.HARD_CAP + 40.0)
	print("[net] TIMEOUT")
	get_tree().quit(1)


func _shot_series(f: int) -> void:
	for t in [4.0, 12.0, 21.5, 30.0, 52.0, 75.0, 100.0]:
		while Game.match_time < t:
			await get_tree().process_frame
			if f != _flow or Game.state != "PLAYING":
				return
		_maybe_shot("play_%03d" % int(t))


func _maybe_shot(shot_name: String) -> void:
	if not _shots:
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://screenshots/godot")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(_shot_prefix + shot_name + ".png"))
	print("[autotest] shot ", shot_name)
