class_name Overhead
extends Control
## Drawn over the 3D view: health above figures, damage numbers and hover hints.

class Floater:
	var at: Vector3
	var text: String
	var colour: Color
	var size: int
	var age := 0.0
	var icon: StringName = &""

class Speech:
	var unit: Unit
	var text: String
	var left: float

var world: World
var hovered: Unit
var show_health := true
var _floaters: Array[Floater] = []
var _speech: Speech


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(at: Vector3, text: String, colour: Color, size_px: int = 34, icon: StringName = &"") -> void:
	var f := Floater.new()
	f.at = at
	f.text = text
	f.colour = colour
	f.size = size_px
	f.icon = icon
	# Stack messages that appear in the same place at the same time.
	for other in _floaters:
		if other.age < 0.45 and other.at.distance_to(at) < 0.5:
			f.at.y += 0.42
	_floaters.append(f)


## A hero says something. Only one speaks at a time.
func bark(u: Unit, text: String) -> void:
	if text == "" or (_speech and _speech.left > 0.6):
		return
	_speech = Speech.new()
	_speech.unit = u
	_speech.text = text
	_speech.left = 1.5 + text.length() * 0.035


func _process(delta: float) -> void:
	if _speech:
		_speech.left -= delta
		if _speech.left <= 0:
			_speech = null
	for f in _floaters:
		f.age += delta
	_floaters = _floaters.filter(func(f: Floater) -> bool: return f.age < 1.3)
	queue_redraw()


func _draw() -> void:
	if world == null or world.board == null:
		return
	var camera := world.rig.camera
	if show_health:
		# Back to front, so the nearest bar wins where two meet.
		var units := world.board.units.values()
		units.sort_custom(func(a: Unit, b: Unit) -> bool: return a.pos.y < b.pos.y)
		for u: Unit in units:
			var v := world.view_of(u)
			if v and v.visible and not v.gone and (u.is_hero or u.awake):
				_draw_bar(u, camera.unproject_position(v.global_position + camera.global_basis.y * v.height).round())
	_draw_speech(camera)
	for f in _floaters:
		var p := camera.unproject_position(f.at + Vector3(0, minf(f.age * 1.4, 0.6), 0))
		var fade := clampf((1.3 - f.age) * 3.0, 0.0, 1.0)
		var pop := 1.0 + maxf(0.0, 0.16 - f.age) * 3.0
		if f.icon != &"":
			var w := Ui.font().get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size).x
			draw_texture_rect(Ui.icon(f.icon), Rect2(p.x - w / 2 - 40, p.y - 30, 36, 36), false, Color(1, 1, 1, fade))
		Ui.draw_text(self, p, f.text, int(f.size * pop), Color(f.colour, fade), true)


## Health, and whatever is wrong with them. A healthy hero's bar only shows when it matters:
## the numbers are already down the side.
func _draw_bar(u: Unit, p: Vector2) -> void:
	var most := u.max_hp()
	var block := Vector2(8, 6) if most <= 10 else Vector2(5, 6)
	var width := mini(most, 16) * (block.x + 2) - 2
	var left := roundf(p.x - width / 2.0)
	if not u.is_hero or u.hp < most or u == hovered:
		Ui.draw_health(self, Vector2(left, p.y - 4), u.hp, most, block, Ui.GREEN if u.is_hero else Ui.RED)
	var marks: Array[StringName] = []
	for id: StringName in u.status:
		if u.status[id] > 0 and Hud.STATUS.has(id):
			marks.append(id)
	if u.carries_key and u.awake:
		marks.append(&"key")
	if u.affix != &"":
		marks.append(&"warning")
	var x := roundf(p.x - marks.size() * 13 + 1)
	for id in marks:
		draw_texture_rect(Ui.icon(id), Rect2(x, p.y - 32, 24, 24), false)
		x += 26


func _draw_speech(camera: Camera3D) -> void:
	if _speech == null or not _speech.unit.alive:
		return
	var v := world.view_of(_speech.unit)
	if v == null:
		return
	var p := camera.unproject_position(v.global_position + camera.global_basis.y * (v.height + 0.45))
	var f := Ui.font()
	var wide := f.get_string_size(_speech.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var fade := clampf(_speech.left * 4.0, 0.0, 1.0)
	var box := Rect2(p.x - wide / 2 - 12, p.y - 38, wide + 24, 36)
	box.position.x = clampf(box.position.x, 8, size.x - box.size.x - 8)
	draw_rect(box, Color(1, 1, 1, fade))
	draw_colored_polygon([Vector2(p.x - 8, box.end.y), Vector2(p.x + 8, box.end.y), Vector2(p.x, box.end.y + 11)], Color(1, 1, 1, fade))
	draw_string(f, Vector2(box.position.x + 12, box.end.y - 10), _speech.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0, 0, 0, fade))
