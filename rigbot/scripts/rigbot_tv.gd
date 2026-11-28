class_name RigbotTV
extends Node3D
## Rigbot on the far wall (plan sections 7, 12): a CRT TV whose screen shows a pixel face.
## Faces are drawn in code (no art dependency), so T3's PNG faces can replace them later
## by dropping files into assets/textures/rigbot_faces/<mood>.png.

const W := 40
const H := 30
const BG := Color("#1FB89C")
const BG_DARK := Color("#17917B")
const INK := Color("#08302A")
const SWEAT := Color("#9FE7FF")
const TEAR := Color("#7FD3FF")
const BLUSH := Color("#FF7FA0")

var screen: MeshInstance3D
var mood := "nervous"
var react := ""
var _react_until := 0.0
var talking := false
var _mouth_open := false
var _mouth_t := 0.0
var _mat: StandardMaterial3D
var _cache: Dictionary = {}
var _t := 0.0
var _antennas: Array[Node3D] = []
var _base_y := 0.0
var _model: Node3D


func build() -> void:
	_model = (load("res://assets/models/rigbot/rigbot_tv.glb") as PackedScene).instantiate()
	add_child(_model)
	var mount: Node3D = (load("res://assets/models/rigbot/tv_mount.glb") as PackedScene).instantiate()
	add_child(mount)
	screen = _model.find_child("tv_screen", true, false)
	for n in ["antenna_l", "antenna_r"]:
		var a: Node3D = _model.find_child(n, true, false)
		if a:
			_antennas.append(a)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if screen:
		screen.set_surface_override_material(0, _mat)
	_base_y = position.y
	Events.rigbot_talking.connect(func(on: bool) -> void: talking = on)
	Events.rigbot_mood.connect(func(m: String) -> void: mood = m)
	Events.caught.connect(func(_c, _r, _s) -> void: flash("laughing", 1.0))
	Events.toy_hit.connect(func(_a, _v, s: float, _p) -> void:
		if s > 14.0:
			flash("shocked", 0.6))
	Events.rig_warn.connect(func(_r, _s) -> void: flash("smug", 1.5))
	Events.combo.connect(func(_c, _n) -> void: flash("laughing", 0.8))
	Events.escaped.connect(func(_c) -> void: flash("shocked", 3.0))
	_apply()


func flash(face: String, seconds: float) -> void:
	react = face
	_react_until = Time.get_ticks_msec() / 1000.0 + seconds


func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 1.3) * 0.06
	rotation.z = sin(_t * 0.9) * 0.025
	for i in _antennas.size():
		_antennas[i].rotation.z = sin(_t * (3.0 + i) + i) * 0.08
	if talking:
		_mouth_t += delta
		if _mouth_t > 0.09:
			_mouth_t = 0.0
			_mouth_open = randf() < 0.65
	else:
		_mouth_open = false
	if react != "" and Time.get_ticks_msec() / 1000.0 > _react_until:
		react = ""
	_apply()


func _apply() -> void:
	var face := react if react != "" else mood
	var key := "%s_%d" % [face, int(_mouth_open)]
	if not _cache.has(key):
		_cache[key] = _draw(face, _mouth_open)
	if _mat.albedo_texture != _cache[key]:
		_mat.albedo_texture = _cache[key]


