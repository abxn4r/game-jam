extends Node
# Head-to-Head over two laptops. The host runs the whole game (physics, AI, Rigbot);
# the client sends its keys and draws what the host tells it.
#
#   input     client -> host   every physics tick, unreliable
#   snapshot  host -> client   30 Hz, unreliable (cats, mobs, tapes, door, clock)
#   world     host -> client   reliable, when the set changes (walls, trapdoors, turntable)
#   relay     host -> client   reliable, gameplay events so the client plays the same feedback
#
# Desktop build only: browsers can't open UDP sockets.

signal hosting_started(ip: String)
signal host_found(ip: String)
signal peer_joined()
signal connected_to_host()
signal connection_lost(reason: String)
signal match_start_received(info: Dictionary)
signal finished_received(info: Dictionary)
signal rematch_requested()

const PORT := 7777
const DISCOVERY_PORT := 7778
const SNAPSHOT_HZ := 30.0
const TAG := "RIGBOT-NOCLIP"

## Events forwarded to the client. Feedback only: the client never runs gameplay from these.
const RELAYED := ["toy_hit", "bump", "wall_hit", "combo", "slam_used", "tape_picked", "tape_dropped",
	"door_hit", "door_dodged", "caught", "reject_flattened", "fan_touched", "fell", "bounced_up",
	"item_got", "item_used", "rig_warn", "rig_started", "rig_ended", "act_changed", "overtime", "escaped"]

enum Role { OFF, HOST, CLIENT }

var role: int = Role.OFF
var peer_id := 0                    # the other laptop
var remote_input := {"drive": Vector2.ZERO, "slams": 0, "items": 0}
var remote_cam := Transform3D.IDENTITY
var remote_fov := 70.0
var sync: Node                      # NetSync, owned by main
var _peer: ENetMultiplayerPeer
var _beacon: PacketPeerUDP
var _listener: PacketPeerUDP
var _beacon_t := 0.0
var _snap_t := 0.0
var _relays_on := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void:
		peer_id = 1
		connected_to_host.emit())
	multiplayer.connection_failed.connect(func() -> void:
		stop()
		connection_lost.emit("couldn't reach the host"))
	multiplayer.server_disconnected.connect(func() -> void:
		stop()
		connection_lost.emit("the host left"))


static func available() -> bool:
	return not OS.has_feature("web")


func is_host() -> bool:
	return role == Role.HOST


func is_client() -> bool:
	return role == Role.CLIENT


func online() -> bool:
	return role != Role.OFF and peer_id != 0


# ------------------------------------------------------------------ host / join
func host() -> Error:
	stop()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(PORT, 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = _peer
	role = Role.HOST
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_hook_relays()
	hosting_started.emit(local_ip())
	return OK


## Listen for a host's beacon on the hotspot. `join()` happens by itself when one shows up,
## unless an address was given on the command line (`-- --join=192.168.43.10`).
func look_for_host() -> void:
	stop()
	_listener = PacketPeerUDP.new()
	if _listener.bind(DISCOVERY_PORT) != OK:
		_listener = null
		connection_lost.emit("discovery port busy")


func join(ip: String) -> Error:
	if _listener:
		_listener.close()
		_listener = null
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip, PORT)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = _peer
	role = Role.CLIENT
	return OK


func stop() -> void:
	if _beacon:
		_beacon.close()
		_beacon = null
	if _listener:
		_listener.close()
		_listener = null
	if _peer:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null
	role = Role.OFF
	peer_id = 0
	remote_input = {"drive": Vector2.ZERO, "slams": 0, "items": 0}


func local_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			return ip
	return "127.0.0.1"


func _on_peer_connected(id: int) -> void:
	if role != Role.HOST:
		return
	if peer_id != 0:
		_peer.disconnect_peer(id)
		return
	peer_id = id
	if _beacon:
		_beacon.close()
		_beacon = null
	peer_joined.emit()


func _on_peer_disconnected(id: int) -> void:
	if id == peer_id:
		peer_id = 0
		if role == Role.HOST:
			connection_lost.emit("the other laptop left")


