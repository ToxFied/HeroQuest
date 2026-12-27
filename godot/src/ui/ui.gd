class_name Ui
## Fonts, colours and small builders shared by every screen.

const WHITE := Color.WHITE
const DIM := Color("9a97a8")
const GOLD := Color("ffc94a")
const BLUE := Color("6cb8ff")
const VIOLET := Color("c79bff")
const SHADE := Color(0, 0, 0, 0.82)
const LIT := Color("2b2838")
## Behind icons and pictures.
const TILE := Color("15131c")
## These two swap for the colour-blind palette.
static var RED := Color("ff5a4a")
static var GREEN := Color("7ee06a")

static var _theme: Theme
static var _kept: Dictionary[String, Resource] = {}


## Loads once and holds on. Drawing calls don't keep a texture alive by themselves.
static func keep(path: String) -> Resource:
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]


static func palette(safe: bool) -> void:
	RED = Color("ff8a1f") if safe else Color("ff5a4a")
	GREEN = Color("3fc8f4") if safe else Color("7ee06a")


static var _plain: SystemFont
static var _use_plain := false

static func set_font(plain: bool) -> void:
	_use_plain = plain
	if _theme:
		_theme.default_font = font()


static func font() -> Font:
	if _use_plain:
		if _plain == null:
			_plain = SystemFont.new()
			_plain.font_names = PackedStringArray(["Avenir Next Condensed", "Arial Narrow", "Roboto Condensed", "sans-serif"])
			_plain.font_weight = 600
		return _plain
	return keep("res://assets/fonts/Jersey15.ttf")


