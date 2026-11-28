class_name Minimap
extends Control
# Floor plan of the set. Fills in as you explore. Walls Rigbot just moved flash red.
# Hold Tab for the big version.

var cat: Cat
var seen: Dictionary = {}
var _changed: Dictionary = {}      # slot key -> time it changed
var _big := false
var _cell_px := 17.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.walls_changed.connect(func(slots: Array) -> void:
		for s in slots:
			_changed["%s%d_%d" % [s[0], s[1], s[2]]] = Time.get_ticks_msec() / 1000.0)


func reset() -> void:
	seen.clear()
	_changed.clear()


func _process(_delta: float) -> void:
	var m: Maze = Game.maze
	if m == null or cat == null or not is_instance_valid(cat):
		return
	if not cat.under and not cat.out_of_play:
		var c := cat.cell()
		seen[c] = true
		for nb in m.neighbours(c):
			seen[nb] = true
			# corridors are visible in a straight line
			var d := nb - c
			var k := nb
			for i in 3:
				if not m.is_open(k, k + d):
					break
				k += d
				seen[k] = true
	_big = Input.is_action_pressed("map")
	_cell_px = 40.0 if _big else 17.0
	var side := _cell_px * Tuning.GRID
	size = Vector2(side, side) + Vector2(16, 16)
	var vp := get_viewport_rect().size
	position = (vp - size) * 0.5 if _big else Vector2(vp.x - size.x - 22, vp.y - size.y - 22)
	queue_redraw()


func _to_px(p: Vector3) -> Vector2:
	var half := Tuning.GRID * Tuning.CELL * 0.5
	return Vector2(8, 8) + Vector2(p.x + half, p.z + half) / Tuning.CELL * _cell_px


func _draw() -> void:
	var m: Maze = Game.maze
	if m == null or cat == null or not is_instance_valid(cat):
		return
	var now := Time.get_ticks_msec() / 1000.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.05, 0.04, 0.72))
	var o := Vector2(8, 8)
	var cp := _cell_px
	for c in seen:
		draw_rect(Rect2(o + Vector2(c.x, c.y) * cp, Vector2(cp, cp)), Color(0.85, 0.75, 0.45, 0.13))
	var ink := Color(0.95, 0.88, 0.66, 0.95)
	var lw := 2.0 if _big else 1.5
	for x in Tuning.GRID:
		for z in Tuning.GRID + 1:
			if not m.h[x][z]:
				continue
			if not (seen.has(Vector2i(x, z)) or seen.has(Vector2i(x, z - 1))):
				continue
			var col := ink
			var ch := float(_changed.get("h%d_%d" % [x, z], -10.0))
			if now - ch < 2.5:
				col = Color("#FF4A3A")
			draw_line(o + Vector2(x, z) * cp, o + Vector2(x + 1, z) * cp, col, lw)
	for x in Tuning.GRID + 1:
		for z in Tuning.GRID:
			if not m.v[x][z]:
				continue
			if not (seen.has(Vector2i(x, z)) or seen.has(Vector2i(x - 1, z))):
				continue
			var col2 := ink
			var ch2 := float(_changed.get("v%d_%d" % [x, z], -10.0))
			if now - ch2 < 2.5:
				col2 = Color("#FF4A3A")
			draw_line(o + Vector2(x, z) * cp, o + Vector2(x, z + 1) * cp, col2, lw)
	# the door is always marked, it's on the poster
	var dp := o + Vector2(m.door_col + 0.5, 0) * cp
	var lit := m.door.armed and int(now * 3.0) % 2 == 0
	draw_rect(Rect2(dp - Vector2(cp * 0.4, 3), Vector2(cp * 0.8, 6)), Color("#FF2A2A") if lit else Color("#8A2222"))
	for t in Game.pickups.tapes:
		if is_instance_valid(t) and seen.has(m.cell_of(t.global_position)) and t.global_position.y > -4.0:
			draw_circle(_to_px(t.global_position), 3.5 if not _big else 6.0, Color("#FFD23F"))
	for b in Game.pickups.boxes:
		if b.ready_to_take() and seen.has(m.cell_of(b.global_position)):
			draw_rect(Rect2(_to_px(b.global_position) - Vector2(3, 3), Vector2(6, 6)), Color("#7FD8FF"))
	for c in m.holes:
		if seen.has(c):
			draw_rect(Rect2(o + (Vector2(c.x, c.y) + Vector2(0.3, 0.3)) * cp, Vector2(cp * 0.4, cp * 0.4)), Color(0, 0, 0, 0.9))
	for r in get_tree().get_nodes_in_group("rejects"):
		if r.global_position.distance_to(cat.global_position) < 12.0:
			draw_circle(_to_px(r.global_position), 3.5 if not _big else 6.0, Color("#FF3A2E"))
	for c2 in Game.cats:
		if c2 == cat or not is_instance_valid(c2) or c2.out_of_play or c2.under:
			continue
		if seen.has(c2.cell()):
			draw_circle(_to_px(c2.global_position), 4.0 if not _big else 7.0, c2.team_color)
	if not cat.under:
		var p := _to_px(cat.global_position)
		var f := Vector2(sin(cat.yaw), cos(cat.yaw))
		var s := 6.0 if not _big else 10.0
		var r2 := Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([p + f * s, p - f * s * 0.6 + r2 * s * 0.6, p - f * s * 0.6 - r2 * s * 0.6]), cat.team_color.lightened(0.2))
