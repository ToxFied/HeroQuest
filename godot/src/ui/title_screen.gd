class_name TitleScreen
extends Node
## Game night. He is already there.

signal wants(what: StringName)

var stage := HomeStage.new()
var _zargon := ZargonBox.new()
var _update: Button
var _grid: GridContainer
var _date := Time.get_date_string_from_system()


func _ready() -> void:
	add_child(stage)
	Sound.music("title")
	Sound.place("fire")
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.theme = Ui.theme()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	var fade := TextureRect.new()
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.set_color(0, Color(0, 0, 0, 0.9))
	ramp.gradient.set_color(1, Color(0, 0, 0, 0.0))
	fade.texture = ramp
	fade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.anchor_right = 0.5
	fade.anchor_bottom = 1.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade)

	var menu := Ui.column(2)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.position += Vector2(80, 34) if not Touch.on else Vector2(56, -22)
	ui.add_child(menu)
	var logo := Ui.label(Lore.GAME_TITLE, 172 if not Touch.on else (140 if ui.get_viewport_rect().size.x > 1150 else 110), Ui.GOLD, true)
	logo.add_theme_color_override("font_shadow_color", Color("6a1a1a"))
	logo.add_theme_constant_override("shadow_offset_x", 4)
	logo.add_theme_constant_override("shadow_offset_y", 8)
	var leaf := ShaderMaterial.new()
	leaf.shader = load("res://src/shaders/logo.gdshader")
	logo.material = leaf
	menu.add_child(logo)
	if Touch.on:
		# Two short columns instead of a tall one.
		var pair := GridContainer.new()
		pair.columns = 2
		pair.add_theme_constant_override("h_separation", 24)
		pair.add_theme_constant_override("v_separation", 10)
		menu.add_child(Ui.flush(pair))
		_grid = pair
	var saved := Run.load_saved() if Run.has_save() else null
	var first: Button
	if saved:
		first = _add(menu, "Continue on floor %d" % saved.depth, &"continue")
	var fresh := _add(menu, "New game", &"new")
	if first == null:
		first = fresh
	var best := Profile.daily_best(_date)
	_add(menu, "Daily dungeon" + ("" if best == 0 else ", best %d" % best), &"daily")
	_add(menu, "The original", &"original")
	_add(menu, "Collection", &"collection")
	_add(menu, "Settings", &"settings")
	_add(menu, "How to play", &"help")
	_update = _add(menu, "", &"update")
	_update.add_theme_color_override("font_color", Ui.GOLD)
	if not Touch.on:
		_add(menu, "Quit", &"quit")
	Updates.changed.connect(_offer)
	_offer()
	if not Touch.on:
		first.grab_focus.call_deferred()

	var makers := Ui.button("From the 2025 original by %s" % " and ".join(Lore.AUTHORS), func() -> void: wants.emit(&"credits"), 27)
	makers.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	makers.grow_vertical = Control.GROW_DIRECTION_BEGIN
	makers.position += Vector2(80, -22) if not Touch.on else Vector2(42, -12)
	ui.add_child(makers)

	var version := Ui.label(Updates.version, 27)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.position += Vector2(-28, -22) if not Touch.on else Vector2(-42, -14)
	ui.add_child(version)

	_zargon.show_face = false
	_zargon.mood_changed.connect(stage.table.mood)
	layer.add_child(_zargon)
	await get_tree().create_timer(0.9).timeout
	_zargon.say(Lore.greeting(), &"title")


func _process(_delta: float) -> void:
	# The bubble hangs on the left of his face.
	_zargon.position = stage.mouth() + Vector2(-ZargonBox.WIDTH - 92, -236)
	if Touch.on:
		_zargon.position.y = maxf(_zargon.position.y, -10)


## The back button on a phone.
func _unhandled_key_input(event: InputEvent) -> void:
	if Touch.on and event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		wants.emit(&"quit")


func _offer() -> void:
	_update.visible = Updates.waiting != ""
	_update.text = ("Update to %s" if Updates.page == "" else "Get version %s") % Updates.waiting


func _add(menu: Control, text: String, what: StringName) -> Button:
	var b := Ui.menu_button(text, func() -> void: wants.emit(what), 40)
	(_grid if _grid else menu).add_child(b)
	return b
