extends Node3D
# RIGBOT: NOCLIP, Real World mode (branch `realworld`).
#
# You're a person in the real world, racing over a meadow, across a river on stepping tiles,
# up a chasm of rock pillars to the ON AIR studio on the summit. Fall, touch the water or let
# a cat catch you and you noclip into the Backrooms. Find the green EXIT trampoline down there
# and you bounce back up to your last checkpoint.
#
# Run options: `-- --rwshots` takes screenshots of every section and the Backrooms, then quits.

enum S { INTRO, PLAY, MOVING, FINISHED }

var state := S.INTRO
var hero: Hero
var cam: HeroCamera
var real: RealWorld
var back: Backrooms
var outdoor_mobs: Array[CatMob] = []
var env_real: Environment
var env_back: Environment
var we: WorldEnvironment
var sun: DirectionalLight3D
var run_time := 0.0
var falls := 0
var _shots := false

# HUD
var hud: CanvasLayer
var clock: Label
var goal_label: Label
var arrow: HUD.GoalArrow
var banner: Label
var banner_sub: Label
var hint: Label
var fade: ColorRect
var danger: TextureRect
var scare: TextureRect
var intro: Control
var stats_label: Label
var _banner_tw: Tween
var _hint_tw: Tween


func _ready() -> void:
	_shots = OS.get_cmdline_user_args().has("--rwshots")
	Juice.world = self
	_build_env()
	hero = Hero.new()
	hero.name = "Hero"
	add_child(hero)
	cam = HeroCamera.new()
	cam.hero = hero
	add_child(cam)
	cam.current = true
	Game.viewers = [cam]
	real = RealWorld.new()
	add_child(real)
	real.build(hero)
	back = Backrooms.new()
	add_child(back)
	back.build(hero, randi())
	_spawn_outdoor_mobs()
	_build_hud()
	hero.fell_out.connect(func() -> void: _drop("YOU FELL OUT OF REALITY"))
	back.escaped.connect(_rise)
	back.hero_caught.connect(_caught_below)
	real.checkpoint_reached.connect(_on_checkpoint)
	real.finished.connect(_on_finish)
	_reset_run()
	if _shots:
		_run_shots()
	else:
		_show_intro()


# ------------------------------------------------------------------ look
func _build_env() -> void:
	var hq := RW.HIGH_QUALITY and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	we = WorldEnvironment.new()
	add_child(we)
	# the real world: golden hour, long shadows, a little haze
	env_real = Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color("#3A5E95")
	psm.sky_horizon_color = Color("#F2B58A")
	psm.ground_horizon_color = Color("#B88E6A")
	psm.ground_bottom_color = Color("#2E2A26")
	psm.sun_angle_max = 18.0
	psm.sun_curve = 0.08
	sky.sky_material = psm
	env_real.background_mode = Environment.BG_SKY
	env_real.sky = sky
	env_real.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_real.ambient_light_energy = 0.85
	env_real.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_real.tonemap_exposure = 0.95
	env_real.tonemap_white = 6.0
	env_real.glow_enabled = true
	env_real.glow_intensity = 0.35
	env_real.glow_bloom = 0.02
	env_real.glow_hdr_threshold = 1.4
	env_real.fog_enabled = true
	env_real.fog_light_color = Color("#E9B892")
	env_real.fog_density = 0.006
	env_real.fog_sun_scatter = 0.35
	env_real.adjustment_enabled = true
	env_real.adjustment_saturation = 1.1
	env_real.adjustment_contrast = 1.06
	if hq:
		env_real.ssao_enabled = true
		env_real.ssao_radius = 1.4
		env_real.ssao_intensity = 1.6
		env_real.volumetric_fog_enabled = true
		env_real.volumetric_fog_density = 0.006
		env_real.volumetric_fog_albedo = Color("#F3D2B8")
		env_real.volumetric_fog_anisotropy = 0.35
		env_real.volumetric_fog_length = 90.0
	# the Backrooms: yellow, airless, close fog, no sky
	env_back = Environment.new()
	env_back.background_mode = Environment.BG_COLOR
	env_back.background_color = Color("#120F08")
	env_back.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_back.ambient_light_color = Color("#E3CF96")
	env_back.ambient_light_energy = 0.8
	env_back.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_back.glow_enabled = true
	env_back.glow_intensity = 0.55
	env_back.glow_bloom = 0.06
	env_back.fog_enabled = true
	env_back.fog_light_color = Color("#6E5E34")
	env_back.fog_density = 0.035
	env_back.adjustment_enabled = true
	env_back.adjustment_saturation = 0.85
	env_back.adjustment_contrast = 1.12
	if hq:
		env_back.ssao_enabled = true
		env_back.ssao_intensity = 2.2
		env_back.volumetric_fog_enabled = true
		env_back.volumetric_fog_density = 0.01
		env_back.volumetric_fog_albedo = Color("#D8C48A")
		env_back.volumetric_fog_emission = Color("#3A321C")
		env_back.volumetric_fog_emission_energy = 0.4
	we.environment = env_real
	sun = DirectionalLight3D.new()
	# low sun behind and to the right of the runner (the course heads -Z), so it lights what
	# you're looking at instead of blinding you
	sun.rotation_degrees = Vector3(-24, 28, 0)
	sun.light_color = Color("#FFD2A0")
	sun.light_energy = 1.2
	sun.shadow_enabled = hq
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _set_world(below: bool) -> void:
	we.environment = env_back if below else env_real
	sun.visible = not below
	hero.set_lamp(below)
	hero.in_backrooms = below
	hero.speed_mult = RW.BACKROOMS_SPEED_MULT if below else 1.0
	AudioDirector.hum(below, -14.0)
	if below:
		AudioDirector.music_stop()
	else:
		AudioDirector.music("elevator_loop", -26.0)
		AudioDirector.music_pitch(0.92)


