class_name Layers
extends RefCounted
# Physics layers. Inner walls and the boundary are separate so the NOCLIP item
# can drop inner walls from a cat's mask without letting it leave the maze.

const FLOOR := 1
const CATS := 2
const PROPS := 4
const WALLS := 8
const BOUNDARY := 16
const MOBS := 32

const CAT_MASK := FLOOR | CATS | PROPS | WALLS | BOUNDARY
const PROP_MASK := FLOOR | CATS | PROPS | WALLS | BOUNDARY
const MOB_MASK := WALLS | BOUNDARY
