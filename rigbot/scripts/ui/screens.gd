class_name Screens
extends CanvasLayer
# Title, mode select, results, pause, the fake ad break, the scare layer and a fade.

const ADS := [
	["WALL™", "Always there for you.\nUnfortunately.", Color("#2E5E4E"), Color("#F3EBC8")],
	["ALMOND WATER", "It's just water.\nWe think.", Color("#E9D9B0"), Color("#3A2A18")],
	["GRAVITY", "It's the law.\nNo refunds.", Color("#1F2A44"), Color("#FFD23F")],
	["CARPET+", "Now 40% damper.\nAsk your landlord.", Color("#7A6A3A"), Color("#FFF4DA")],
]

var title: Control
var mode: Control
var results: Control
var pause: Control
var lobby: Control
var _lobby_title: Label
var _lobby_sub: Label
var ad: ColorRect
var scare: TextureRect
var fade: ColorRect
var _press: Label
var _scares_label: Label
var _res_title: Label
var _res_sub: Label
var _res_lines: Label
var _ad_title: Label
var _ad_body: Label
var _t := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	title = _build_title()
	mode = _build_mode()
	results = _build_results()
	pause = _build_pause()
	lobby = _build_lobby()
	ad = _build_ad()
	scare = TextureRect.new()
	scare.texture = load("res://assets/textures/scares/uncanny_cat_scare.png")
	scare.set_anchors_preset(Control.PRESET_FULL_RECT)
	scare.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scare.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scare.visible = false
	add_child(scare)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	Events.scare.connect(_on_scare)
	Events.rig_started.connect(func(rig: String, _s: int) -> void:
		if rig == "COMMERCIAL":
			show_ad())
	show_only("")


func _full() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _build_title() -> Control:
	var c := _full()
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.7))
	g.set_color(1, Color(0, 0, 0, 0.0))
	gt.gradient = g
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	c.add_child(shade)
	var logo := UIKit.label("RIGBOT", 132, Color("#F3EBC8"), "display", 0)
	logo.position = Vector2(84, 150)
	c.add_child(logo)
	var sub := UIKit.label("NOCLIP", 76, Color("#E23A3A"), "vhs", 0)
	sub.position = Vector2(92, 300)
	c.add_child(sub)
	var tag := UIKit.label("The game show fell out of reality.\nRigbot is still live. He's still moving the walls.", 24, Color(1, 1, 1, 0.85), "body", 0)
	tag.position = Vector2(92, 390)
	c.add_child(tag)
	_press = UIKit.label("press any key", 28, Color("#FFD23F"), "display", 6)
	_press.position = Vector2(92, 500)
	c.add_child(_press)
	var foot := UIKit.label("Hack Club Haven · Srinagar 2026 · theme: Bounce Back · contains mild jump scares", 16, Color(1, 1, 1, 0.5), "body", 0)
	foot.position = Vector2(92, 670)
	c.add_child(foot)
	return c


func _keycap(key: String, text: String, sub: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", UIKit.panel(Color("#F3EBC8"), 10, Color("#14121F"), 4))
	cap.custom_minimum_size = Vector2(150, 74)
	var k := UIKit.label(key, 34, Color("#14121F"), "display", 0)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_child(k)
	row.add_child(cap)
	var col := VBoxContainer.new()
	col.add_child(UIKit.label(text, 34, Color.WHITE, "display", 8))
	col.add_child(UIKit.label(sub, 20, Color(1, 1, 1, 0.75), "body", 0))
	row.add_child(col)
	return row


func _build_mode() -> Control:
	var c := _full()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var col := VBoxContainer.new()
	col.position = Vector2(150, 120)
	col.add_theme_constant_override("separation", 26)
	c.add_child(col)
	col.add_child(UIKit.label("Pick a show", 44, Color("#F3EBC8"), "display", 0))
	col.add_child(_keycap("ENTER", "SOLO vs THE INTERN", "You against Rigbot's unpaid intern. First out the ON AIR door wins."))
	if Net.available():
		col.add_child(_keycap("H / J", "HEAD-TO-HEAD", "Two laptops, same hotspot. H on one to host, J on the other to join."))
	var scares := _keycap("S", "SCARES", "")
	col.add_child(scares)
	_scares_label = (scares.get_child(1) as VBoxContainer).get_child(1) as Label
	var keys := UIKit.label("W/S drive · A/D steer · SPACE slam · SHIFT use item · TAB map", 22, Color(1, 1, 1, 0.8), "body", 0)
	col.add_child(keys)
	var esc := UIKit.label("ESC back", 18, Color(1, 1, 1, 0.5), "body", 0)
	col.add_child(esc)
	return c


func _build_results() -> Control:
	var c := _full()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	_res_title = UIKit.label("", 96, Color("#F3EBC8"), "display", 0)
	_res_title.position = Vector2(110, 130)
	c.add_child(_res_title)
	_res_sub = UIKit.label("", 30, Color.WHITE, "body", 0)
	_res_sub.position = Vector2(116, 250)
	c.add_child(_res_sub)
	_res_lines = UIKit.label("", 24, Color(1, 1, 1, 0.85), "body", 0)
	_res_lines.position = Vector2(116, 320)
	c.add_child(_res_lines)
	var keys := UIKit.label("SPACE / ENTER rematch    ·    ESC menu", 24, Color("#FFD23F"), "display", 6)
	keys.position = Vector2(116, 600)
	c.add_child(keys)
	return c


func _build_pause() -> Control:
	var c := _full()
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var l := UIKit.label("PAUSED", 80, Color("#F3EBC8"), "display", 0)
	l.position = Vector2(110, 230)
	c.add_child(l)
	var k := UIKit.label("ESC keep going    ·    Q back to the title", 26, Color.WHITE, "body", 0)
	k.position = Vector2(116, 340)
	c.add_child(k)
	return c


func _build_ad() -> ColorRect:
	var c := ColorRect.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	_ad_title = UIKit.label("", 150, Color.WHITE, "display", 0)
	_ad_title.position = Vector2(110, 170)
	_ad_title.rotation = deg_to_rad(-4)
	c.add_child(_ad_title)
	_ad_body = UIKit.label("", 40, Color.WHITE, "body", 0)
	_ad_body.position = Vector2(126, 380)
	c.add_child(_ad_body)
	var back := UIKit.label("WE'LL BE RIGHT BACK", 22, Color(1, 1, 1, 0.7), "vhs", 0)
	back.position = Vector2(126, 640)
	back.name = "Back"
	c.add_child(back)
	c.visible = false
	return c


func _build_lobby() -> Control:
	var c := _full()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02, 0.8)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	_lobby_title = UIKit.label("", 72, Color("#F3EBC8"), "display", 0)
	_lobby_title.position = Vector2(110, 220)
	c.add_child(_lobby_title)
	_lobby_sub = UIKit.label("", 28, Color.WHITE, "body", 0)
	_lobby_sub.position = Vector2(116, 320)
	c.add_child(_lobby_sub)
	var esc := UIKit.label("ESC cancel", 20, Color(1, 1, 1, 0.55), "body", 0)
	esc.position = Vector2(116, 600)
	c.add_child(esc)
	return c


