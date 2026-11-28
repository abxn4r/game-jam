extends Node
# Signal bus. Gameplay emits, the HUD / audio / juice / (later) network listen.

signal wall_hit(cat: Node, wall: Node, speed: float, point: Vector3)
signal toy_hit(attacker: Node, victim: Node, speed: float, point: Vector3)
signal bump(a: Node, b: Node, point: Vector3)
signal slam_used(cat: Node)
signal combo(cat: Node, count: int)

signal tape_picked(cat: Node, tape: Node)
signal tape_dropped(cat: Node, reason: String)
signal door_hit(cat: Node, speed: float, opened: bool)
signal door_dodged()
signal escaped(cat: Node)

signal caught(cat: Node, by: Node, served_by: Node)
signal reject_flattened(reject: Node, by: Node)
signal fan_touched(cat: Node)
signal fell(cat: Node)
signal bounced_up(cat: Node)
signal item_got(cat: Node, item: String)
signal item_used(cat: Node, item: String)

signal rig_warn(rig: String, target_slot: int)
signal rig_started(rig: String, target_slot: int)
signal rig_ended(rig: String)
signal walls_changed(slots: Array)
signal lights(on: bool)
signal act_changed(act: int)
signal overtime()

signal caption(text: String, duration: float)
signal rigbot_talking(on: bool)
signal rigbot_mood(mood: String)
signal banner(text: String, sub: String, color: Color, duration: float)
signal feed(text: String, color: Color)
signal shake(trauma: float)
signal scare(slot: int, kind: String)
