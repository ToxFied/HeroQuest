extends Node
## Player preferences and key bindings, saved between sessions.

signal changed

const PATH := "user://settings.cfg"
const SPEEDS: Array[float] = [1.0, 1.5, 2.2]
const TEXT_SIZES: Array[float] = [0.9, 1.0, 1.12, 1.25]
const FRAME_CAPS: Array[int] = [0, 30, 60, 120]
## What goes in the file, by section. The names are the variables below.
const SAVED: Dictionary[String, Array] = {
	"sound": ["master", "music", "effects", "voice", "mute_unfocused"],
	"display": ["window", "vsync", "frame_cap", "quality", "brightness", "blur"],
	"play": ["speed", "shake", "auto_end", "confirm_end", "follow", "odds", "barks"],
	"looks": ["dice"],
	"access": ["text_size", "colours", "calm", "plain_font"],
}
## Every action that can be bound, with its name and default key.
const ACTIONS: Dictionary[StringName, Array] = {
	&"ability_1": ["First ability", KEY_Q],
	&"ability_2": ["Second ability", KEY_W],
	&"ability_3": ["Third ability", KEY_E],
	&"shove": ["Shove", KEY_R],
	&"search": ["Search", KEY_F],
	&"gear": ["Gear", KEY_I],
	&"undo": ["Take back a move", KEY_Z],
	&"end_turn": ["End turn, hurry", KEY_SPACE],
	&"next_hero": ["Next hero", KEY_TAB],
	&"hero_1": ["Hero 1", KEY_1],
	&"hero_2": ["Hero 2", KEY_2],
	&"hero_3": ["Hero 3", KEY_3],
	&"hero_4": ["Hero 4", KEY_4],
	&"danger": ["Show danger (hold)", KEY_X],
	&"follow": ["Party follows", KEY_G],
	&"help": ["Help", KEY_H],
	&"command": ["Type a command", KEY_SLASH],
	&"camera_left": ["Camera left", KEY_LEFT],
	&"camera_right": ["Camera right", KEY_RIGHT],
	&"camera_up": ["Camera up", KEY_UP],
	&"camera_down": ["Camera down", KEY_DOWN],
}

var master := 0.8
var music := 0.6
var effects := 0.8
var voice := 0.7
var mute_unfocused := true

var window := 0  ## 0 windowed, 1 borderless, 2 fullscreen.
var vsync := true
var frame_cap := 2 if Touch.on else 0  ## Index into FRAME_CAPS.
var quality := 1 if Touch.on else 2  ## 0 low, 1 medium, 2 high.
var brightness := 1.0
var blur := true  ## Depth of field.

var speed := 0
var shake := 1.0
var auto_end := true  ## End the turn once nobody has anything left to do.
var confirm_end := false  ## Ask before ending a turn with actions left.
var follow := true  ## The camera follows the action.
var odds := true
var barks := true  ## Heroes comment on things.

var text_size := 1
var colours := 0  ## 1 is the palette for colour blindness.
var calm := false  ## Fewer flashes and no hit freeze.
var plain_font := false

var dice := 0  ## Index into Feats.DICE.

var fresh := false  ## Nothing was saved yet, so nobody has picked a quality.
var _keys: Dictionary[StringName, Key] = {}


func _ready() -> void:
	var file := ConfigFile.new()
	fresh = file.load(PATH) != OK
	if not fresh:
		for section: String in SAVED:
			for field: String in SAVED[section]:
				var value: Variant = file.get_value(section, field, get(field))
				if typeof(value) == typeof(get(field)):
					set(field, value)
	for id: StringName in ACTIONS:
		InputMap.add_action(id)
		bind(id, int(file.get_value("keys", id, ACTIONS[id][1])) as Key)
	_clamp()
	apply()
	get_window().size_changed.connect(func() -> void:
		_scale_view()
		_scale_words())