func show_lobby(head: String, sub: String) -> void:
	show_only("lobby")
	_lobby_title.text = head
	_lobby_sub.text = sub


func show_only(which: String) -> void:
	title.visible = which == "title"
	mode.visible = which == "mode"
	results.visible = which == "results"
	pause.visible = which == "pause"
	lobby.visible = which == "lobby"
	_scares_label.text = "Jump scares are ON" if Game.scares_on else "Jump scares are OFF"


func refresh_mode() -> void:
	show_only("mode")


func show_results(winner: int, lines: Array) -> void:
	if winner < 0:
		_res_title.text = "CANCELLED"
		_res_title.label_settings.font_color = Color("#E23A3A")
		_res_sub.text = "Nobody got out. Rigbot keeps you both."
	else:
		var won := winner == Game.local_slot or Game.mode == Game.Mode.ATTRACT
		_res_title.text = ("%s ESCAPED" % Game.cat_name(winner)) if won else "LEFT BEHIND"
		_res_title.label_settings.font_color = Tuning.TEAM_COLORS[winner].lightened(0.2) if won else Color("#E23A3A")
		var t := int(Game.match_time)
		_res_sub.text = "Out the ON AIR door in %d:%02d" % [t / 60, t % 60] if won else "%s got out in %d:%02d. You're still on set." % [Game.cat_name(winner), t / 60, t % 60]
	_res_lines.text = "\n".join(lines)


func show_ad() -> void:
	var a: Array = ADS[randi() % ADS.size()]
	ad.color = a[2]
	_ad_title.text = a[0]
	_ad_title.label_settings.font_color = a[3]
	_ad_body.text = a[1]
	_ad_body.label_settings.font_color = a[3]
	ad.visible = true
	await get_tree().create_timer(2.7, true, false, true).timeout
	ad.visible = false


func fade_to(alpha: float, seconds: float) -> void:
	var t := create_tween()
	t.tween_property(fade, "color:a", alpha, seconds)
	await t.finished


func _on_scare(slot: int, kind: String) -> void:
	if slot != Game.local_slot or not Game.scares_on or Game.autotest:
		return
	scare.modulate = Color(1, 1, 1) if kind == "fan" else Color(0.85, 0.85, 0.8)
	scare.visible = true
	scare.scale = Vector2.ONE * 1.25
	scare.pivot_offset = get_viewport().get_visible_rect().size * 0.5
	AudioDirector.sfx("static", 0.7, 4.0)
	AudioDirector.sfx("wall_slam", 0.5, 2.0)
	Juice.shake(0.9)
	var t := scare.create_tween()
	t.tween_property(scare, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.55)
	t.tween_property(scare, "modulate:a", 0.0, 0.15)
	t.tween_callback(func() -> void: scare.visible = false)
	await get_tree().create_timer(0.9, false).timeout
	AudioDirector.sfx("crowd_ooh", 1.2, -2.0)


func _process(delta: float) -> void:
	_t += delta
	if title.visible:
		_press.modulate.a = 0.55 + 0.45 * sin(_t * 3.0)
