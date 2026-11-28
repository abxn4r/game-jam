class_name FloodedFloor
extends Node3D
# What's under the trapdoors: one big flooded pool room, ankle-deep, too quiet.
# Three trampolines bounce you back up into the maze through a ceiling hatch.

var maze: Maze
var y0 := Tuning.UNDER_Y
var trampolines: Array[Node3D] = []
var _cooldown: Dictionary = {}
var _water: MeshInstance3D
var _water_mat: StandardMaterial3D
var _t := 0.0


func build(m: Maze) -> void:
	maze = m
	name = "FloodedFloor"
	add_to_group("flooded_floor")
	var size := Tuning.GRID * Tuning.CELL
	var tiles := MatUtil.pbr("tiles_pool", Color(0.85, 0.95, 1.0), 1.6, true)
	var wall_tiles := MatUtil.pbr("tiles_white", Color(0.85, 0.92, 0.95), 1.2, true)
	_plane(Vector2(size, size), Vector3(0, y0, 0), tiles, false)
	_plane(Vector2(size, size), Vector3(0, y0 + 3.6, 0), MatUtil.pbr("concrete", Color(0.25, 0.3, 0.32), 3.0, true), true)
	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_color = Color(0.45, 0.75, 0.85, 0.35)
	_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat.roughness = 0.05
	_water_mat.metallic_specular = 1.0
	_water_mat.normal_enabled = true
	_water_mat.normal_texture = load(MatUtil.MAT_DIR + "plaster/normal.jpg")
	_water_mat.normal_scale = 0.35
	_water_mat.uv1_scale = Vector3(size / 6.0, size / 6.0, 1)
	_water = _plane(Vector2(size, size), Vector3(0, y0 + 0.32, 0), _water_mat, false)

	var body := StaticBody3D.new()
	body.collision_layer = Layers.FLOOR
	add_child(body)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	body.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size, 0.5, size)
	cs.shape = bs
	cs.position = Vector3(0, y0 - 0.25, 0)
	body.add_child(cs)
	var e := size * 0.5
	for w in [[Vector3(0, 0, -e), Vector3(size, 3.6, 0.5)], [Vector3(0, 0, e), Vector3(size, 3.6, 0.5)],
			[Vector3(-e, 0, 0), Vector3(0.5, 3.6, size)], [Vector3(e, 0, 0), Vector3(0.5, 3.6, size)]]:
		_block(w[0] + Vector3(0, y0, 0), w[1], wall_tiles)
	# pillars every other grid line, so it reads as a huge tiled hall
	for x in range(1, Tuning.GRID, 2):
		for z in range(1, Tuning.GRID, 2):
			var p := Vector3((x - Tuning.GRID * 0.5) * Tuning.CELL, y0, (z - Tuning.GRID * 0.5) * Tuning.CELL)
			_block(p, Vector3(0.8, 3.6, 0.8), wall_tiles)
	var spots := [Vector2i(1, 2), Vector2i(Tuning.GRID - 2, 2), Vector2i(Maze.MID, Tuning.GRID - 2)]
	for c in spots:
		var t: Node3D = (load("res://assets/models/noclip/trampoline.glb") as PackedScene).instantiate()
		add_child(t)
		var pos := maze.cell_center(c) + Vector3(0, y0, 0)
		t.position = pos
		trampolines.append(t)
		maze.trampoline_spots.append(pos)
		var l := OmniLight3D.new()
		l.light_color = Color(0.7, 0.85, 1.0)
		l.light_energy = 2.2
		l.omni_range = 9.0
		l.position = pos + Vector3(0, 3.0, 0)
		add_child(l)
		var beam := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 3.6)
		beam.mesh = q
		beam.material_override = MatUtil.glow("light_01", Color(0.6, 0.85, 1.0, 0.35))
		beam.position = pos + Vector3(0, 1.8, 0)
		add_child(beam)
	var ladder: Node3D = (load("res://assets/models/props/pool_ladder.glb") as PackedScene).instantiate()
	add_child(ladder)
	ladder.position = Vector3(-e + 0.4, y0, 3.0)
	ladder.rotation.y = PI * 0.5


func _plane(size: Vector2, at: Vector3, mat: Material, flip: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = size
	p.flip_faces = flip
	mi.mesh = p
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _block(at: Vector3, size: Vector3, mat: Material) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.BOUNDARY
	b.add_to_group("walls")
	b.set_meta("box_half", Vector2(size.x * 0.5, size.z * 0.5))
	var pm := PhysicsMaterial.new()
	pm.friction = 0.0
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position.y = size.y * 0.5
	b.add_child(mi)
	add_child(b)
	b.position = at


func _process(delta: float) -> void:
	_t += delta
	_water_mat.uv1_offset = Vector3(_t * 0.01, _t * 0.006, 0)


func _physics_process(_delta: float) -> void:
	if Net.is_client():
		return
	for cat in Game.cats:
		if not is_instance_valid(cat) or cat.out_of_play or not cat.under:
			continue
		if Game.now() < float(_cooldown.get(cat, 0.0)):
			continue
		for t in trampolines:
			var d: Vector3 = cat.global_position - t.global_position
			if Vector2(d.x, d.z).length() < 1.35 and d.y < 1.6:
				_cooldown[cat] = Game.now() + 2.0
				cat.bounce_up()
				break


func nearest_trampoline(p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for t in trampolines:
		var d := p.distance_to(t.global_position)
		if d < bd:
			bd = d
			best = t.global_position
	return best
