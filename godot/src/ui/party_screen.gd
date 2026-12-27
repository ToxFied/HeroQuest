class_name PartyScreen
extends Control
## Pick who goes in, how mean Zargon is and which extra rules apply.

signal chosen(run: Run)
signal back

static var _last: Array[StringName] = [&"barbarian", &"dwarf", &"elf", &"wizard"]
static var _last_seconds: Array[StringName] = []
static var _last_level := 0
static var _last_grudge := 0

var _party: Array[StringName] = _last.duplicate()
var _seconds: Array[StringName] = _last_seconds.duplicate()  ## Who wears their second kit.
var _curses: Array[StringName] = []
var _grudge := mini(_last_grudge, Profile.grudge_limit())
var _stage := PartyStage.new()
var _spots: Dictionary[StringName, Control] = {}
var _names: Dictionary[StringName, Label] = {}
var _shown: StringName
var _was: StringName  ## Who was tapped last.
var _panel := Ui.column(18)
var _about := Ui.column(8)
var _moves := Ui.column(10)
var _level: Choice
var _grudge_words := Ui.label("", 27)
var _note := Ui.wrapped("", 500 if not Touch.on else 910, 22)
var _score := Ui.label("", 27, Ui.GOLD)
var _seed := LineEdit.new()
var _start: Button
var _head := Ui.label("", 86 if not Touch.on else 64, Ui.WHITE, true)
var _who: Array[Control] = []  ## The two halves of the panel. A phone shows one at a time.
var _how: Control
var _swap: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	add_child(_stage)
	_party = _party.filter(func(k: StringName) -> bool: return Profile.unlocked(k))
	_seconds = _seconds.filter(func(k: StringName) -> bool: return Profile.has_kit(k))
	add_child(Ui.shade(0.5 if not Touch.on else 0.38))
	_head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(Ui.centre_text(_head))
	_head.visible = not Touch.on
	for kind in Defs.HERO_ORDER:
		_hero(kind)

	add_child(_panel)
	var line := Ui.row(50)
	_panel.add_child(line)
	_about.custom_minimum_size = Vector2(390, 236)
	line.add_child(_about)
	_moves.custom_minimum_size.x = 470
	line.add_child(_moves)
	_how = _rules()
	line.add_child(_how)
	_who = [_about, _moves]

	var foot := Ui.row(18)
	foot.add_child(Ui.button("Back", func() -> void: back.emit(), 40))
	var seeds := foot
	if Touch.on:
		_swap = Ui.button("", func() -> void: _turn_page(not _how.visible), 40)
		foot.add_child(_swap)
		seeds = Ui.row(12)
		_how.add_child(seeds)
	else:
		foot.add_child(Ui.gap(12))
	seeds.add_child(Ui.label("Seed or code", 27))
	_seed.text = str(randi() % 1000000)
	_seed.custom_minimum_size.x = 220
	_seed.max_length = 400
	_seed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seed.text_changed.connect(_read_code)
	seeds.add_child(_seed)
	if Touch.on:
		seeds.add_child(Ui.button("Paste", func() -> void:
			_seed.text = DisplayServer.clipboard_get().strip_edges().left(400)
			_read_code(_seed.text), 27))
	var rest := Ui.gap(0)
	rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(rest)
	foot.add_child(_score)
	_start = Ui.button("Enter the dungeon", _go, 54)
	_start.add_theme_color_override("font_color", Ui.GOLD)
	foot.add_child(_start)
	_panel.add_child(Ui.flush(foot))
	for kind in Defs.HERO_ORDER:
		if kind in _seconds:
			_wear(kind, true)
		_stage.pick(kind, kind in _party, true)
	_describe(_party[0])
	_refresh()
	if Touch.on:
		_turn_page(false)


func _turn_page(rules: bool) -> void:
	_how.visible = rules
	for half in _who:
		half.visible = not rules
	_swap.text = "Heroes" if rules else "Rules"


func _process(_delta: float) -> void:
	for kind in _spots:
		var box := _stage.frame(kind)
		_spots[kind].position = box.position
		_spots[kind].size = box.size + Vector2(0, 50)
		_names[kind].position = Vector2(box.position.x, box.end.y + (16 if not Touch.on else 4)).round()
		_names[kind].size.x = box.size.x
	_panel.size = _panel.get_combined_minimum_size()
	var by := Fit.scale_for(_panel.size, size * (Vector2(0.94, 0.41) if not Touch.on else Vector2(0.92, 0.52)))
	_panel.scale = Vector2.ONE * by
	_panel.position = Vector2((size.x - _panel.size.x * by) / 2, size.y - _panel.size.y * by - (18 if not Touch.on else 6) - Touch.keyboard(get_viewport())).round()


