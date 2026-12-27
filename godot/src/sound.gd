extends Node
## Plays effects from a small pool of players, crossfades music and lets Zargon talk.

const VOICES := 14

var _effects: Dictionary[String, AudioStream] = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: Array[AudioStreamPlayer] = []
var _live := 0
var _track := ""
var _last: Dictionary[String, int] = {}
var _mouth := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()
var _place := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Effects", "Voice"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		p.volume_db = -60
		add_child(p)
		_music.append(p)
	_mouth.bus = &"Voice"
	add_child(_mouth)
	_air.bus = &"Effects"
	add_child(_air)
	Settings.changed.connect(_levels)
	_levels()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Settings.mute_unfocused:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, Settings.master < 0.01)


func _levels() -> void:
	_set_level("Master", Settings.master)
	_set_level("Music", Settings.music)
	_set_level("Effects", Settings.effects)
	_set_level("Voice", Settings.voice)


func _set_level(bus: String, value: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(i, value < 0.01)


func play(id: String, pitch: float = 1.0, wobble: float = 0.05, bus: StringName = &"Effects") -> void:
	if id == "hover" and Touch.on:
		return
	# The same effect twice in one frame just gets louder, so skip it.
	var now := Time.get_ticks_msec()
	if now - _last.get(id, -1000) < 25:
		return
	_last[id] = now
	if not _effects.has(id):
		_effects[id] = load("res://assets/audio/sfx/%s.ogg" % id)
	var p := _pool[_next]
	_next = (_next + 1) % VOICES
	p.stream = _effects[id]
	p.bus = bus
	p.pitch_scale = pitch * randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()


func pick(id: String, count: int, pitch: float = 1.0) -> void:
	play("%s%d" % [id, randi() % count], pitch, 0.08)


## Zargon says a line out loud. Lines with a name in them were never recorded, so those only
## get a noise that fits `mood`. Returns how long he takes and whether these were the words.
func speak(text: String, mood: StringName) -> Array:
	var words := "res://assets/audio/voice/%s.ogg" % slug(text)
	var known := ResourceLoader.exists(words)
	_mouth.stream = load(words if known else "res://assets/audio/voice/%s%d.ogg" % [mood, randi() % 3])
	_mouth.play()
	return [_mouth.stream.get_length(), known]


## One syllable of nothing much.
func mumble(which: int) -> void:
	if not _mouth.playing:
		_mouth.stream = load("res://assets/audio/voice/mumble%d.ogg" % (which % 8))
		_mouth.play()


func hush() -> void:
	_mouth.stop()


## The name of a recording. Has to match slug() in tools/elevenlabs.py.
static func slug(text: String) -> String:
	var out := ""
	for letter in text.to_lower():
		var plain := (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9")
		if plain:
			out += letter
		elif not out.ends_with("_"):
			out += "_"
	return out.lstrip("_").rstrip("_").left(60)


## The quiet noise a place makes. An empty id stops it.
func place(id: String) -> void:
	if id == _place:
		return
	_place = id
	var tween := create_tween()
	if _air.playing:
		tween.tween_property(_air, "volume_db", -60.0, 0.6)
	tween.tween_callback(func() -> void:
		_air.stop()
		if id == "":
			return
		var stream: AudioStreamOggVorbis = load("res://assets/audio/places/%s.ogg" % id)
		stream.loop = true
		_air.stream = stream
		_air.volume_db = -30
		_air.play())
	if id != "":
		tween.tween_property(_air, "volume_db", -6.0, 1.2)


func music(track: String, fade: float = 1.2) -> void:
	if track == _track:
		return
	_track = track
	var old := _music[_live]
	_live = 1 - _live
	var fresh := _music[_live]
	var tween := create_tween().set_parallel()
	tween.tween_property(old, "volume_db", -60.0, fade).set_ease(Tween.EASE_IN)
	if track != "":
		var stream: AudioStreamOggVorbis = load("res://assets/audio/music/%s.ogg" % track)
		stream.loop = true
		fresh.stream = stream
		fresh.volume_db = -30
		fresh.play()
		tween.tween_property(fresh, "volume_db", 0.0, fade).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(old.stop)
