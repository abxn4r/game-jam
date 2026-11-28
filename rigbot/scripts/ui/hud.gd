class_name HUD
extends CanvasLayer
# In-match overlay for the local player. Kept plain on purpose: a few labels,
# drawn cassette icons, captions, one banner at a time.

var cat: Cat
var root: Control
var tapes_row: TapeRow
var name_label: Label
var item_label: Label
var speed_label: Label
var slam_bar: ColorRect
var slam_back: ColorRect
var rival_label: Label
var rival_row: TapeRow
var clock_label: Label
var rig_label: Label
var banner: Label
var banner_sub: Label
var caption: Label
var feed: VBoxContainer
var danger: TextureRect
var water: ColorRect
var cut_card: Control
var minimap: Minimap
var live_tag: Label
var goal_label: Label
var goal_arrow: GoalArrow
var controls_strip: Label
var hint_label: Label
var _banner_tw: Tween
var _hint_tw: Tween
var _caption_until := 0.0
var _hints_shown: Dictionary = {}


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	water = ColorRect.new()
	water.color = Color(0.2, 0.5, 0.6, 0.0)
	water.set_anchors_preset(Control.PRESET_FULL_RECT)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(water)

	danger = TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(0.7, 0.0, 0.0, 0.0))
	g.add_point(0.72, Color(0.7, 0.0, 0.0, 0.0))
	g.set_color(g.get_point_count() - 1, Color(0.75, 0.02, 0.02, 0.85))
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	danger.texture = gt
	danger.stretch_mode = TextureRect.STRETCH_SCALE
	danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	danger.modulate.a = 0.0
	danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(danger)

	# bottom left: you
	var you := VBoxContainer.new()
	you.position = Vector2(28, 560)
	you.add_theme_constant_override("separation", 2)
	root.add_child(you)
	name_label = UIKit.label("", 26, Color.WHITE, "display", 8)
	you.add_child(name_label)
	tapes_row = TapeRow.new()
	tapes_row.custom_minimum_size = Vector2(190, 46)
	you.add_child(tapes_row)
	var slam_line := HBoxContainer.new()
	slam_line.add_theme_constant_override("separation", 10)
	you.add_child(slam_line)
	slam_back = ColorRect.new()
	slam_back.color = Color(0, 0, 0, 0.45)
	slam_back.custom_minimum_size = Vector2(110, 8)
	slam_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slam_line.add_child(slam_back)
	slam_bar = ColorRect.new()
	slam_bar.color = Color("#FFD23F")
	slam_bar.size = Vector2(110, 8)
	slam_back.add_child(slam_bar)
	speed_label = UIKit.label("0 m/s", 20, Color(1, 1, 1, 0.85), "vhs", 4)
	slam_line.add_child(speed_label)
	item_label = UIKit.label("", 22, Color("#9EE6FF"), "display", 7)
	you.add_child(item_label)

	# top right: them
	var them := VBoxContainer.new()
	them.position = Vector2(1280 - 230, 22)
	them.add_theme_constant_override("separation", 0)
	root.add_child(them)
	rival_label = UIKit.label("", 20, Color.WHITE, "display", 6)
	them.add_child(rival_label)
	rival_row = TapeRow.new()
	rival_row.small = true
	rival_row.custom_minimum_size = Vector2(130, 30)
	them.add_child(rival_row)

	# top centre: clock and the rig board
	clock_label = UIKit.label("0:00", 34, Color.WHITE, "vhs", 6)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.position = Vector2(540, 14)
	clock_label.size = Vector2(200, 36)
	root.add_child(clock_label)
	rig_label = UIKit.label("", 20, Color("#FF9A4A"), "vhs", 5)
	rig_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rig_label.position = Vector2(440, 50)
	rig_label.size = Vector2(400, 26)
	root.add_child(rig_label)

	banner = UIKit.label("", 64, Color.WHITE, "display", 14)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.position = Vector2(0, 150)
	banner.size = Vector2(1280, 80)
	banner.modulate.a = 0.0
	root.add_child(banner)
	banner_sub = UIKit.label("", 26, Color(1, 1, 1, 0.92), "body", 8)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.position = Vector2(0, 226)
	banner_sub.size = Vector2(1280, 36)
	banner_sub.modulate.a = 0.0
	root.add_child(banner_sub)

	caption = UIKit.label("", 28, Color.WHITE, "body", 9)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.position = Vector2(240, 630)
	caption.size = Vector2(800, 70)
	root.add_child(caption)

	feed = VBoxContainer.new()
	feed.position = Vector2(1280 - 470, 96)
	feed.size = Vector2(440, 120)
	feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(feed)

	minimap = Minimap.new()
	root.add_child(minimap)

	cut_card = _make_cut_card()
	root.add_child(cut_card)

	live_tag = UIKit.label("", 30, Color.WHITE, "vhs", 6)
	live_tag.position = Vector2(28, 22)
	root.add_child(live_tag)

	# always-on objective: what to do right now, and which way
	goal_arrow = GoalArrow.new()
	goal_arrow.position = Vector2(640 - 22, 82)
	goal_arrow.size = Vector2(44, 44)
	root.add_child(goal_arrow)
	goal_label = UIKit.label("", 24, Color("#F3EBC8"), "display", 7)
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_label.position = Vector2(290, 128)
	goal_label.size = Vector2(700, 30)
	root.add_child(goal_label)

	controls_strip = UIKit.label("W/S drive   ·   A/D steer   ·   SPACE slam   ·   SHIFT item   ·   TAB map", 22, Color(1, 1, 1, 0.9), "body", 7)
	controls_strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_strip.position = Vector2(140, 588)
	controls_strip.size = Vector2(1000, 30)
	root.add_child(controls_strip)

	# one-time explanations, the first time each thing happens in a match
	hint_label = UIKit.label("", 24, Color.WHITE, "body", 8)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.position = Vector2(240, 272)
	hint_label.size = Vector2(800, 70)
	hint_label.modulate.a = 0.0
	root.add_child(hint_label)

	Events.caption.connect(_on_caption)
	Events.banner.connect(show_banner)
	Events.feed.connect(_on_feed)
	Events.act_changed.connect(_on_act_hint)
	Events.rig_warn.connect(func(_rig: String, _slot: int) -> void:
		hint_once("rig", "Rigbot is changing the maze. Orange walls are about to move."))
	Events.fell.connect(func(c: Node) -> void:
		if c == cat:
			hint_once("fell", "You fell through a trapdoor. Drive onto a trampoline to bounce back up."))
	Events.item_got.connect(func(c: Node, _it: String) -> void:
		if c == cat:
			hint_once("item", "You got an item. Press SHIFT to use it."))
	Events.caught.connect(func(c: Node, _by: Node, _served: Node) -> void:
		if c == cat:
			hint_once("caught", "A Reject got you: back to the start, minus a tape. Ram them at full speed to flatten them."))
	Events.fan_touched.connect(func(c: Node) -> void:
		if c == cat:
			hint_once("fan", "The Fan only moves when you're not looking at it. Keep it on screen."))
	Events.overtime.connect(func() -> void:
		hint_once("overtime", "Overtime: lights out for good. Most tapes at 3:00 wins."))
	visible = false