func _hero(kind: StringName) -> void:
	var d := Defs.heroes[kind]
	var open := Profile.unlocked(kind)
	var spot := Control.new()
	spot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	spot.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			# The first tap reads about them, the next one picks them.
			if not Touch.on or _was == kind:
				_toggle(kind)
			_was = kind)
	spot.mouse_entered.connect(func() -> void:
		Sound.play("hover")
		_describe(kind))
	add_child(spot)
	_spots[kind] = spot
	var title := Hud._outlined(Ui.centre_text(Ui.label(d.title if open else str(Profile.LOCKED[kind][1]), 27, d.color if open else Ui.WHITE)))
	if Touch.on and not open:
		title.add_theme_font_size_override("font_size", 20)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_names[kind] = title
	add_child(title)


# --- Who ------------------------------------------------------------------------------

func _page(kind: StringName) -> Defs.HeroDef:
	return Defs.kits[kind] if kind in _seconds else Defs.heroes[kind]


func _wear(kind: StringName, second: bool, show_off: bool = false) -> void:
	_seconds.erase(kind)
	if second:
		_seconds.append(kind)
	_stage.wear(kind, second, show_off)
	_names[kind].text = _page(kind).title
	_names[kind].add_theme_color_override("font_color", _page(kind).color)


func _describe(kind: StringName) -> void:
	if kind == _shown:
		return
	_shown = kind
	_stage.point_at(kind)
	_tell()


