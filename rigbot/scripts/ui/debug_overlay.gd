class_name DebugOverlay
extends CanvasLayer
# F3: fps, draw calls, state, cats, rig board.

var label: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	label = UIKit.label("", 18, Color("#7CFF6B"), "vhs", 4)
	label.position = Vector2(20, 120)
	add_child(label)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug"):
		visible = not visible


func _process(_delta: float) -> void:
	if not visible:
		return
	var lines := []
	lines.append("FPS %d   draw calls %d   time_scale %.2f" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Engine.time_scale])
	lines.append("state %s   act %d   t %.1f   seed %d" % [Game.state, Game.act, Game.match_time, Game.maze.seed_used if Game.maze else 0])
	for c in Game.cats:
		if is_instance_valid(c):
			lines.append("%d %-9s cell %s  spd %5.1f  tapes %d  item %s  under %s  r %.2f" % [c.slot, c.def.id, str(c.cell()), c.speed_xz(), c.tapes, c.item, str(c.under), c.radius])
	var board: RigBoard = get_tree().get_first_node_in_group("rig_board")
	if board:
		lines.append("next rig %s in %.1f" % [board.next_rig, board.time_to_next()])
	label.text = "\n".join(lines)
