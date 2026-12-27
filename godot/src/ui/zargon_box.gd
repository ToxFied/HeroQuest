class_name ZargonBox
extends Control
## Zargon in the corner, talking.

const FACE := 136.0
const WIDTH := 400.0
const MOODS: Dictionary[StringName, Array] = {
	&"laugh": [&"hero_miss", &"hero_down", &"trap", &"mimic", &"friendly_fire", &"lose", &"hero_hurt", &"search_nothing", &"title_loser", &"twist_mimics", &"shop_poor", &"cheat_snack", &"heckle"],
	&"angry": [&"kill", &"ogre_half", &"dragon_half", &"zargon_half", &"objected", &"objected_often", &"my_command", &"win", &"trap_found", &"boss_zargon", &"seal", &"title_winner", &"fall", &"clock_out"],
	&"shock": [&"multi_kill", &"hero_big", &"reroll", &"keg", &"secret", &"heist", &"title_kevin", &"shop_rich"],
	&"smug": [&"title", &"continue", &"new_run", &"daily", &"shop", &"revive", &"reveal", &"reveal_elite", &"locked", &"twist_watching", &"twist_traps", &"route"],
}

signal mood_changed(mood: StringName)

## Off on the title screen, where the real thing is sitting right there.
var show_face := true
var _mood: StringName = &"neutral"
var _line := ""
var _shown := 0.0
var _hold := 0.0
var _spoken := 0
var _pace := 42.0  ## Letters a second.
var _mumbles_from := 0.0  ## When the mumbling starts, for lines nobody recorded.
var _bob := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(FACE + WIDTH, FACE)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Returns how long he takes to say it.
func say(text: String, topic: StringName) -> float:
	_line = text
	_shown = 0.0
	_spoken = 0
	_hold = 2.2 + text.length() * 0.045
	_set_mood(mood_for(topic))
	var said := Sound.speak(text, _mood)
	var length: float = said[0]
	# The words appear as he says them.
	_pace = maxf(24.0, text.length() / maxf(length - 0.3, 0.3)) if said[1] else 42.0
	_mumbles_from = INF if said[1] else length * _pace
	return length


func _exit_tree() -> void:
	Sound.hush()


static func mood_for(topic: StringName) -> StringName:
	if topic.begins_with("cheat_"):
		return &"smug"
	for mood: StringName in MOODS:
		if topic in MOODS[mood]:
			return mood
	return &"neutral"


func _set_mood(mood: StringName) -> void:
	_mood = mood
	mood_changed.emit(mood)


func _process(delta: float) -> void:
	if _line != "":
		if _shown < _line.length():
			_shown += delta * _pace
			var n := int(_shown / 3.0)
			if n > _spoken:
				_spoken = n
				var i := mini(int(_shown), _line.length() - 1)
				if _line[i] != " " and _shown > _mumbles_from:
					Sound.mumble(_line.unicode_at(i))
			_bob = absf(sin(_shown * 0.7)) * 4.0
		else:
			_bob = 0.0
			_hold -= delta
			if _hold <= 0:
				_line = ""
				_set_mood(&"neutral")
	queue_redraw()


func _draw() -> void:
	if show_face:
		var sheet: Texture2D = Ui.keep("res://assets/tiles/giant.png")
		var wide := sheet.get_width() / Tabletop.MOODS.size()
		draw_texture_rect_region(sheet, Rect2(WIDTH, -_bob, FACE, FACE), Rect2(Tabletop.MOODS.find(_mood) * wide + (wide - FACE) / 2.0, 0, FACE, FACE))
	if _line == "":
		return
	var f := Ui.font()
	var width := WIDTH - 44.0
	if Touch.on:
		# Narrower rather than off the edge of a small screen.
		width = clampf(global_position.x / get_global_transform().get_scale().x + WIDTH - 50.0, 180.0, width)
	var tall := f.get_multiline_string_size(_line, HORIZONTAL_ALIGNMENT_LEFT, width, 24).y
	var used := minf(width, f.get_string_size(_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x)
	var box := Rect2(WIDTH - used - 42, 22, used + 28, tall + 20)
	draw_rect(box, Color.WHITE)
	draw_colored_polygon([Vector2(box.end.x, 48), Vector2(box.end.x + 16, 58), Vector2(box.end.x, 66)], Color.WHITE)
	draw_multiline_string(f, box.position + Vector2(14, 10 + f.get_ascent(24)), _line.substr(0, int(_shown)), HORIZONTAL_ALIGNMENT_LEFT, width, 24, -1, Color.BLACK)