func _tell() -> void:
	var kind := _shown
	for box: Control in [_about, _moves]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var d := _page(kind)
	if not Profile.unlocked(kind):
		_about.add_child(Ui.label("Locked", 54, Ui.DIM))
		_about.add_child(Ui.wrapped("%s to unlock the %s." % [Profile.LOCKED[kind][1], d.title] if kind != &"kevin" else "Beat Zargon to unlock Kevin. He works here.", 390, 27))
		return
	var kit := Defs.kits[kind]
	if Profile.has_kit(kind):
		var wardrobe := Choice.make([Defs.heroes[kind].title, kit.title], int(kind in _seconds), 40)
		wardrobe.picked.connect(func(i: int) -> void:
			if (i == 1) == (kind in _seconds):
				return
			_wear(kind, i == 1, true)
			Sound.play("cloth")
			_tell.call_deferred())
		_about.add_child(Ui.flush(wardrobe))
	else:
		_about.add_child(Ui.label(d.title, 54, d.color))
	var stats := Ui.row(22)
	for pair: Array in [[&"heart", d.hp], [&"attack", d.atk], [&"defence", d.def], [&"move", d.move]]:
		stats.add_child(Ui.stat(pair[0], str(pair[1]), 40))
	_about.add_child(stats)
	_about.add_child(Ui.gap(0, 4))
	_about.add_child(Ui.wrapped(d.reach_text, 390, 27))
	_about.add_child(Ui.wrapped(d.trait_text, 390, 27))
	if not Profile.has_kit(kind):
		_about.add_child(Ui.label("%s after %d more kills" % [kit.title, Defs.KIT_KILLS - Profile.kills_by(kind)], 27, Ui.DIM))
	_moves.add_child(Ui.gap(0, 2))
	for id in d.abilities:
		var line := Ui.row(14)
		var icon := Ui.picture(id, 2.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(icon)
		var words := Ui.column(0)
		words.add_child(Ui.label(Defs.abilities[id].title, 27, Ui.GOLD))
		words.add_child(Ui.wrapped(Defs.abilities[id].text, 400, 22))
		line.add_child(words)
		_moves.add_child(line)


func _toggle(kind: StringName) -> void:
	if not Profile.unlocked(kind):
		Sound.play("deny")
		return
	if kind in _party:
		_party.erase(kind)
		Sound.play("click", 0.8)
	elif _party.size() >= Defs.MAX_PARTY:
		Sound.play("deny")
		return
	else:
		_party.append(kind)
		Sound.play("select")
	_stage.pick(kind, kind in _party)
	_refresh()


# --- How mean -------------------------------------------------------------------------

func _rules() -> Control:
	var rules := Ui.column(2)
	rules.custom_minimum_size.x = 500 if not Touch.on else 910
	_level = Choice.make(["Easy", "Medium", "Impossible"], _last_level, 40)
	_level.picked.connect(func(_i: int) -> void:
		_refresh()
		_note.text = Defs.DIFFICULTY_NOTES[_level.at + 1])
	rules.add_child(Ui.flush(_level))
	if Profile.grudge_limit() > 0:
		var line := Ui.row(0)
		line.add_child(_step("-", -1))
		_grudge_words.custom_minimum_size.x = 110
		line.add_child(Ui.centre_text(_grudge_words))
		line.add_child(_step("+", 1))
		rules.add_child(Ui.flush(line))
	var grid := GridContainer.new()
	grid.columns = 3 if not Touch.on else 5
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	for id: StringName in Run.mutator_defs:
		grid.add_child(_rule(id))
	rules.add_child(Ui.flush(grid))
	rules.add_child(Ui.gap(0, 2))
	_note.text = Defs.DIFFICULTY_NOTES[_level.at + 1]
	_note.custom_minimum_size.y = 48 if not Touch.on else 26
	rules.add_child(_note)
	return rules


func _step(sign_of: String, by: int) -> Button:
	var b := Ui.tighten(Ui.button(sign_of, func() -> void:
		_grudge = clampi(_grudge + by, 0, Profile.grudge_limit())
		_note.text = _grudge_note()
		_refresh(), 27), 1 if not Touch.on else 8)
	b.mouse_entered.connect(func() -> void: _note.text = _grudge_note())
	return b


func _grudge_note() -> String:
	if _grudge == 0:
		return "Zargon holds no grudge. Turn it up and he will."
	var g := Run.GRUDGES[_grudge - 1]
	return "%s. %s%s" % [g[0], g[1], " Plus everything before it." if _grudge > 1 else ""]


func _rule(id: StringName) -> Button:
	var m := Run.mutator_defs[id]
	var b := Ui.tighten(Ui.button(m.title, func() -> void: pass, 27), 1 if not Touch.on else 8)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.x = 172
	b.add_theme_color_override("font_color", Ui.DIM)
	b.mouse_entered.connect(func() -> void: _note.text = "%s +%d%% score." % [m.text, roundi(m.bonus * 100)])
	b.pressed.connect(func() -> void:
		var on := id not in _curses
		if on:
			_curses.append(id)
		else:
			_curses.erase(id)
		b.add_theme_color_override("font_color", Ui.RED if on else Ui.DIM)
		_refresh())
	return b


func _refresh() -> void:
	for kind in Defs.HERO_ORDER:
		_names[kind].modulate = Color.WHITE if kind in _party or not Profile.unlocked(kind) else Color(0.6, 0.6, 0.65)
	_head.text = "Pick a party" if _party.is_empty() else ["", "All alone", "Party of two", "Party of three", "Party of four"][_party.size()]
	_grudge_words.text = "Grudge %d" % _grudge
	_grudge_words.add_theme_color_override("font_color", Ui.RED if _grudge > 0 else Ui.DIM)
	var extra := 1.0 + _grudge * 0.1
	for id in _curses:
		extra += Run.mutator_defs[id].bonus
	_score.text = "Score x%s" % String.num((_level.at + 1) * extra, 2)
	_start.disabled = _party.is_empty()


# --- Off we go ------------------------------------------------------------------------

## A friend's code can go where the seed goes.
func _read_code(text: String) -> void:
	var code := Challenge.read(text)
	if code == null:
		return
	_seed.release_focus()
	_seed.text = str(code.seed_value)
	var box := ChallengeBox.new()
	box.offer(code)
	box.taken.connect(func() -> void: chosen.emit(code.start()))
	add_child(box)


func _go() -> void:
	_last = _party.duplicate()
	_last_seconds = _seconds.duplicate()
	_last_level = _level.at
	_last_grudge = _grudge
	var text := _seed.text.strip_edges()
	chosen.emit(Run.start(_party, _level.at + 1, int(text) if text.is_valid_int() else hash(text), _curses, _grudge, _seconds))


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		back.emit()
	elif key.keycode == KEY_ENTER and not _start.disabled:
		_go()
	elif key.keycode >= KEY_1 and key.keycode <= KEY_7:
		_describe(Defs.HERO_ORDER[key.keycode - KEY_1])
		_toggle(Defs.HERO_ORDER[key.keycode - KEY_1])
