class_name Items
extends RefCounted
# What comes out of a prop box. The cat that's behind gets the nastier stuff.

const ALL := ["NOCLIP", "LAUGH TRACK", "CUE CARD", "SPRING"]
const BLURB := {
	"NOCLIP": "phase through walls for 3 s",
	"LAUGH TRACK": "flattens every Reject near you",
	"CUE CARD": "freezes the other cat",
	"SPRING": "next SLAM is huge",
}


static func roll(cat: Cat) -> String:
	var behind := false
	if Game.cats.size() == 2:
		var other: Cat = Game.cats[1 - cat.slot]
		behind = is_instance_valid(other) and other.tapes > cat.tapes
	var weights := {"NOCLIP": 3.0, "LAUGH TRACK": 2.0, "CUE CARD": 1.0, "SPRING": 3.0}
	if behind:
		weights["CUE CARD"] = 4.0
		weights["NOCLIP"] = 4.0
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r := randf() * total
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return "SPRING"


static func use(cat: Cat) -> void:
	var it := cat.item
	cat.item = ""
	match it:
		"NOCLIP":
			cat.start_ghost(Tuning.NOCLIP_ITEM_TIME)
		"LAUGH TRACK":
			for r in cat.get_tree().get_nodes_in_group("rejects"):
				if r.global_position.distance_to(cat.global_position) < Tuning.LAUGH_RADIUS:
					r.flatten(cat)
			Juice.ring(cat.global_position, Tuning.LAUGH_RADIUS * 0.5, Color("#FFD23F"), 0.6)
		"CUE CARD":
			if Game.cats.size() == 2:
				var other: Cat = Game.cats[1 - cat.slot]
				if is_instance_valid(other):
					other.lock_input(Tuning.CUE_CARD_TIME)
					other.linear_velocity *= 0.3
		"SPRING":
			cat.spring_ready = true
	Game.stat_add(cat.slot, "items")
	Events.item_used.emit(cat, it)
