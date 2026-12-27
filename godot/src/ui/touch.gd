class_name Touch
extends Node
## Fingers. Turns a tap into a click, so every screen works without knowing about phones, and
## passes drags and pinches on to whatever can use them.
##
## The click happens when the finger comes up, and only if it stayed put. That way a list can be
## dragged by the buttons in it. `--touch` turns all of this on for a computer.

signal dragged(by: Vector2)  ## One or two fingers moving over the 3D view.
signal pinched(factor: float)  ## Two fingers. Above 1 is spreading them.
signal held(at: Vector2)  ## A finger resting on the 3D view.

enum Mode {NONE, DOWN, DIRECT, SCROLL, PAN, PINCH, SPENT}

const SLACK := 14.0  ## How far a finger can wander and still count as a tap.
const HOLD := 0.45
const AWAY := Vector2(-9999, -9999)
## Units to one dp, Android's 1/160 of an inch. This makes the smallest buttons 7 mm.
const PER_DP := 1.37

static var on: bool = OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
static var me: Touch
static var _edges := Vector2.ZERO
static var _edges_from := -99999

var down := false  ## A finger is on the screen.
var _queue: Array[InputEvent] = []
var _fingers: Dictionary[int, Vector2] = {}
var _mode := Mode.NONE
var _from := Vector2.ZERO
var _since := 0
var _over: Control
var _list: Fit


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(on)
	set_process_input(on)
	if on:
		Input.emulate_mouse_from_touch = false
		get_tree().quit_on_go_back = false
		if OS.has_feature("mobile"):
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)


## How much bigger than on a computer everything has to be, for a window of this many pixels.
static func grow(pixels: Vector2, wanted: float = 1.0) -> float:
	if not on:
		return wanted
	var step := minf(pixels.x / 1600.0, pixels.y / 900.0)
	var dpi := float(DisplayServer.screen_get_dpi()) if OS.has_feature("mobile") else 420.0 * pixels.y / 1080.0
	var by := maxf(1.0, dpi / 160.0 / PER_DP / step) * wanted
	# The screens need at least this much room.
	return maxf(0.5, minf(by, minf(pixels.x / step / 940.0, pixels.y / step / 500.0)))


## Space to leave free on the left and right for cameras and round corners.
static func edges(view: Viewport) -> Vector2:
	if not on:
		return Vector2.ZERO
	if not OS.has_feature("mobile"):
		return Vector2(40, 12)
	if Time.get_ticks_msec() - _edges_from > 1000:
		_edges_from = Time.get_ticks_msec()
		var window := DisplayServer.window_get_size()
		var safe := DisplayServer.get_display_safe_area()
		var unit := view.get_visible_rect().size.x / maxf(window.x, 1.0)
		var left := safe.position.x * unit
		var right := (window.x - safe.end.x) * unit
		_edges = Vector2(clampf(left, 10, 90), clampf(right, 10, 90))
	return _edges


## How much of the bottom of the screen the phone's own keyboard covers.
static func keyboard(view: Viewport) -> float:
	if not OS.has_feature("mobile"):
		return 0.0
	return DisplayServer.virtual_keyboard_get_height() * view.get_visible_rect().size.y / maxf(DisplayServer.window_get_size().y, 1.0)


func _notification(what: int) -> void:
	# The back button does what Esc does.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and on:
		for pressed: bool in [true, false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.pressed = pressed
			Input.parse_input_event(key)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_queue.clear()
		_fingers.clear()
		_mode = Mode.NONE
		down = false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_queue.append(event)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var todo := _queue
	_queue = []
	for event in todo:
		var touch := event as InputEventScreenTouch
		if touch == null:
			_drag(event as InputEventScreenDrag)
		elif touch.pressed:
			_press(touch)
		else:
			_release(touch)
	down = not _fingers.is_empty()
	if _mode == Mode.DOWN and _over == null and Time.get_ticks_msec() - _since > HOLD * 1000:
		_mode = Mode.SPENT
		held.emit(_from)


func _press(touch: InputEventScreenTouch) -> void:
	_fingers[touch.index] = touch.position
	if _fingers.size() == 1:
		_mode = Mode.DOWN
		_from = touch.position
		_since = Time.get_ticks_msec()
		_point(_from)
		_over = get_viewport().gui_get_hovered_control()
		_list = _list_around(_over)
		if _list:
			_list.catch()
		if _over is Slider or _over is LineEdit:
			_mode = Mode.DIRECT
			_button(_from, true)
	elif _fingers.size() == 2 and _over == null and _mode in [Mode.DOWN, Mode.PAN, Mode.SPENT]:
		_mode = Mode.PINCH


func _drag(drag: InputEventScreenDrag) -> void:
	if not _fingers.has(drag.index):
		return
	var by := drag.position - _fingers[drag.index]
	if _mode == Mode.PINCH and _fingers.size() == 2:
		var before := _spread()
		_fingers[drag.index] = drag.position
		if before > 1.0:
			pinched.emit(_spread() / before)
		dragged.emit(by / 2.0)
		return
	_fingers[drag.index] = drag.position
	match _mode:
		Mode.DOWN:
			if drag.position.distance_to(_from) < SLACK:
				return
			if _list:
				_mode = Mode.SCROLL
				_point(AWAY)
				_list.drag(drag.position.y - _from.y)
			elif _over == null:
				_mode = Mode.PAN
				dragged.emit(drag.position - _from)
			elif not is_instance_valid(_over) or not _over.get_global_rect().grow(SLACK).has_point(drag.position):
				_mode = Mode.SPENT
				_point(AWAY)
		Mode.DIRECT:
			_point(drag.position, true)
		Mode.SCROLL:
			if is_instance_valid(_list):
				_list.drag(by.y)
		Mode.PAN:
			dragged.emit(by)


func _release(touch: InputEventScreenTouch) -> void:
	if not _fingers.erase(touch.index):
		return
	match _mode:
		Mode.DOWN:
			_mode = Mode.SPENT
			if not touch.canceled:
				_button(_from, true)
				_button(_from, false)
			_point(AWAY)
		Mode.DIRECT:
			_mode = Mode.SPENT
			_button(touch.position, false)
			_point(AWAY)
		Mode.SCROLL:
			_mode = Mode.SPENT
			if is_instance_valid(_list):
				_list.let_go()
		Mode.PAN, Mode.PINCH:
			# The finger that is left doesn't get to do anything.
			_mode = Mode.SPENT
	if _fingers.is_empty():
		_mode = Mode.NONE
		_over = null
		_list = null


func _spread() -> float:
	var at := _fingers.values()
	return (at[0] as Vector2).distance_to(at[1])


func _point(at: Vector2, pressed: bool = false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	move.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(move, true)


func _button(at: Vector2, pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	click.pressed = pressed
	click.position = at
	click.global_position = at
	get_viewport().push_input(click, true)


## The list that `c` is in or behind, if there is more of it than fits.
static func _list_around(c: Control) -> Fit:
	var n: Node = c
	while n is Control:
		if n is Fit and (n as Fit).scrolls():
			return n
		for child in n.get_children():
			if child is Fit and (child as Fit).scrolls():
				return child
		n = n.get_parent()
	return null