# ---------------------------------------------------------------- pixel faces
func _draw(face: String, mouth_open: bool) -> Texture2D:
	var png := "res://assets/textures/rigbot_faces/%s.png" % face
	if ResourceLoader.exists(png):
		return load(png)
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	for y in range(0, H, 2):
		for x in W:
			img.set_pixel(x, y, BG_DARK)
	var ex := [12, 27]
	var ey := 11
	match face:
		"smug":
			# sunglasses + smirk
			_rect(img, 7, 9, 26, 2, INK)
			_rect(img, 8, 10, 9, 5, INK)
			_rect(img, 23, 10, 9, 5, INK)
			_rect(img, 10, 11, 2, 1, Color(1, 1, 1, 0.6))
			_rect(img, 25, 11, 2, 1, Color(1, 1, 1, 0.6))
			_mouth_smirk(img, mouth_open)
		"nervous":
			for x in ex:
				_rect(img, x - 2, ey - 2, 4, 4, INK)
				_rect(img, x + 0, ey - 1, 1, 1, BG)
			_rect(img, 8, 6, 6, 1, INK)
			_rect(img, 25, 7, 6, 1, INK)
			_rect(img, 33, 4, 2, 3, SWEAT)
			_rect(img, 34, 7, 1, 1, SWEAT)
			_mouth_wobbly(img, mouth_open)
		"desperate":
			for x in ex:
				_rect(img, x - 3, ey, 6, 1, INK)
				_rect(img, x - 2, ey - 3, 1, 2, INK)
				_rect(img, x + 1, ey - 3, 1, 2, INK)
				_rect(img, x - 1, ey + 2, 2, 6, TEAR)
			_mouth_frown(img, mouth_open)
		"shocked":
			for x in ex:
				_ring(img, x, ey, 4)
				_rect(img, x - 1, ey - 1, 2, 2, INK)
			_ring(img, 20, 22, 3)
		"laughing":
			for x in ex:
				_rect(img, x - 3, ey, 2, 1, INK)
				_rect(img, x - 1, ey - 2, 2, 1, INK)
				_rect(img, x + 1, ey, 2, 1, INK)
			_rect(img, 6, 15, 4, 2, BLUSH)
			_rect(img, 30, 15, 4, 2, BLUSH)
			_rect(img, 13, 18, 14, 2, INK)
			_rect(img, 14, 20, 12, 3 if mouth_open else 2, INK)
			_rect(img, 15, 20, 10, 1, Color("#FF6F7D"))
		"glitch":
			img.fill(BG)
			for i in 40:
				_rect(img, randi() % W, randi() % H, randi_range(3, 14), 1, [INK, Color.WHITE, Color("#FF2A55")][randi() % 3])
		"no_signal":
			var bars := [Color.WHITE, Color.YELLOW, Color.CYAN, Color.GREEN, Color.MAGENTA, Color.RED, Color.BLUE]
			for i in bars.size():
				_rect(img, i * 6, 0, 6, H, bars[i])
		_:
			for x in ex:
				_rect(img, x - 2, ey - 2, 4, 4, INK)
			_mouth_smirk(img, mouth_open)
	var tex := ImageTexture.create_from_image(img)
	return tex


func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(maxi(0, y), mini(H, y + h)):
		for xx in range(maxi(0, x), mini(W, x + w)):
			img.set_pixel(xx, yy, c)


func _ring(img: Image, cx: int, cy: int, r: int) -> void:
	for yy in range(cy - r, cy + r + 1):
		for xx in range(cx - r, cx + r + 1):
			var d := Vector2(xx - cx, yy - cy).length()
			if d <= r + 0.4 and d >= r - 1.0 and xx >= 0 and xx < W and yy >= 0 and yy < H:
				img.set_pixel(xx, yy, INK)


func _mouth_smirk(img: Image, open: bool) -> void:
	if open:
		_rect(img, 14, 19, 12, 4, INK)
		_rect(img, 15, 22, 10, 1, Color("#FF6F7D"))
	else:
		_rect(img, 14, 21, 9, 1, INK)
		_rect(img, 23, 20, 2, 1, INK)
		_rect(img, 25, 19, 2, 1, INK)


func _mouth_wobbly(img: Image, open: bool) -> void:
	if open:
		_rect(img, 15, 19, 10, 4, INK)
	else:
		for i in 12:
			_rect(img, 14 + i, 21 + (i % 2), 1, 1, INK)


func _mouth_frown(img: Image, open: bool) -> void:
	if open:
		_rect(img, 15, 20, 10, 4, INK)
	else:
		_rect(img, 15, 22, 10, 1, INK)
		_rect(img, 13, 23, 2, 1, INK)
		_rect(img, 25, 23, 2, 1, INK)