func _spawn_outdoor_mobs() -> void:
	var pool: Array = Tuning.CATS.duplicate()
	pool.shuffle()
	for i in real.mob_homes.size():
		var m := CatMob.new()
		add_child(m)
		m.setup(pool[i % pool.size()], real.mob_homes[i] + Vector3(0, 0.5, 0), hero, false)
		m.caught.connect(func(_m: CatMob) -> void:
			if state == S.PLAY and not hero.in_backrooms:
				_drop("A CAT DRAGGED YOU UNDER"))
		outdoor_mobs.append(m)


# ------------------------------------------------------------------ flow
func _reset_run() -> void:
	real.reset_progress()
	run_time = 0.0
	falls = 0
	back.leave()
	_set_world(false)
	var cp := real.last_checkpoint()
	hero.place(cp.pos, cp.yaw)
	cam.snap()


func _show_intro() -> void:
	state = S.INTRO
	hero.input_enabled = false
	intro.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _start() -> void:
	intro.visible = false
	_reset_run()
	state = S.PLAY
	hero.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	AudioDirector.sfx("beep_go", 1.0, -4.0)
	show_banner("THE MEADOW", "Reach the ON AIR studio on the summit. Follow the arrow.", Color("#FFE7B0"), 3.0)
	show_hint("W/S move · A/D or mouse turn · SHIFT run · SPACE jump", 6.0)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).physical_keycode
	match state:
		S.INTRO:
			_start()
		S.FINISHED:
			if k == KEY_R or k == KEY_SPACE or k == KEY_ENTER:
				_start()
		_:
			if k == KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
			elif k == KEY_R:
				_start()


func _physics_process(delta: float) -> void:
	if state == S.PLAY:
		run_time += delta
		if not hero.in_backrooms and real.is_in_water(hero.global_position):
			_drop("THE WATER WAS DEEPER THAN IT LOOKED")


func _process(delta: float) -> void:
	_update_hud(delta)


## Lose in the real world: noclip down into the Backrooms.
func _drop(reason: String) -> void:
	if state != S.PLAY or hero.in_backrooms:
		return
	state = S.MOVING
	falls += 1
	hero.input_enabled = false
	AudioDirector.sfx("noclip", 0.8, 0.0)
	AudioDirector.sfx("static", 0.6, -2.0)
	Juice.shake(0.6)
	await _fade(1.0, 0.35, Color.BLACK)
	var p := back.enter()
	_set_world(true)
	hero.place(p, PI)
	cam.snap()
	await get_tree().create_timer(0.35).timeout
	await _fade(0.0, 0.6, Color.BLACK)
	show_banner("THE BACKROOMS", reason + ". Find the green EXIT.", Color("#E8D27A"), 3.2)
	show_hint("Don't let the cats touch you.", 4.0)
	hero.input_enabled = true
	state = S.PLAY


## Caught down there: a scare, then you're thrown back to where you landed.
func _caught_below() -> void:
	if state != S.PLAY or not hero.in_backrooms:
		return
	state = S.MOVING
	hero.input_enabled = false
	if Game.scares_on and not _shots:
		scare.visible = true
		scare.modulate.a = 1.0
		AudioDirector.sfx("wall_slam", 0.5, 2.0)
		AudioDirector.sfx("static", 0.7, 4.0)
		Juice.shake(0.9)
		await get_tree().create_timer(0.7).timeout
		scare.visible = false
	await _fade(1.0, 0.25, Color.BLACK)
	var p := back.enter()
	hero.place(p, PI)
	cam.snap()
	await _fade(0.0, 0.5, Color.BLACK)
	show_banner("CAUGHT", "Back to the start of the Backrooms. Find the EXIT.", Color("#FF6A5A"), 2.6)
	hero.input_enabled = true
	state = S.PLAY


