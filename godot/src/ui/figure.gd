class_name Figure
extends Control
## An animated pixel-art character for menus.

var kind: StringName
var zoom := 5.0
var dimmed := false
var fallen := false
var acting := false
var silhouette := false
var _clock := randf() * 3.0
var _frame := -1


static func make(p_kind: StringName, p_zoom: float = 5.0) -> Figure:
	var f := Figure.new()
	f.kind = p_kind
	f.zoom = p_zoom
	f.custom_minimum_size = Vector2(44, 50) * p_zoom
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _process(delta: float) -> void:
	_clock += delta
	var next := UnitView.DOWN if fallen else (UnitView.ATTACK + int(_clock * 8.0) % 5 if acting else int(_clock * 4.5) % 4)
	if next != _frame:
		_frame = next
		queue_redraw()


func _draw() -> void:
	if silhouette:
		draw_figure(self, kind, 0, Vector2(size.x / 2, size.y), zoom, Color.WHITE, true)
	else:
		draw_figure(self, kind, _frame, Vector2(size.x / 2, size.y), zoom, Color(0.3, 0.28, 0.36) if fallen else Color(0.55, 0.53, 0.62) if dimmed else Color.WHITE)


## Draws one frame with its feet at `feet`.
static func draw_figure(on: CanvasItem, p_kind: StringName, frame: int, feet: Vector2, p_zoom: float, tint: Color = Color.WHITE, unknown: bool = false) -> void:
	var sheet: Texture2D = Ui.keep("res://assets/sprites/%s.png" % p_kind)
	var w := sheet.get_width() / float(UnitView.FRAMES)
	var h := float(sheet.get_height())
	var ground := UnitView.ground_row(h > 70) + 1.0
	var box := Rect2(feet - Vector2(w / 2, ground) * p_zoom, Vector2(w, h) * p_zoom)
	var from := Rect2(w * maxi(frame, 0), 0, w, h)
	if unknown:
		on.draw_texture_rect(Ui.silhouette(sheet, Rect2i(from)), box, false)
	else:
		on.draw_texture_rect_region(sheet, box, from, tint)


## The same, but with the drawn part of the frame in the middle of `box`, as large as fits.
static func draw_centred(on: CanvasItem, p_kind: StringName, frame: int, box: Rect2, most: float) -> void:
	var sheet: Texture2D = Ui.keep("res://assets/sprites/%s.png" % p_kind)
	var w := sheet.get_width() / UnitView.FRAMES
	var used := sheet.get_image().get_region(Rect2i(w * frame, 0, w, sheet.get_height())).get_used_rect()
	var k := clampf(floorf(minf(box.size.x / used.size.x, box.size.y / used.size.y)), 1.0, most)
	var to := Vector2(box.get_center().x - used.size.x * k / 2, box.end.y - used.size.y * k).round()
	on.draw_texture_rect_region(sheet, Rect2(to, used.size * k), Rect2(Vector2(w * frame + used.position.x, used.position.y), used.size))


static var _heads: Dictionary[StringName, Rect2i] = {}

## Where a character is on its first frame.
static func _body(kind_of: StringName, sheet: Texture2D) -> Rect2i:
	if not _heads.has(kind_of):
		_heads[kind_of] = sheet.get_image().get_region(Rect2i(0, 0, sheet.get_width() / UnitView.FRAMES, sheet.get_height())).get_used_rect()
	return _heads[kind_of]


## Draws just the head and shoulders inside `box`, at a whole number of screen pixels
## per pixel so nothing looks squashed.
static func draw_bust(on: CanvasItem, p_kind: StringName, box: Rect2, tint: Color = Color.WHITE, unknown: bool = false) -> void:
	var sheet: Texture2D = Ui.keep("res://assets/sprites/%s.png" % p_kind)
	var used := _body(p_kind, sheet)
	var w := sheet.get_width() / UnitView.FRAMES
	var wanted := clampi(used.size.y, 20, 44 if used.size.y > 45 else (32 if used.size.y > 36 else 27))
	var k := maxf(1.0, roundf(box.size.x / wanted))
	var side := box.size.x / k
	# Tall hats hang on to the top edge; everyone else gets a little air.
	var from := Rect2(clampf(roundf(w / 2.0 - side / 2.0), 0, maxf(0, w - side)), maxf(0, used.position.y - 1), side, minf(side, sheet.get_height() - used.position.y + 1))
	var to := Rect2(box.position, from.size * k)
	if used.size.y + 1 < side:
		to.position.y = box.end.y - (used.size.y + 1) * k
		from.size.y = used.size.y + 1
		to.size.y = from.size.y * k
	if unknown:
		on.draw_texture_rect(Ui.silhouette(sheet, Rect2i(from)), to, false)
		return
	on.draw_texture_rect_region(sheet, to, from, tint)
