class_name SettingsPanel
extends Overlay
## Five tabs. Everything applies at once.

const TABS: Array[String] = ["Sound", "Display", "Game", "Controls", "Accessibility"]

static var _tab := 0

var _rows := Ui.column(6)
var _binding: StringName = &""
var _bind_button: Button


func _ready() -> void:
	if not Touch.on:
		body.add_child(Ui.label("Settings", 86, Ui.WHITE, true))
	var page := Ui.row(60)
	page.custom_minimum_size = Vector2(1360, 600) if not Touch.on else Vector2(1290, 420)
	body.add_child(page)
	# A phone has no keys to change.
	var names := TABS.filter(func(t: String) -> bool: return t != "Controls" or not Touch.on)
	var tabs := Choice.make(names, maxi(0, names.find(TABS[_tab])), 40, true)
	tabs.custom_minimum_size.x = 280
	tabs.picked.connect(func(i: int) -> void:
		_tab = TABS.find(names[i])
		_fill())
	page.add_child(Ui.flush(tabs))
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(_rows)
	var foot := Ui.row(20)
	foot.add_child(Ui.button("Done", close, 40))
	foot.add_child(Ui.button("Reset this tab", _reset, 40))
	body.add_child(Ui.flush(foot))
	_fill()


func close() -> void:
	Settings.save()
	super()


func _reset() -> void:
	match _tab:
		0: Settings.reset("sound")
		1: Settings.reset("display")
		2: Settings.reset("play")
		3: Settings.reset_keys()
		4: Settings.reset("access")
	_fill()


func _fill() -> void:
	_binding = &""
	for c in _rows.get_children():
		c.queue_free()
	match _tab:
		0:
			_slider("Everything", "master", 0, 1)
			_slider("Music", "music", 0, 1)
			_slider("Effects", "effects", 0, 1, func() -> void: Sound.play("hit0"))
			_slider("Zargon", "voice", 0, 1, func() -> void: Sound.speak("Oh good. Customers.", &"smug"))
			if not Touch.on:
				_switch("Mute in the background", "mute_unfocused")
		1:
			if not Touch.on:
				_choice("Window", "window", ["Windowed", "Borderless", "Fullscreen"])
			_choice("Quality", "quality", ["Low", "Medium", "High"])
			_choice("Frame limit", "frame_cap", ["None", "30", "60", "120"])
			if not Touch.on:
				_switch("Vertical sync", "vsync")
			_switch("Background blur", "blur")
			_slider("Brightness", "brightness", 0.7, 1.4)
		2:
			_choice("Animation speed", "speed", ["Normal", "Fast", "Faster"])
			_switch("End the turn when everyone is done", "auto_end")
			_switch("Ask before wasting actions", "confirm_end")
			_switch("Camera follows the action", "follow")
			_switch("Show hit chances", "odds")
			_switch("Heroes talk", "barks")
			_action("Tips for beginners", "Show them again", func(b: Button) -> void:
				Profile.forget_hints()
				b.text = "They'll be back"
				b.disabled = true)
		3:
			_keys()
		4:
			_choice("Text size", "text_size", ["Small", "Normal", "Large", "Huge"])
			_choice("Health colours", "colours", ["Green and red", "Blue and orange"])
			_switch("Fewer flashes", "calm")
			_slider("Screen shake", "shake", 0, 1)
			_switch("Plain font", "plain_font")


func _line(title: String) -> HBoxContainer:
	var line := Ui.row(16)
	line.custom_minimum_size.y = 58 if not Touch.on else 66
	var l := Ui.label(title, 40)
	l.custom_minimum_size.x = 580
	line.add_child(l)
	_rows.add_child(line)
	return line


func _slider(title: String, field: String, low: float, high: float, after: Callable = Callable()) -> void:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = Settings.get(field)
	s.custom_minimum_size = Vector2(300, 40)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	var number := Ui.label("%d%%" % roundi(s.value * 100), 40)
	s.value_changed.connect(func(v: float) -> void:
		Settings.set(field, v)
		number.text = "%d%%" % roundi(v * 100)
		Settings.changed.emit()
		if after.is_valid():
			after.call())
	var line := _line(title)
	line.add_child(s)
	line.add_child(number)


func _choice(title: String, field: String, options: Array[String]) -> void:
	var group := Choice.make(options, Settings.get(field), 40)
	group.picked.connect(func(i: int) -> void:
		Settings.set(field, i)
		Settings.apply())
	_line(title).add_child(Ui.flush(group))


func _switch(title: String, field: String) -> void:
	var group := Choice.make(["Off", "On"], int(Settings.get(field)), 40)
	group.picked.connect(func(i: int) -> void:
		Settings.set(field, i == 1)
		Settings.apply())
	_line(title).add_child(Ui.flush(group))


func _action(title: String, words: String, run: Callable) -> void:
	var b := Ui.button(words, func() -> void: pass, 40)
	b.pressed.connect(func() -> void: run.call(b))
	_line(title).add_child(Ui.flush(b))


# --- Key bindings -------------------------------------------------------------------

func _keys() -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 0)
	var ids := Settings.ACTIONS.keys()
	var half := ceili(ids.size() / 2.0)
	for i in half:
		for j: int in [i, i + half]:
			if j >= ids.size():
				continue
			var id: StringName = ids[j]
			var l := Ui.label(Settings.ACTIONS[id][0], 27)
			l.custom_minimum_size.x = 280
			grid.add_child(l)
			var b := Ui.button(Settings.key_name(id), func() -> void: pass, 27)
			b.custom_minimum_size.x = 200
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_color_override("font_color", Ui.GOLD)
			b.pressed.connect(func() -> void:
				_fill_bind_label()
				_binding = id
				_bind_button = b
				b.text = "Press a key")
			grid.add_child(b)
	_rows.add_child(grid)


func _fill_bind_label() -> void:
	if _binding != &"" and is_instance_valid(_bind_button):
		_bind_button.text = Settings.key_name(_binding)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _binding == &"" or key == null or not key.pressed:
		super(event)
		return
	get_viewport().set_input_as_handled()
	if key.keycode == KEY_ESCAPE:
		_fill_bind_label()
		_binding = &""
		return
	Settings.bind(_binding, key.keycode)
	Sound.play("click", 1.2)
	_fill()