## Found the exit: bounce back up to the real world, at the last checkpoint.
func _rise() -> void:
	if state != S.PLAY:
		return
	state = S.MOVING
	hero.input_enabled = false
	AudioDirector.sfx("bounce_3", 0.8, 2.0)
	hero.velocity = Vector3(0, 16.0, 0)
	await get_tree().create_timer(0.35).timeout
	await _fade(1.0, 0.3, Color(1, 1, 0.96))
	back.leave()
	_set_world(false)
	var cp := real.last_checkpoint()
	hero.place(cp.pos + Vector3(0, 4.0, 0), cp.yaw)
	cam.snap()
	await _fade(0.0, 0.6, Color(1, 1, 0.96))
	show_banner("BOUNCED BACK", "You're back in " + real.section_name().to_lower() + ".", Color("#9FFFB0"), 2.4)
	hero.input_enabled = true
	state = S.PLAY


func _on_checkpoint(i: int) -> void:
	AudioDirector.sfx("aura_ding", 1.0 + i * 0.1, -4.0)
	var tips := ["", "Step on the tiles. Grey ones sink.", "Jump from pillar to pillar. Wait for the moving one.", "Last stretch. Watch out for the cats."]
	show_banner(real.section_name(), tips[i], Color("#FFE7B0"), 2.6)


