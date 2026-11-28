class_name RW
extends RefCounted
# Every number for the Real World mode (branch `realworld`) lives here.
#
# The loop: race across the real world to the studio. Fall off the course, into the river,
# or get caught by a cat, and you noclip into the Backrooms. Find the EXIT trampoline there
# to bounce back up to your last checkpoint.

# where the two worlds sit. The Backrooms maze is built at the origin (it already lives
# there); the real world floats far above it, so the two never see each other.
const REAL_Y := 120.0
const FALL_LIMIT := -14.0          # below this (relative to REAL_Y) you've fallen out of reality

# the hero
const WALK_SPEED := 4.6
const RUN_SPEED := 8.0             # hold SHIFT
const BACKROOMS_SPEED_MULT := 0.95
const ACCEL := 32.0
const AIR_ACCEL := 12.0
const TURN_SPEED := 2.6            # A/D turn the camera, radians per second
const MOUSE_SENS := 0.0028
const JUMP_VELOCITY := 7.4
const GRAVITY := 20.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.14
const HERO_RADIUS := 0.35
const HERO_HEIGHT := 1.75

# camera
const CAM_DIST := 4.4
const CAM_HEIGHT := 1.55           # above the hero's feet: pivot height
const CAM_PITCH := -0.22           # radians, looking slightly down
const CAM_FOV := 62.0

# cats (mobs)
const MOB_OUTDOOR_SPEED := 4.2
const MOB_OUTDOOR_NOTICE := 11.0
const MOB_BACKROOMS_SPEED := 4.0
const MOB_BACKROOMS_COUNT := 3
const MOB_CATCH := 1.1
const MOB_SCALE := 0.85

# the river
const TILE_SINK_DELAY := 0.9       # sinking tiles start to drop this long after you land
const TILE_SINK_TIME := 2.2

# graphics
const HIGH_QUALITY := true         # shadows, SSAO, volumetric fog (Forward+ only; web ignores)