## The art has 32 pixels to a square, so past about 1440p more of them only cost time. On a phone's
## small screen that point comes sooner, and the battery notices.
func _scale_view() -> void:
	var pixels := Vector2(get_window().size)
	var enough := 1600.0 * 900.0 if Touch.on else 2560.0 * 1440.0
	var most := minf(1.0, sqrt(enough / maxf(pixels.x * pixels.y, 1.0)))
	get_viewport().scaling_3d_scale = most * (0.75 if quality == 0 else 1.0)


func _scale_words() -> void:
	var by := Touch.grow(Vector2(get_window().size), TEXT_SIZES[text_size])
	if not is_equal_approx(get_window().content_scale_factor, by):
		get_window().content_scale_factor = by


## Watches the first second or so of a new install and turns things down when it can't keep up.
func tune(playing: bool = false) -> void:
	if not fresh or DisplayServer.get_name() == "headless":
		return
	if Touch.on:
		if playing:
			fresh = false
			_tune_phone()
		return
	fresh = false
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var times: Array[float] = []
	for i in 45:
		await get_tree().process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	RenderingServer.viewport_set_measure_render_time(view, false)
	times.sort()
	var spent := times[times.size() / 2]
	quality = 2 if spent < 11.0 else (1 if spent < 24.0 else 0)
	save()


## Phones don't always say how long a frame took to draw, so this counts the frames that came late.
func _tune_phone() -> void:
	var times: Array[int] = []
	var last := 0
	# The first two seconds go to loading things.
	for i in 240:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if i >= 120:
			times.append(now - last)
		last = now
	times.sort()
	if times[times.size() / 2] > 21000 and quality > 0:
		quality -= 1
	save()


func _clamp() -> void:
	speed = clampi(speed, 0, SPEEDS.size() - 1)
	text_size = clampi(text_size, 0, TEXT_SIZES.size() - 1)
	frame_cap = clampi(frame_cap, 0, FRAME_CAPS.size() - 1)
	quality = clampi(quality, 0, 2)
	window = clampi(window, 0, 2)
	dice = clampi(dice, 0, Feats.DICE.size() - 1)
	brightness = clampf(brightness, 0.7, 1.4)


func key(action: StringName) -> Key:
	return _keys[action]


func key_name(action: StringName) -> String:
	return OS.get_keycode_string(_keys[action])


## Binds a key. Whoever had it gets the old key of `action` instead.
func bind(action: StringName, code: Key) -> void:
	var before: Key = _keys.get(action, KEY_NONE)
	for other: StringName in _keys:
		if other != action and _keys[other] == code:
			_put(other, before)
	_put(action, code)


func _put(action: StringName, code: Key) -> void:
	_keys[action] = code
	InputMap.action_erase_events(action)
	var event := InputEventKey.new()
	event.keycode = code
	InputMap.action_add_event(action, event)


func reset_keys() -> void:
	for id: StringName in ACTIONS:
		_put(id, ACTIONS[id][1] as Key)


## Puts one section back to how it shipped.
func reset(section: String) -> void:
	var fresh: Node = (get_script() as GDScript).new()
	for field: String in SAVED[section]:
		set(field, fresh.get(field))
	fresh.free()
	apply()


func apply() -> void:
	Ui.palette(colours == 1)
	Ui.set_font(plain_font)
	if DisplayServer.get_name() != "headless":
		var modes: Array[DisplayServer.WindowMode] = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		var now := DisplayServer.window_get_mode()
		if not Touch.on and now != modes[window] and not (window == 0 and now == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(modes[window])
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = FRAME_CAPS[frame_cap]
		var view := get_viewport()
		view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
		_scale_view()
	_scale_words()
	changed.emit()


func save() -> void:
	var file := ConfigFile.new()
	for section: String in SAVED:
		for field: String in SAVED[section]:
			file.set_value(section, field, get(field))
	for id: StringName in _keys:
		file.set_value("keys", id, _keys[id])
	file.save(PATH)
	apply()
