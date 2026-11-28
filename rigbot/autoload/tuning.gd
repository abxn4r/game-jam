extends Node
# All the numbers live here. If something feels off, change it here and nowhere else.

# cat body
const CAT_RADIUS := 0.8             # was 0.55: cats were too small in the bigger maze
const CAT_MASS := 1.0
const OWN_FACE_SCALE := 1.35         # your own cat is just its face card, this much bigger
const CAT_VISUAL_SCALE := 1.13       # was 0.78 (same 1.45x as the radius)
const GRAVITY_SCALE := 2.0
const LINEAR_DAMP := 0.45
const TURN_RATE := 3.3
const MOVE_FORCE := 30.0
const BRAKE_MULT := 2.2
const MAX_DRIVE_SPEED := 9.0
const GRIP := 5.0
const BOUNCE_NO_GRIP := 0.25
const SLAM_IMPULSE := 9.0
const SLAM_COOLDOWN := 0.9
const WALL_MULT := 1.05             # was 1.12: bounces were too wild to control
const WALL_MIN_EXIT := 3.0          # was 6: a gentle touch no longer fires you across the room
const WALL_MIN_NORMAL := 3.5        # below this you slide along the wall instead of bouncing
const SPEED_CAP := 22.0
const HIT_PUNCH := 0.55
const HIT_MIN_SPEED := 3.0
const STEAL_SPEED := 9.0
const WALL_HIT_COOLDOWN := 0.08

# ice (wet floor rig, flooded floor)
const ICE_DAMP := 0.06
const ICE_GRIP := 0.4
const WATER_DAMP := 1.6

# maze
const GRID := 9                     # was 11: fewer, bigger rooms
const CELL := 7.0                   # was 5.5: wider corridors
const WALL_T := 0.35
const WALL_H := 3.0
const PAD_H := 1.0
const EXTRA_OPENINGS := 0.32        # more loops, fewer dead ends
const HOLE := 2.2
const RANDOM_TRAPDOORS := 2
const TRAPDOOR_CREAK := 0.45
const TRAPDOOR_OPEN := 6.0
const UNDER_Y := -12.0
const NOCLIP_Y := -24.0

# tapes and the door
const TAPES_NEEDED := 3
const TAPE_COUNT := 8
const DOOR_BREAK_SPEED := 14.0
const DOOR_DODGE_RANGE := 7.0

# match
const ACT2_AT := 60.0
const OVERTIME_AT := 150.0
const HARD_CAP := 180.0
const IDLE_TO_ATTRACT := 25.0

# chase camera. Godot's fov is VERTICAL: 70 was ~100 degrees wide on a 16:9 screen (fisheye).
const CAM_DIST := 5.6          # metres behind the cat
const CAM_HEIGHT := 2.55       # metres above the floor (the ceiling is at 3.0)
const CAM_LOOK_AHEAD := 1.6    # aims a little in front of the cat...
const CAM_LOOK_Y := 0.45       # ...and low, so the camera tilts down onto the floor (~19 degrees)
const CAM_FOV_SLOW := 58.0
const CAM_FOV_FAST := 66.0     # widens a little at high speed

# pacing and help (Phase 1 polish)
const MAX_REJECTS := 2              # none in Act 1, one from Act 2, a second in Act 3
const CUT_INS := false               # the live camera cut-in confused new players
const HINT_CONTROLS_FOR := 20.0      # seconds the controls strip stays on screen

# rig board
const RIG_EVERY := 30.0
const RIG_EVERY_ACT3 := 22.0
const RIG_FIRST := 35.0
const RIG_WARN := 1.8
const LIGHTS_OUT_TIME := 8.0
const WET_TIME := 10.0
const SIZE_TIME := 12.0
const RIG_TRAPDOOR_TIME := 8.0

# rejects
const REJECT_SPEED := 3.8
const REJECT_SPEED_ACT3 := 5.0
const REJECT_WANDER_SPEED := 2.6
const REJECT_NOTICE_CELLS := 4     # they only hunt you within this many cells of maze path
const REJECT_CATCH_DIST := 1.55
const REJECT_FLATTEN_SPEED := 11.0
const REJECT_FLAT_TIME := 5.0
const REJECT_COOLDOWN := 3.0
const SERVED_WINDOW := 1.5

# the fan
const FAN_SPEED := 7.0
const FAN_TOUCH := 1.5

# prop boxes
const PROP_BOXES := 4
const PROP_RESPAWN := 20.0
const NOCLIP_ITEM_TIME := 3.0
const CUE_CARD_TIME := 1.5
const LAUGH_RADIUS := 12.0
const SPRING_MULT := 2.2

# juice
const HITSTOP_SHORT := 0.045
const HITSTOP_LONG := 0.08

# bot
const BOT_THINK := 0.15

# look
const TEAM_COLORS := [Color("#FF3B5C"), Color("#2EC8FF")]
const TEAM_NAMES := ["RED", "BLUE"]
const REJECT_TINT := Color("#8C8A86")

const CATS := [
	{"id": "mog", "name": "MOG", "glb": "res://assets/models/cats/cat_mog.glb", "mass": 1.1, "force": 0.96, "squeak": 0.8},
	{"id": "gigachad", "name": "GIGACHAD", "glb": "res://assets/models/cats/cat_gigachad.glb", "mass": 1.1, "force": 0.96, "squeak": 0.75},
	{"id": "brow", "name": "BROW", "glb": "res://assets/models/cats/cat_brow.glb", "mass": 1.0, "force": 1.0, "squeak": 0.9},
	{"id": "meowl", "name": "MEOWL", "glb": "res://assets/models/cats/cat_meowl.glb", "mass": 0.85, "force": 1.08, "squeak": 1.35},
	{"id": "chonk", "name": "CHONK", "glb": "res://assets/models/cats/cat_chonk.glb", "mass": 1.2, "force": 0.92, "squeak": 1.15},
	{"id": "hola", "name": "HOLA", "glb": "res://assets/models/cats/cat_hola.glb", "mass": 1.0, "force": 1.0, "squeak": 1.0},
	{"id": "sarge", "name": "SARGE", "glb": "res://assets/models/cats/cat_sarge.glb", "mass": 1.0, "force": 1.02, "squeak": 0.95},
]
const INTERN := {"id": "intern", "name": "THE INTERN", "glb": "res://assets/models/cats/cat_intern.glb", "mass": 1.0, "force": 1.0, "squeak": 1.1}