## Explain something the first time it happens in this match.
func hint_once(key: String, text: String) -> void:
	if _hints_shown.has(key) or Game.mode == Game.Mode.ATTRACT:
		return
	_hints_shown[key] = true
	hint_label.text = text
	if _hint_tw:
		_hint_tw.kill()
	_hint_tw = create_tween()
	_hint_tw.tween_property(hint_label, "modulate:a", 1.0, 0.25)
	_hint_tw.tween_interval(4.5)
	_hint_tw.tween_property(hint_label, "modulate:a", 0.0, 0.5)


func _on_act_hint(a: int) -> void:
	if a == 2:
		hint_once("act2", "A Reject is loose. Don't touch it. The red screen edge means one is close.")
	elif a == 3:
		hint_once("act3", "Someone has 3 tapes! The ON AIR door is open. Hit it at full speed (14 m/s).")


func _make_cut_card() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.04, 0.035, 0.03, 0.9)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel(Color("#F3EBC8"), 6, Color("#14121F"), 4))
	card.position = Vector2(440, 250)
	card.size = Vector2(400, 200)
	card.rotation = deg_to_rad(-3)
	c.add_child(card)
	var l := UIKit.label("CUT!", 110, Color("#C21F2B"), "display", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(l)
	c.visible = false
	return c


func bind(c: Cat) -> void:
	cat = c
	_hints_shown.clear()
	hint_label.modulate.a = 0.0
	minimap.cat = c
	minimap.reset()
	name_label.text = "%s  ·  %s" % ["YOU" if Game.is_human(c.slot) else "BOT", c.def.name]
	name_label.label_settings.font_color = c.team_color.lightened(0.15)
	tapes_row.tint = c.team_color
	var other: Cat = Game.cats[1 - c.slot]
	rival_label.text = other.def.name
	rival_label.label_settings.font_color = other.team_color.lightened(0.15)
	rival_row.tint = other.team_color


## The live cut-in: "● LIVE  MOG" in the corner while the camera is on the other cat.
func show_live(who: String, color: Color) -> void:
	live_tag.text = "● LIVE  %s" % who if who != "" else ""
	live_tag.label_settings.font_color = color.lightened(0.2)


func show_banner(text: String, sub: String, color: Color, duration: float) -> void:
	banner.text = text
	banner.label_settings.font_color = color
	banner_sub.text = sub
	if _banner_tw:
		_banner_tw.kill()
	banner.position.y = 130
	_banner_tw = create_tween().set_parallel(true)
	_banner_tw.tween_property(banner, "modulate:a", 1.0, 0.12)
	_banner_tw.tween_property(banner_sub, "modulate:a", 1.0, 0.2)
	_banner_tw.tween_property(banner, "position:y", 150.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.chain().tween_interval(duration)
	_banner_tw.chain().tween_property(banner, "modulate:a", 0.0, 0.3)
	_banner_tw.parallel().tween_property(banner_sub, "modulate:a", 0.0, 0.3)


func _on_caption(text: String, duration: float) -> void:
	caption.text = text
	_caption_until = Time.get_ticks_msec() / 1000.0 + duration


func _on_feed(text: String, color: Color) -> void:
	if text == "":
		return
	var l := UIKit.label(text, 19, color, "body", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	feed.add_child(l)
	while feed.get_child_count() > 3:
		feed.get_child(0).free()
	var t := l.create_tween()
	t.tween_interval(3.5)
	t.tween_property(l, "modulate:a", 0.0, 0.5)
	t.tween_callback(l.queue_free)


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	caption.visible = now < _caption_until
	if cat == null or not is_instance_valid(cat):
		return
	tapes_row.count = cat.tapes
	tapes_row.queue_redraw()
	var other: Cat = Game.cats[1 - cat.slot]
	rival_row.count = other.tapes
	rival_row.queue_redraw()
	slam_bar.size.x = 110.0 * cat.slam_ready_frac()
	slam_bar.color = Color("#FFD23F") if cat.slam_ready_frac() >= 1.0 else Color(1, 1, 1, 0.5)
	if cat.spring_ready:
		slam_bar.color = Color("#7CFF6B")
	var spd := cat.speed_xz()
	speed_label.text = "%d m/s" % int(spd)
	speed_label.label_settings.font_color = Color("#FFD23F") if spd >= Tuning.DOOR_BREAK_SPEED else Color(1, 1, 1, 0.8)
	item_label.text = ("%s  [SHIFT]" % cat.item) if cat.item != "" else ""
	var t := int(Game.match_time)
	clock_label.text = "%d:%02d" % [t / 60, t % 60]
	var board: RigBoard = get_tree().get_first_node_in_group("rig_board")
	if board and board.running:
		var left := board.time_to_next()
		rig_label.text = "RIG BOARD  ·  %s in %d" % [board.next_rig if left < 6.0 else "next rig", ceili(left)]
		rig_label.modulate.a = 1.0 if left > 3.0 or int(now * 4.0) % 2 == 0 else 0.4
	else:
		rig_label.text = ""
	# red edge when a Reject is close
	var near := 99.0
	for r in get_tree().get_nodes_in_group("rejects"):
		if not r.is_flat():
			near = minf(near, r.global_position.distance_to(cat.global_position))
	var want := clampf((9.0 - near) / 7.0, 0.0, 1.0) * 0.55
	if want > 0.0:
		want *= 0.7 + 0.3 * sin(now * (6.0 + want * 10.0))
	danger.modulate.a = lerpf(danger.modulate.a, want, 1.0 - exp(-8.0 * delta))
	water.color.a = lerpf(water.color.a, 0.18 if cat.under else 0.0, 1.0 - exp(-5.0 * delta))
	cut_card.visible = Game.now() < cat.locked_until and Game.state != "RESULTS"
	controls_strip.visible = Game.match_time < Tuning.HINT_CONTROLS_FOR and Game.mode != Game.Mode.ATTRACT
	_update_goal()


## "FIND TAPES 1/3" or "BREAK THE ON AIR DOOR", plus an arrow toward the nearest target.
func _update_goal() -> void:
	var target := Vector3.INF
	var text := ""
	if cat.under:
		text = "FIND A TRAMPOLINE TO BOUNCE BACK UP"
		var ff := get_tree().get_first_node_in_group("flooded_floor")
		if ff and ff.has_method("nearest_trampoline"):
			target = ff.nearest_trampoline(cat.global_position)
	elif cat.tapes < Tuning.TAPES_NEEDED:
		text = "FIND TAPES  %d / %d" % [cat.tapes, Tuning.TAPES_NEEDED]
		var best := INF
		if Game.pickups:
			for t in Game.pickups.tapes:
				if is_instance_valid(t) and t.available_for(cat):
					var d: float = t.global_position.distance_to(cat.global_position)
					if d < best:
						best = d
						target = t.global_position
	elif Game.maze and Game.maze.door:
		var door := Game.maze.door
		text = "GO! SMASH THE ON AIR DOOR AT 14 m/s" if not door.broken else "THROUGH THE DOOR!"
		target = door.world_point()
	var cam := get_viewport().get_camera_3d()
	if target == Vector3.INF or cam == null:
		goal_arrow.visible = false
		goal_label.text = text
		return
	var to := target - cat.global_position
	to.y = 0.0
	var dist := to.length()
	goal_label.text = "%s   ·   %d m" % [text, int(dist)]
	var local := cam.global_transform.basis.inverse() * to
	goal_arrow.angle = atan2(local.x, -local.z)
	goal_arrow.color = Color("#FFD23F") if cat.tapes >= Tuning.TAPES_NEEDED else Color("#F3EBC8")
	goal_arrow.visible = dist > 1.5
	goal_arrow.queue_redraw()


class GoalArrow:
	extends Control
	var angle := 0.0
	var color := Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		var pts := PackedVector2Array([Vector2(0, -20), Vector2(15, 14), Vector2(0, 6), Vector2(-15, 14)])
		var rot := PackedVector2Array()
		for p in pts:
			rot.append(c + p.rotated(angle))
		var shadow := PackedVector2Array()
		for p in rot:
			shadow.append(p + Vector2(2, 3))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.55))
		draw_colored_polygon(rot, color)


class TapeRow:
	extends Control
	var count := 0
	var tint := Color.WHITE
	var small := false

	func _draw() -> void:
		var w := 38.0 if small else 56.0
		var hgt := 22.0 if small else 32.0
		var gap := 8.0 if small else 10.0
		for i in Tuning.TAPES_NEEDED:
			var r := Rect2(Vector2(i * (w + gap), 4), Vector2(w, hgt))
			if i < count:
				draw_rect(r, Color("#1B1A1D"))
				draw_rect(Rect2(r.position + Vector2(w * 0.1, hgt * 0.12), Vector2(w * 0.8, hgt * 0.36)), Color("#EFE6CC"))
				draw_rect(Rect2(r.position + Vector2(w * 0.1, hgt * 0.12), Vector2(w * 0.8, 3)), tint)
				for k in [0.34, 0.66]:
					draw_circle(r.position + Vector2(w * k, hgt * 0.72), hgt * 0.13, Color("#E8E4DA"))
			else:
				draw_rect(r, Color(0, 0, 0, 0.35))
				draw_rect(r, Color(1, 1, 1, 0.35), false, 2.0)
