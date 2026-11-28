extends Node
## Voice queue, barks, SFX pool and music (plan section 21).
## Rigbot lines come from data/voice_lines.json. If a line's .ogg isn't recorded yet,
## Rigbot "talks" in TV babble and the caption still shows, so missing audio never breaks the game.

const SFX_DIR := "res://assets/audio/sfx/"
const VOICE_DIR := "res://assets/audio/voice/"
const MUSIC_DIR := "res://assets/audio/music/"
const BARK_GAP := 4.0
const POOL_SIZE := 14

var _lines: Dictionary = {}
var _cache: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _voice: AudioStreamPlayer
var _music: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _voice_until := 0.0
var _voice_priority := 0
var _last_bark := -100.0
var _last_id := ""
var _talk_token := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_load_lines()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"Voice"
	add_child(_voice)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	_music.volume_db = -14.0
	add_child(_music)
	_hum = AudioStreamPlayer.new()
	_hum.bus = &"Ambience"
	_hum.volume_db = -30.0
	add_child(_hum)


func _setup_buses() -> void:
	for bus_name in ["Voice", "Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, &"Master")
	var vi := AudioServer.get_bus_index("Voice")
	if AudioServer.get_bus_effect_count(vi) == 0:
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 150.0
		AudioServer.add_bus_effect(vi, hp)
		var vc := AudioEffectCompressor.new()
		vc.threshold = -18.0
		vc.ratio = 4.0
		vc.gain = 4.0
		AudioServer.add_bus_effect(vi, vc)
	var mi := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(mi) == 0:
		var duck := AudioEffectCompressor.new()   # music ducks under Rigbot
		duck.sidechain = &"Voice"
		duck.threshold = -30.0
		duck.ratio = 8.0
		duck.release_ms = 400.0
		AudioServer.add_bus_effect(mi, duck)
	var master := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		AudioServer.add_bus_effect(master, AudioEffectHardLimiter.new())


func _load_lines() -> void:
	var f := FileAccess.open("res://data/voice_lines.json", FileAccess.READ)
	if f == null:
		push_warning("voice_lines.json missing")
		return
	var data = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		for k in data:
			if not str(k).begins_with("_"):
				_lines[k] = str(data[k])


func _real_now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
	_cache[path] = s
	return s


# ------------------------------------------------------------------ SFX
func sfx(name: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var s := _stream(SFX_DIR + name + ".wav")
	if s == null:
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % POOL_SIZE
	p.stream = s
	p.pitch_scale = clampf(pitch, 0.3, 3.0)
	p.volume_db = volume_db
	p.play()


func bounce(speed: float) -> void:
	var t := clampf(speed / Tuning.SPEED_CAP, 0.0, 1.0)
	sfx("bounce_%d" % randi_range(0, 3), 0.8 + t * 0.8, -6.0 + t * 6.0)


# ------------------------------------------------------------------ voice
func is_talking() -> bool:
	return _real_now() < _voice_until


## Rigbot says a random line whose id starts with `prefix` (exact id also works).
## bark = an in-round reaction: skipped if Rigbot is talking or barked < 4 s ago.
## Returns how long the line lasts (0 if skipped).
func say(prefix: String, priority: int = 1, bark: bool = false) -> float:
	var now := _real_now()
	if bark and (now - _last_bark < BARK_GAP or is_talking()):
		return 0.0
	if is_talking() and priority < _voice_priority:
		return 0.0
	# in Head-to-Head the host picks every line and sends it over, so both laptops say the same thing
	if Net.is_client():
		return 0.0
	var ids := _ids_for(prefix)
	if ids.is_empty():
		return 0.0
	var id: String = ids[randi() % ids.size()]
	if ids.size() > 1 and id == _last_id:
		id = ids[(ids.find(id) + 1) % ids.size()]
	_last_id = id
	Net.send_line(id, priority)
	return _play_line(id, priority, bark)


## Client: play exactly the line the host picked.
func say_exact(id: String, priority: int) -> float:
	if not _lines.has(id):
		return 0.0
	return _play_line(id, priority, false)


func _play_line(id: String, priority: int, bark: bool) -> float:
	var now := _real_now()
	var text: String = _lines[id]
	var words := text.split(" ", false).size()
	var dur := maxf(1.1, words * 0.33)
	var stream := _stream(VOICE_DIR + id + ".ogg")
	if stream != null:
		dur = stream.get_length()
		_voice.stream = stream
		_voice.pitch_scale = 1.0
		_voice.volume_db = 0.0
		_voice.play()
	else:
		_voice.stream = _stream(SFX_DIR + "tv_babble_%d.wav" % randi_range(0, 2))
		_voice.pitch_scale = randf_range(0.95, 1.12)
		_voice.volume_db = -9.0
		_voice.play()
	_voice_until = now + dur
	_voice_priority = priority
	if bark:
		_last_bark = now
	_talk_token += 1
	var token := _talk_token
	Events.caption.emit(text, dur + 0.7)
	Events.rigbot_talking.emit(true)
	get_tree().create_timer(dur, true, false, true).timeout.connect(func() -> void:
		if token == _talk_token:
			if stream == null:
				_voice.stop()
			Events.rigbot_talking.emit(false)
	)
	return dur


func _ids_for(prefix: String) -> Array:
	var out := []
	if _lines.has(prefix):
		out.append(prefix)
	for k in _lines:
		if str(k).begins_with(prefix + "_"):
			out.append(k)
	return out


func has_line(prefix: String) -> bool:
	return not _ids_for(prefix).is_empty()


func stop_voice() -> void:
	_talk_token += 1
	_voice.stop()
	_voice_until = 0.0
	Events.rigbot_talking.emit(false)


# ------------------------------------------------------------------ music / ambience
func music(name: String, volume_db: float = -14.0) -> void:
	var s := _stream(MUSIC_DIR + name + ".wav")
	if s == null:
		return
	_make_loop(s)
	if _music.stream != s or not _music.playing:
		_music.stream = s
		_music.play()
	_music.volume_db = volume_db


func music_pitch(p: float) -> void:
	_music.pitch_scale = p


func music_stop() -> void:
	_music.stop()


func hum(on: bool, volume_db: float = -30.0) -> void:
	if not on:
		_hum.stop()
		return
	var s := _stream(SFX_DIR + "hum_loop.wav")
	if s == null:
		return
	_make_loop(s)
	_hum.stream = s
	_hum.volume_db = volume_db
	if not _hum.playing:
		_hum.play()


func _make_loop(s: AudioStream) -> void:
	if s is AudioStreamWAV and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