func _process(delta: float) -> void:
	if _beacon and role == Role.HOST and peer_id == 0:
		_beacon_t -= delta
		if _beacon_t <= 0.0:
			_beacon_t = 0.5
			_beacon.put_packet(("%s|%d" % [TAG, PORT]).to_utf8_buffer())
	if _listener:
		while _listener.get_available_packet_count() > 0:
			var pkt := _listener.get_packet().get_string_from_utf8()
			var ip := _listener.get_packet_ip()
			if pkt.begins_with(TAG) and ip != "":
				host_found.emit(ip)
				join(ip)
				return


func _physics_process(delta: float) -> void:
	if not online():
		return
	if role == Role.CLIENT:
		_send_input()
	elif sync and sync.active:
		_snap_t -= delta
		if _snap_t <= 0.0:
			_snap_t = 1.0 / SNAPSHOT_HZ
			_snapshot.rpc_id(peer_id, sync.build_snapshot())


# ------------------------------------------------------------------ client -> host
var local_source: Node        # PlayerInput on the client
var local_camera: Camera3D


func _send_input() -> void:
	if local_source == null:
		return
	var cam_xf := local_camera.global_transform if local_camera else Transform3D.IDENTITY
	var fov := local_camera.fov if local_camera else 70.0
	_recv_input.rpc_id(1, local_source.get_drive(), local_source.get_slam_count(), local_source.get_item_count(), cam_xf, fov)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _recv_input(drive: Vector2, slams: int, items: int, cam_xf: Transform3D, fov: float) -> void:
	if role != Role.HOST or multiplayer.get_remote_sender_id() != peer_id:
		return
	remote_input = {"drive": drive, "slams": slams, "items": items}
	remote_cam = cam_xf
	remote_fov = fov


func request_rematch() -> void:
	if role == Role.CLIENT and online():
		_rematch.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rematch() -> void:
	if role == Role.HOST:
		rematch_requested.emit()


# ------------------------------------------------------------------ host -> client
@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(data: Dictionary) -> void:
	if sync:
		sync.apply_snapshot(data)


func send_match_start(info: Dictionary) -> void:
	if role == Role.HOST and online():
		_match_start.rpc_id(peer_id, info)


@rpc("authority", "call_remote", "reliable")
func _match_start(info: Dictionary) -> void:
	match_start_received.emit(info)


func send_finished(info: Dictionary) -> void:
	if role == Role.HOST and online():
		_finished.rpc_id(peer_id, info)


@rpc("authority", "call_remote", "reliable")
func _finished(info: Dictionary) -> void:
	finished_received.emit(info)


## A change to the set (walls, trapdoors, ...). The client calls the same method on its maze.
func send_world(op: String, args: Array) -> void:
	if role == Role.HOST and online():
		_world.rpc_id(peer_id, op, args)


@rpc("authority", "call_remote", "reliable")
func _world(op: String, args: Array) -> void:
	if sync:
		sync.apply_world(op, args)


func send_line(id: String, priority: int) -> void:
	if role == Role.HOST and online():
		_line.rpc_id(peer_id, id, priority)


@rpc("authority", "call_remote", "reliable")
func _line(id: String, priority: int) -> void:
	AudioDirector.say_exact(id, priority)


# ------------------------------------------------------------------ event relay
func _hook_relays() -> void:
	if _relays_on:
		return
	_relays_on = true
	for sig in RELAYED:
		Events.connect(sig, func(a = null, b = null, c = null, d = null) -> void:
			if role != Role.HOST or not online() or sync == null or not sync.active:
				return
			var args := [a, b, c, d]
			var n := 0
			for s in Events.get_signal_list():
				if s.name == sig:
					n = s.args.size()
					break
			var packed := []
			for i in n:
				packed.append(sync.encode(args[i]))
			_relay.rpc_id(peer_id, sig, packed))


@rpc("authority", "call_remote", "reliable")
func _relay(sig: String, packed: Array) -> void:
	if sync == null:
		return
	var args := []
	for v in packed:
		args.append(sync.decode(v))
	Events.callv("emit_signal", [sig] + args)
