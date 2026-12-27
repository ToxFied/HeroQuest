class_name Credits
extends Overlay
## Where all of this came from. Rolls by itself; the wheel or a held key hurries it along.

signal finished

const PACE := 62.0
const WIDE := 1200.0

var _roll := Ui.column(6)
var _at := 0.0
var _ended := false


func _ready() -> void:
	_roll.alignment = BoxContainer.ALIGNMENT_BEGIN
	_roll.custom_minimum_size.x = WIDE
	add_child(_roll)
	_at = get_viewport_rect().size.y * 0.62
	_say(Lore.GAME_TITLE, 172, Ui.GOLD, true)
	_gap(10)
	_say("The original game, in C", 27)
	for author in Lore.AUTHORS:
		_say(author, 86, Ui.WHITE, true)
	_gap(10)
	_say("Programming II, spring 2025", 27)
	_gap(120)

	_say("Selected commit messages", 54, Ui.GOLD, true)
	_gap(10)
	for entry in Lore.HISTORY:
		_say(entry[1], 40)
		_say(entry[0], 27, Ui.DIM)
		_gap(14)
	_gap(120)

	_say("Cast", 54, Ui.GOLD, true)
	_gap(10)
	_cast(Defs.HERO_ORDER, 4)
	var kits: Array[StringName] = []
	for kind in Defs.HERO_ORDER:
		kits.append(Defs.kits[kind].id)
	_cast(kits, 4)
	var crew: Array[StringName] = []
	for kind: StringName in Defs.monsters:
		if kind not in Defs.BOSSES:
			crew.append(kind)
	_cast(crew, 6)
	for boss: StringName in [&"ogre", &"slime_queen", &"dragon", &"lich"]:
		_star(boss, Defs.monsters[boss].title)
	_star(&"zargon", "Zargon as himself")
	_gap(120)

	_say("Before that", 54, Ui.GOLD, true)
	_say("HeroQuest, the board game", 40)
	_say("Stephen Baker, Milton Bradley and Games Workshop, 1989", 27)
	_say("This is a fan game. HeroQuest and Zargon belong to Hasbro.", 27)
	_gap(60)
	_say("Made with", 54, Ui.GOLD, true)
	_say("Godot Engine", 40)
	_say("Juan Linietsky, Ariel Manzur and contributors, MIT licence", 27)
	_say("Jersey 15, Jacquard 24, VT323", 40)
	_say("Sarah Cadigan-Fried, Peter Hull, SIL Open Font Licence", 27)
	_say("ElevenLabs", 40)
	_say("Zargon's voice and the louder noises", 27)
	_say("Python", 40)
	_say("Every other pixel and every note of music", 27)
	_gap(200)
	_say("Two people started this in C, at ten to midnight on a Tuesday.", 40)
	_say("Thanks for playing it.", 40)
	add_child(Ui.shade(0.86))
	var out := Ui.button("Done", close, 40)
	out.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	out.position += Vector2(26, -26)
	out.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(out)
	Sound.music("camp")
	closed.connect(func() -> void: Sound.music("title"))


func _process(delta: float) -> void:
	var fast := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_DOWN) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (Touch.me != null and Touch.me.down)
	_move(PACE * delta * (6.0 if fast else 1.0))


func _move(by: float) -> void:
	# The last line stops in the middle of the screen.
	var last := size.y * 0.5 - _roll.size.y
	_at = clampf(_at - by, last, size.y * 0.62)
	_roll.position = Vector2((size.x - _roll.size.x) / 2, _at).round()
	if _at <= last and not _ended and _roll.size.y > size.y:
		_ended = true
		finished.emit()


func _gui_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_move(90)
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			_move(-90)


func _say(text: String, letters: int, colour: Color = Ui.WHITE, fancy: bool = false) -> void:
	_roll.add_child(Ui.centre_text(Ui.label(text, letters, colour, fancy)))


func _gap(tall: float) -> void:
	_roll.add_child(Ui.gap(0, tall))


func _cast(kinds: Array[StringName], across: int) -> void:
	for start in range(0, kinds.size(), across):
		var line := Ui.row(0)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		for kind in kinds.slice(start, start + across):
			line.add_child(_credit(kind, 3.0, 200))
		_roll.add_child(line)
		_gap(20)


func _star(kind: StringName, words: String) -> void:
	var f := Figure.make(kind, 3.0)
	f.custom_minimum_size = Vector2(WIDE, 270)
	_roll.add_child(f)
	_say(words, 40)
	_gap(30)


func _credit(kind: StringName, zoom: float, wide: float) -> Control:
	var col := Ui.column(2)
	col.custom_minimum_size.x = wide
	var f := Figure.make(kind, zoom)
	f.custom_minimum_size.y = 52 * zoom
	col.add_child(f)
	var page: Defs.HeroDef = Defs.heroes.get(kind)
	for kit: Defs.HeroDef in Defs.kits.values():
		if kit.id == kind:
			page = kit
	col.add_child(Ui.centre_text(Ui.label(page.title if page else Defs.monsters[kind].title, 27)))
	return col
