extends Node
# All the numbers live here. If something feels off, change it here and nowhere else.

# cat body
const CAT_RADIUS := 0.55
const CAT_MASS := 1.0
const CAT_VISUAL_SCALE := 0.78
const GRAVITY_SCALE := 2.0
const LINEAR_DAMP := 0.45
const TURN_RATE := 3.0
const MOVE_FORCE := 30.0
const BRAKE_MULT := 2.2
const MAX_DRIVE_SPEED := 9.0
const GRIP := 5.0
const BOUNCE_NO_GRIP := 0.4
const SLAM_IMPULSE := 9.0
const SLAM_COOLDOWN := 0.9
const WALL_MULT := 1.12
const WALL_MIN_EXIT := 6.0
const WALL_MIN_NORMAL := 2.5
const SPEED_CAP := 26.0
const HIT_PUNCH := 0.55
const HIT_MIN_SPEED := 3.0
const STEAL_SPEED := 9.0
const WALL_HIT_COOLDOWN := 0.08

# ice (wet floor rig, flooded floor)
const ICE_DAMP := 0.06
const ICE_GRIP := 0.4
const WATER_DAMP := 1.6

# maze
const GRID := 11
const CELL := 5.5
const WALL_T := 0.35
const WALL_H := 3.0
const PAD_H := 1.0
const EXTRA_OPENINGS := 0.2
const HOLE := 2.2
const RANDOM_TRAPDOORS := 6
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
const ACT2_AT := 50.0
const OVERTIME_AT := 150.0
const HARD_CAP := 180.0
const IDLE_TO_ATTRACT := 25.0

# rig board
const RIG_EVERY := 20.0
const RIG_EVERY_ACT3 := 15.0
const RIG_FIRST := 20.0
const RIG_WARN := 1.2
const LIGHTS_OUT_TIME := 8.0
const WET_TIME := 10.0
const SIZE_TIME := 12.0
const RIG_TRAPDOOR_TIME := 8.0

# rejects
const REJECT_SPEED := 4.6
const REJECT_SPEED_ACT3 := 6.2
const REJECT_WANDER_SPEED := 2.6
const REJECT_NOTICE_CELLS := 4     # they only hunt you within this many cells of maze path
const REJECT_CATCH_DIST := 1.15
const REJECT_FLATTEN_SPEED := 11.0
const REJECT_FLAT_TIME := 5.0
const REJECT_COOLDOWN := 3.0
const SERVED_WINDOW := 1.5

# the fan
const FAN_SPEED := 9.0
const FAN_TOUCH := 1.1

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
