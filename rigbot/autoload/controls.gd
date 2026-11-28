extends Node
# Key bindings, built in code. One player per keyboard, so both key sets drive the same cat.
# Physical keycodes so it works on any keyboard layout.

const KEYS := {
	"left": [KEY_A, KEY_LEFT],
	"right": [KEY_D, KEY_RIGHT],
	"up": [KEY_W, KEY_UP],
	"down": [KEY_S, KEY_DOWN],
	"slam": [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER],
	"item": [KEY_SHIFT, KEY_E],
	"jump": [KEY_SPACE],          # Real World mode
	"sprint": [KEY_SHIFT],        # Real World mode
	"map": [KEY_TAB],
	"pause": [KEY_ESCAPE],
	"debug": [KEY_F3],
}


func _ready() -> void:
	for action in KEYS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.2)
		for kc in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = kc
			InputMap.action_add_event(action, ev)