func _on_finish() -> void:
	if state != S.PLAY:
		return
	state = S.FINISHED
	hero.input_enabled = false
	AudioDirector.sfx("crowd_ooh", 1.0, 2.0)
	await _fade(1.0, 0.8, Color(1, 1, 0.96))
	var t := int(run_time)
	show_banner("YOU MADE IT BACK TO REALITY", "%d:%02d  ·  fell into the Backrooms %d time%s" % [t / 60, t % 60, falls, "" if falls == 1 else "s"], Color("#3A2A10"), 60.0)
	show_hint("Press R to run it again", 60.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _fade(to: float, seconds: float, color: Color) -> void:
	fade.color = Color(color, fade.color.a)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", to, seconds)
	await tw.finished


# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	danger = TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(0.7, 0, 0, 0))
	g.add_point(0.7, Color(0.7, 0, 0, 0))
	g.set_color(g.get_point_count() - 1, Color(0.75, 0.02, 0.02, 0.85))
	gt.gradient = g
	danger.texture = gt
	danger.stretch_mode = TextureRect.STRETCH_SCALE
	danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	danger.modulate.a = 0.0
	danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(danger)

	clock = UIKit.label("0:00", 34, Color.WHITE, "vhs", 6)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.position = Vector2(540, 14)
	clock.size = Vector2(200, 36)
	root.add_child(clock)
	arrow = HUD.GoalArrow.new()
	arrow.position = Vector2(640 - 22, 56)
	arrow.size = Vector2(44, 44)
	root.add_child(arrow)
	goal_label = UIKit.label("", 22, Color("#F3EBC8"), "display", 7)
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_label.position = Vector2(290, 102)
	goal_label.size = Vector2(700, 30)
	root.add_child(goal_label)
	stats_label = UIKit.label("", 20, Color(1, 1, 1, 0.85), "body", 6)
	stats_label.position = Vector2(28, 660)
	root.add_child(stats_label)

	banner = UIKit.label("", 64, Color.WHITE, "display", 14)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.position = Vector2(0, 190)
	banner.size = Vector2(1280, 80)
	banner.modulate.a = 0.0
	root.add_child(banner)
	banner_sub = UIKit.label("", 26, Color.WHITE, "body", 8)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.position = Vector2(0, 268)
	banner_sub.size = Vector2(1280, 36)
	banner_sub.modulate.a = 0.0
	root.add_child(banner_sub)
	hint = UIKit.label("", 22, Color(1, 1, 1, 0.92), "body", 7)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(140, 610)
	hint.size = Vector2(1000, 30)
	hint.modulate.a = 0.0
	root.add_child(hint)

	scare = TextureRect.new()
	scare.texture = load("res://assets/textures/scares/uncanny_cat_scare.png")
	scare.set_anchors_preset(Control.PRESET_FULL_RECT)
	scare.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scare.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scare.visible = false
	root.add_child(scare)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	intro = ColorRect.new()
	(intro as ColorRect).color = Color(0.03, 0.025, 0.02, 0.62)
	intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(intro)
	var col := VBoxContainer.new()
	col.position = Vector2(120, 150)
	col.add_theme_constant_override("separation", 18)
	intro.add_child(col)
	col.add_child(UIKit.label("RIGBOT: NOCLIP", 96, Color("#F3EBC8"), "display", 0))
	col.add_child(UIKit.label("Get to the ON AIR studio on the summit.", 32, Color.WHITE, "body", 0))
	col.add_child(UIKit.label("Fall, touch the water or let a cat catch you, and you drop into the Backrooms.\nFind the green EXIT down there to bounce back.", 24, Color(1, 1, 1, 0.85), "body", 0))
	col.add_child(UIKit.label("W/S move  ·  A/D or mouse turn  ·  SHIFT run  ·  SPACE jump  ·  R restart", 24, Color("#FFD23F"), "body", 0))
	col.add_child(UIKit.label("PRESS ANY KEY", 40, Color("#FF6A5A"), "display", 0))


func show_banner(text: String, sub: String, color: Color, duration: float) -> void:
	banner.text = text
	banner.label_settings.font_color = color
	banner_sub.text = sub
	if _banner_tw:
		_banner_tw.kill()
	_banner_tw = create_tween().set_parallel(true)
	_banner_tw.tween_property(banner, "modulate:a", 1.0, 0.15)
	_banner_tw.tween_property(banner_sub, "modulate:a", 1.0, 0.25)
	_banner_tw.chain().tween_interval(duration)
	_banner_tw.chain().tween_property(banner, "modulate:a", 0.0, 0.4)
	_banner_tw.parallel().tween_property(banner_sub, "modulate:a", 0.0, 0.4)


func show_hint(text: String, duration: float) -> void:
	hint.text = text
	if _hint_tw:
		_hint_tw.kill()
	_hint_tw = create_tween()
	_hint_tw.tween_property(hint, "modulate:a", 1.0, 0.25)
	_hint_tw.tween_interval(duration)
	_hint_tw.tween_property(hint, "modulate:a", 0.0, 0.5)


func _update_hud(delta: float) -> void:
	var t := int(run_time)
	clock.text = "%d:%02d" % [t / 60, t % 60]
	stats_label.text = "Backrooms visits: %d" % falls
	var goal: Vector3
	var text: String
	if hero.in_backrooms:
		goal = back.exit_point()
		text = "FIND THE GREEN EXIT"
	else:
		goal = real.next_goal()
		text = "TO THE ON AIR STUDIO" if real.next_goal() == real.finish_pos else "NEXT: " + ["THE RIVER", "ACROSS THE RIVER", "THE CHASM", "THE SUMMIT"][mini(real._reached + 1, 3)]
	var to := goal - hero.global_position
	to.y = 0
	goal_label.text = "%s   ·   %d m" % [text, int(to.length())]
	var local := cam.global_transform.basis.inverse() * to
	arrow.angle = atan2(local.x, -local.z)
	arrow.color = Color("#3BFF6A") if hero.in_backrooms else Color("#F3EBC8")
	arrow.queue_redraw()
	arrow.visible = state == S.PLAY
	goal_label.visible = state == S.PLAY
	var near := back.nearest_mob() if hero.in_backrooms else 99.0
	if not hero.in_backrooms:
		for m in outdoor_mobs:
			near = minf(near, m.danger_to(hero))
	var want := clampf((9.0 - near) / 7.0, 0.0, 1.0) * 0.55
	danger.modulate.a = lerpf(danger.modulate.a, want, 1.0 - exp(-8.0 * delta))


# ------------------------------------------------------------------ screenshot test
func _run_shots() -> void:
	intro.visible = false
	state = S.PLAY
	hero.input_enabled = false
	var dir := "res://screenshots/godot/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var spots := [
		["rw_meadow", real.checkpoints[0].pos, 0.0],
		["rw_river", real.checkpoints[1].pos, 0.0],
		["rw_chasm", real.checkpoints[2].pos, 0.0],
		["rw_summit", real.checkpoints[3].pos, 0.0],
	]
	for s in spots:
		hero.place(s[1], s[2])
		cam.snap()
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(dir + s[0] + ".png"))
		print("[rwshots] ", s[0])
	# side view of the hero, so we can see the character
	hero.place(real.checkpoints[0].pos, PI * 0.5)
	cam.snap()
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(dir + "rw_hero.png"))
	print("[rwshots] rw_hero")
	_drop("TEST DROP")
	await get_tree().create_timer(2.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(dir + "rw_backrooms.png"))
	print("[rwshots] rw_backrooms  fps ", Engine.get_frames_per_second(), "  draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  renderer ", RenderingServer.get_current_rendering_method())
	get_tree().quit()
