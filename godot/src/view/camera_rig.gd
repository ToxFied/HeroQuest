class_name CameraRig
extends Node3D
## A tilted camera that follows the action, pans, zooms and shakes.

const PITCH := 50.0
const FOV := 32.0

var camera := Camera3D.new()
var focus := Vector3.ZERO
var zoom := 15.0
var bounds := Rect2(0, 0, 20, 20)
var drift := false
var pitch := PITCH
var lowered := 0.0  ## Looks this much lower, as a share of the zoom, to make room for a bar at the bottom.
var covered := 0.0  ## How much of the left is behind a panel, as a share of the height. The middle moves over.
var _sweep: Tween
var _shake := 0.0
var _zoom_now := 15.0
var _lens := CameraAttributesPractical.new()


func _ready() -> void:
	camera.fov = 32
	camera.near = 0.5
	camera.far = 90
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_near_enabled = true
	_lens.dof_blur_amount = 0.055
	Settings.changed.connect(_lens_settings)
	_lens_settings()
	add_child(camera)
	camera.make_current()
	_place()


func _lens_settings() -> void:
	camera.attributes = _lens if Settings.blur and Settings.quality == 2 else null


func jump(to: Vector3) -> void:
	focus = to
	position = to
	_zoom_now = zoom
	_place()


## Follows the action, unless the player turned that off.
func follow(to: Vector3) -> void:
	if Settings.follow:
		look(to)


func look(to: Vector3) -> void:
	focus = Vector3(
		clampf(to.x, bounds.position.x, bounds.end.x), 0,
		clampf(to.z, bounds.position.y, bounds.end.y))


## Starts low and far away, then comes down to `to`.
func sweep(from: Vector3, to: Vector3, far: float, seconds: float) -> void:
	var near := zoom
	look(to)
	var end := focus
	_sweep = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var at := func(t: float) -> void:
		position = from.lerp(end, t)
		_zoom_now = lerpf(far, near, t)
		pitch = lerpf(24.0, PITCH, t)
		_place()
	at.call(0.0)
	_sweep.tween_interval(seconds * 0.35)
	_sweep.tween_method(at, 0.0, 1.0, seconds * 0.65)
	await _sweep.finished
	_sweep = null


func hurry() -> void:
	if _sweep:
		_sweep.set_speed_scale(5.0)


func pan(by: Vector2) -> void:
	look(focus + Vector3(by.x, 0, by.y))


## A finger dragging the table around. It keeps hold of the spot it touched.
func grab(by: Vector2, screen: float) -> void:
	if _sweep:
		return
	var unit := 2.0 * tan(deg_to_rad(FOV / 2.0)) * _zoom_now / screen
	look(focus - Vector3(by.x * unit, 0, by.y * unit / sin(deg_to_rad(pitch))))
	position = focus


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * Settings.shake)


func _process(delta: float) -> void:
	if drift:
		var t := Time.get_ticks_msec() / 1000.0
		focus.x = bounds.get_center().x + sin(t * 0.11) * bounds.size.x * 0.28
		focus.z = bounds.get_center().y + cos(t * 0.083) * bounds.size.y * 0.22
	if _sweep:
		return
	position = position.lerp(focus, 1.0 - exp(-7.0 * delta))
	_zoom_now = lerpf(_zoom_now, zoom, 1.0 - exp(-9.0 * delta))
	_shake = maxf(0.0, _shake - delta * 1.6)
	_place()


func _place() -> void:
	var back := Vector3(0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch)))
	var wobble := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * _shake
	camera.position = back * _zoom_now + wobble
	camera.rotation_degrees = Vector3(-pitch, 0, 0)
	camera.position -= camera.basis.y * lowered * _zoom_now + camera.basis.x * covered * tan(deg_to_rad(FOV / 2.0)) * _zoom_now
	_lens.dof_blur_far_distance = _zoom_now + 5.0
	_lens.dof_blur_far_transition = 7.0
	_lens.dof_blur_near_distance = _zoom_now - 5.5
	_lens.dof_blur_near_transition = 4.0
