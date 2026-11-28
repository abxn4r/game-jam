extends SceneTree
## Dev helper: `godot --headless --path . --script res://scripts/dev/check_scripts.gd`
## Loads every script so parse errors show up in one run.


func _init() -> void:
	var bad := 0
	var files := []
	_collect("res://autoload", files)
	_collect("res://scripts", files)
	for f in files:
		var s: Script = load(f)
		if s == null or not s.can_instantiate():
			bad += 1
			print("FAIL ", f)
	print("checked %d scripts, %d failed" % [files.size(), bad])
	quit(1 if bad > 0 else 0)


func _collect(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		_collect(dir.path_join(sub), out)