static func gothic() -> Font:
	return keep("res://assets/fonts/Jacquard24.ttf")


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_theme.default_font = font()
	_theme.default_font_size = 24
	var clear := StyleBoxFlat.new()
	clear.bg_color = Color.TRANSPARENT
	clear.set_content_margin_all(6)
	clear.content_margin_left = 14
	clear.content_margin_right = 14
	var lit := clear.duplicate() as StyleBoxFlat
	lit.bg_color = Color.WHITE
	var off := clear.duplicate() as StyleBoxFlat
	for kind: String in ["Button", "CheckBox"]:
		_theme.set_stylebox("normal", kind, clear)
		_theme.set_stylebox("hover", kind, lit)
		_theme.set_stylebox("pressed", kind, lit)
		_theme.set_stylebox("focus", kind, StyleBoxEmpty.new())
		_theme.set_stylebox("hover_pressed", kind, lit)
		_theme.set_stylebox("disabled", kind, off)
		_theme.set_color("font_color", kind, WHITE)
		_theme.set_color("font_focus_color", kind, WHITE)
		_theme.set_color("font_hover_color", kind, Color.BLACK)
		_theme.set_color("font_pressed_color", kind, Color.BLACK)
		_theme.set_color("font_hover_pressed_color", kind, Color.BLACK)
		_theme.set_color("font_disabled_color", kind, Color("5b586a"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("17151f")
	box.set_content_margin_all(8)
	_theme.set_stylebox("normal", "LineEdit", box)
	_theme.set_stylebox("focus", "LineEdit", box)
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color("2b2838")
	rail.content_margin_top = 5
	rail.content_margin_bottom = 5
	var filled := rail.duplicate() as StyleBoxFlat
	filled.bg_color = Color.WHITE
	_theme.set_stylebox("slider", "HSlider", rail)
	_theme.set_stylebox("grabber_area", "HSlider", filled)
	_theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var knob := Image.create(14, 34, false, Image.FORMAT_RGBA8)
	knob.fill(Color.WHITE)
	knob.fill_rect(Rect2i(5, 9, 4, 16), Color.BLACK)
	for state: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_theme.set_icon(state, "HSlider", ImageTexture.create_from_image(knob))
	return _theme


static func label(text: String, size: int = 24, colour: Color = WHITE, fancy: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	if fancy:
		l.add_theme_font_override("font", gothic())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrapped(text: String, width: float, size: int = 24, colour: Color = WHITE) -> Label:
	var l := label(text, size, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(text: String, action: Callable, size: int = 28) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func() -> void:
		Sound.play("click")
		action.call())
	b.mouse_entered.connect(func() -> void:
		if not b.disabled: Sound.play("hover"))
	b.focus_mode = Control.FOCUS_NONE
	return b


## Less air above and below a button's words, for long lists.
static func tighten(b: Button, air: int) -> Button:
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var box := theme().get_stylebox(state, "Button").duplicate() as StyleBoxFlat
		box.content_margin_top = air
		box.content_margin_bottom = air
		b.add_theme_stylebox_override(state, box)
	return b


## A menu line that also works with the arrow keys and Enter.
static func menu_button(text: String, action: Callable, size: int = 40) -> Button:
	var b := button(text, action, size)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if Touch.on:
		return b
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color.WHITE
	lit.set_content_margin_all(6)
	lit.content_margin_left = 14
	lit.content_margin_right = 14
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("focus", lit)
	b.add_theme_color_override("font_focus_color", Color.BLACK)
	b.mouse_entered.connect(b.grab_focus)
	return b


## A solid black button for use over the 3D view.
static func solid_button(text: String, action: Callable, size: int = 28) -> Button:
	var b := button(text, action, size)
	var solid := StyleBoxFlat.new()
	solid.bg_color = Color.BLACK
	solid.set_content_margin_all(10)
	solid.content_margin_left = 18
	solid.content_margin_right = 18
	b.add_theme_stylebox_override("normal", solid)
	b.add_theme_stylebox_override("disabled", solid)
	return b


static func centre_text(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func gap(width: float, height: float = 0.0) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(width, height)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


static var _shadows: Dictionary[String, Texture2D] = {}

## The shape of something nobody has met yet.
static func silhouette(of: Texture2D, part: Rect2i = Rect2i()) -> Texture2D:
	if part.size == Vector2i.ZERO:
		part = Rect2i(Vector2i.ZERO, of.get_size())
	var id := "%s %s" % [of.resource_path, part]
	if not _shadows.has(id):
		var mask := of.get_image()
		if mask.is_compressed():
			mask.decompress()
		mask.convert(Image.FORMAT_RGBA8)
		var flat := Image.create(mask.get_width(), mask.get_height(), false, Image.FORMAT_RGBA8)
		flat.fill(Color("3b3652"))
		var out := Image.create(part.size.x, part.size.y, false, Image.FORMAT_RGBA8)
		out.blit_rect_mask(flat, mask, part, Vector2i.ZERO)
		_shadows[id] = ImageTexture.create_from_image(out)
	return _shadows[id]


## Lines a row of buttons up with the text above it.
static func flush(row_of: Control, by: int = -14) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", by)
	m.add_child(row_of)
	return m


static func icon(id: StringName) -> Texture2D:
	return keep("res://assets/icons/%s.png" % id)


static func picture(id: StringName, scale: float = 2.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = t.texture.get_size() * scale
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## An icon with its number, close enough together to read as one thing.
static func stat(id: StringName, value: String, size: int = 27, scale: float = 1.0) -> HBoxContainer:
	var pair := row(roundi(4 * scale))
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.add_child(picture(id, scale))
	pair.add_child(label(value, size))
	return pair


static func column(gap: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v


static func row(gap: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h


static func backdrop(colour: Color = Color.BLACK) -> ColorRect:
	var r := ColorRect.new()
	r.color = colour
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


## The scene runs out into the dark from `from` down, where the words are.
static func shade(from: float) -> TextureRect:
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.set_color(0, Color(0, 0, 0, 0))
	ramp.gradient.set_color(1, Color.BLACK)
	ramp.gradient.add_point(0.34, Color.BLACK)
	ramp.fill_to = Vector2(0, 1)
	var fade := TextureRect.new()
	fade.texture = ramp
	fade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.anchor_top = from
	fade.anchor_right = 1.0
	fade.anchor_bottom = 1.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return fade


## Centres `content` over the whole screen.
static func centred(content: Control) -> Fit:
	var c := Fit.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(content)
	return c


## Draws text with a hard black outline so it reads over the 3D view.
static func draw_text(on: CanvasItem, at: Vector2, text: String, size: int, colour: Color, centre: bool = false, face: Font = null) -> void:
	var f := face if face else font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2(w / 2 if centre else 0.0, 0)
	on.draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0, 0, 0, colour.a))
	on.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


## Health as small blocks. Returns the width used.
static func draw_health(on: CanvasItem, at: Vector2, hp: int, most: int, block: Vector2, full: Color) -> float:
	var step := block.x + 2
	if most > 16:
		var width := 16 * step
		on.draw_rect(Rect2(at - Vector2(2, 2), Vector2(width + 2, block.y + 4)), Color.BLACK)
		on.draw_rect(Rect2(at, Vector2(width - 2, block.y)), Color("3a2530"))
		on.draw_rect(Rect2(at, Vector2((width - 2) * hp / most, block.y)), full)
		return width
	on.draw_rect(Rect2(at - Vector2(2, 2), Vector2(most * step + 2, block.y + 4)), Color.BLACK)
	for i in most:
		on.draw_rect(Rect2(at + Vector2(i * step, 0), block), full if i < hp else Color("3a2530"))
	return most * step
