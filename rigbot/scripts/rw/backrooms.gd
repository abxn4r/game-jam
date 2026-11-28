class_name Backrooms
extends Node3D
# Where you go when you lose in the real world. The existing maze, darker and emptier,
# with grey cats hunting you and one way out: the EXIT trampoline. Bounce on it and you
# fly back up to reality.

signal escaped
signal hero_caught

var maze: Maze
var exit_cell := Vector2i.ZERO
var mobs: Array[CatMob] = []
var _hero: Hero
var _exit_node: Node3D
var _active := false


func build(hero: Hero, seed_value: int) -> void:
	_hero = hero
	name = "Backrooms"
	maze = Maze.new()
	maze.name = "Maze"
	add_child(maze)
	maze.build(seed_value)
	Game.maze = maze
	maze.set_flicker(0.7)


## A fresh visit: new spawn spot, new exit, new cats.
func enter() -> Vector3:
	_active = true
	for m in mobs:
		if is_instance_valid(m):
			m.queue_free()
	mobs.clear()
	var spawn := Vector2i(randi() % Tuning.GRID, Tuning.GRID - 1 - randi() % 2)
	var dist := maze.distances(spawn)
	# the exit: one of the furthest cells, so you have to cross the maze
	var best := spawn
	var bd := -1
	for c in dist:
		var d := int(dist[c])
		if d > bd or (d == bd and randf() < 0.3):
			bd = d
			best = c
	exit_cell = best
	_place_exit()
	# cats: spread out along the route, never right next to the spawn
	var cells: Array = dist.keys()
	cells.shuffle()
	var pool: Array = Tuning.CATS.duplicate()
	pool.shuffle()
	for c in cells:
		if mobs.size() >= RW.MOB_BACKROOMS_COUNT:
			break
		var d := int(dist[c])
		if d < 4 or c == exit_cell:
			continue
		var m := CatMob.new()
		add_child(m)
		m.setup(pool[mobs.size() % pool.size()], maze.cell_center(c), _hero, true, maze)
		m.caught.connect(func(_m: CatMob) -> void: hero_caught.emit())
		mobs.append(m)
	return maze.cell_center(spawn) + Vector3(0, 0.2, 0)


func leave() -> void:
	_active = false
	for m in mobs:
		if is_instance_valid(m):
			m.queue_free()
	mobs.clear()


func exit_point() -> Vector3:
	return maze.cell_center(exit_cell)


func _place_exit() -> void:
	if _exit_node:
		_exit_node.queue_free()
	_exit_node = Node3D.new()
	add_child(_exit_node)
	_exit_node.position = maze.cell_center(exit_cell)
	var tramp: Node3D = (load("res://assets/models/noclip/trampoline.glb") as PackedScene).instantiate()
	_exit_node.add_child(tramp)
	var sign := Label3D.new()
	sign.text = "EXIT"
	sign.font = UIKit.font("display")
	sign.font_size = 120
	sign.modulate = Color("#3BFF6A")
	sign.outline_size = 18
	sign.outline_modulate = Color(0, 0.1, 0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0, 2.4, 0)
	sign.pixel_size = 0.008
	_exit_node.add_child(sign)
	var l := OmniLight3D.new()
	l.light_color = Color("#3BFF6A")
	l.light_energy = 2.2
	l.omni_range = 9.0
	l.position = Vector3(0, 1.8, 0)
	_exit_node.add_child(l)


func _physics_process(_delta: float) -> void:
	if not _active or _hero == null or not _hero.in_backrooms:
		return
	var d := _hero.global_position - exit_point()
	if Vector2(d.x, d.z).length() < 1.3:
		_active = false
		escaped.emit()


## Distance to the nearest hunting cat (for the red screen edge).
func nearest_mob() -> float:
	var best := 99.0
	for m in mobs:
		if is_instance_valid(m):
			best = minf(best, m.danger_to(_hero))
	return best
