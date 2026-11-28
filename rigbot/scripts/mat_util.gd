class_name MatUtil
extends RefCounted
# Material helpers. PBR sets live in res://assets/textures/materials/<name>/ (ambientCG / Poly Haven, CC0).

const MAT_DIR := "res://assets/textures/materials/"

static var _cache: Dictionary = {}


## A PBR material from one of the downloaded sets. `tile` = metres covered by one texture repeat,
## for meshes whose UVs are in metres. `triplanar` ignores the mesh UVs (props, odd shapes).
static func pbr(set_name: String, tint: Color = Color.WHITE, tile: float = 1.0, triplanar: bool = false) -> StandardMaterial3D:
	var key := "%s|%s|%.3f|%s" % [set_name, tint.to_html(), tile, triplanar]
	if _cache.has(key):
		return _cache[key]
	var dir := MAT_DIR + set_name + "/"
	var m := StandardMaterial3D.new()
	m.resource_name = "pbr_" + set_name
	m.albedo_color = tint
	m.albedo_texture = _tex(dir + "albedo.jpg")
	var n := _tex(dir + "normal.jpg")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = 0.8
	var r := _tex(dir + "roughness.jpg")
	if r:
		m.roughness_texture = r
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = 1.0
	var ao := _tex(dir + "ao.jpg")
	if ao:
		m.ao_enabled = true
		m.ao_texture = ao
		m.ao_light_affect = 0.4
	var s := 1.0 / maxf(tile, 0.01)
	m.uv1_scale = Vector3(s, s, s)
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


static func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


static func flat(color: Color, rough: float = 0.8, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func unshaded(color: Color, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	elif color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Soft additive sprite from the Kenney particle pack, always facing the camera.
static func glow(texture_name: String, color: Color) -> StandardMaterial3D:
	var m := unshaded(color, true)
	m.albedo_texture = load("res://assets/textures/particles/%s.png" % texture_name)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = false
	m.disable_receive_shadows = true
	return m


## Meme-face cutouts from the Blender export: crisp alpha scissor and a little self-light,
## so the photos stay readable in dark corridors.
static func fix_faces(n: Node, tint: Color = Color.WHITE) -> void:
	for c in n.get_children():
		fix_faces(c, tint)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D and str(m.resource_name).begins_with("mat_face"):
				var fm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				var rn := str(m.resource_name)
				if rn.ends_with("_back"):
					# the back of the sticker: the photo shows through the paper, mirrored and faded
					var front := "res://assets/textures/cat_faces/face_%s.png" % rn.trim_prefix("mat_face_").trim_suffix("_back")
					if ResourceLoader.exists(front):
						fm.albedo_texture = load(front)
						fm.uv1_scale = Vector3(-1, 1, 1)
						fm.uv1_offset = Vector3(1, 0, 0)
						tint = tint * Color(0.5, 0.47, 0.44)
				fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				fm.alpha_scissor_threshold = 0.5
				fm.roughness = 1.0
				fm.metallic_specular = 0.0
				fm.albedo_color = tint
				fm.emission_enabled = true
				fm.emission_texture = fm.albedo_texture
				fm.emission = tint
				fm.emission_energy_multiplier = 0.35
				mi.set_surface_override_material(i, fm)


## Swap every surface whose imported material name starts with `prefix`.
static func override_named(n: Node, prefix: String, m: Material) -> void:
	for c in n.get_children():
		override_named(c, prefix, m)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(i)
			if orig != null and str(orig.resource_name).begins_with(prefix):
				mi.set_surface_override_material(i, m)


## Every non-face surface gets `m` (the Rejects' washed-out look).
static func override_except_faces(n: Node, m: Material) -> void:
	for c in n.get_children():
		override_except_faces(c, m)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(i)
			if orig == null or not str(orig.resource_name).begins_with("mat_face"):
				mi.set_surface_override_material(i, m)


static func set_shadows_off(n: Node) -> void:
	for c in n.get_children():
		set_shadows_off(c)
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
