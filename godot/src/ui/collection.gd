class_name Collection
extends Overlay
## Everything met, found and earned so far.

const TABS: Array[String] = ["Heroes", "Monsters", "Relics", "Gear", "Achievements", "Runs"]

static var _tab := 0

var _list := Control.new()
var _window := Fit.new()
var _icon_size := Vector2(400, 270)
var _icon := Control.new()
var _title := Ui.wrapped("", 400, 40)
var _stats := Ui.row(18)
var _count := Ui.label("", 40)
var _text := Ui.wrapped("", 400, 24)
var _joke := Ui.wrapped("", 400, 22, Ui.VIOLET)
var _shown: Callable
var _told := false
var _dice: Array[Control] = []


func _ready() -> void:
	body.add_theme_constant_override("separation", 10)
	if not Touch.on:
		body.add_child(Ui.label("Collection", 86, Ui.WHITE, true))
	var tabs := Choice.make(TABS, _tab, 40)
	tabs.picked.connect(func(i: int) -> void:
		_tab = i
		_fill())
	var bar := Ui.row(0)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(tabs)
	bar.add_child(_count)
	body.add_child(Ui.flush(bar))
	var line := Ui.row(40)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(line)
	_list.custom_minimum_size = Vector2(1010, 612)
	if Touch.on:
		# The list moves and the details stay put.
		_window.edge = 0
		_window.pinned = true
		_window.clip_contents = true
		_window.custom_minimum_size = Vector2(1026, 470)
		_window.add_child(_list)
		line.add_child(_window)
		_icon_size = Vector2(400, 160)
	else:
		line.add_child(_list)
	var side := Ui.column(10)
	side.custom_minimum_size.x = 400
	_icon.custom_minimum_size = _icon_size
	_icon.clip_contents = true
	_icon.draw.connect(func() -> void:
		if _tab < 4:
			_icon.draw_rect(Rect2(Vector2.ZERO, _icon.size), Ui.TILE)
		if _shown.is_valid():
			if Touch.on:
				# Everything is drawn for a taller window, so shrink it into this one.
				_icon.draw_set_transform(Vector2(81, 0), 0, Vector2.ONE * (160.0 / 270.0))
			_shown.call())
	side.add_child(_icon)
	side.add_child(_title)
	side.add_child(_stats)
	side.add_child(_text)
	side.add_child(_joke)
	line.add_child(side)
	var done := Ui.button("Done", close, 40)
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(Ui.flush(done))
	_fill()


func _show(title: String, text: String, joke: String, draw_it: Callable, stats: Array[int] = []) -> void:
	for c in _stats.get_children():
		c.queue_free()
	for i in stats.size():
		_stats.add_child(Ui.stat([&"heart", &"attack", &"defence", &"move"][i], str(stats[i])))
	_stats.visible = not stats.is_empty()
	_title.text = title
	_text.text = text
	_joke.text = joke
	_shown = draw_it
	_icon.queue_redraw()


func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	_window.rewind()
	_show("", "", "", Callable())
	_told = false
	_count.text = _tally()
	if _tab == 5:
		_runs()
		return
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_list.add_child(grid)
	match _tab:
		0:
			grid.columns = 7
			for kind in Defs.HERO_ORDER: _hero(grid, kind, Defs.heroes[kind], Profile.unlocked(kind), "%s to unlock." % Profile.LOCKED[kind][1] if Profile.LOCKED.has(kind) else "")
			for kind in Defs.HERO_ORDER: _hero(grid, kind, Defs.kits[kind], Profile.has_kit(kind), "%d more kills with the %s." % [Defs.KIT_KILLS - Profile.kills_by(kind), Defs.heroes[kind].title])
		1:
			grid.columns = 7
			for kind: StringName in Defs.monsters: _monster(grid, kind)
		2:
			grid.columns = 9
			for id: StringName in Relics.all:
				var r := Relics.all[id]
				_item(grid, id, Profile.knows("relics", id), r.title, r.text, r.joke)
		3:
			grid.columns = 9
			for id: StringName in Defs.gear:
				var g := Defs.gear[id]
				_item(grid, id, Profile.knows("gear", id), g.title, g.summary(), g.joke)
		4:
			grid.columns = 12
			grid.add_theme_constant_override("h_separation", 4)
			grid.add_theme_constant_override("v_separation", 4)
			for f in Feats.all: _feat(grid, f)
			var set_row := Ui.row(4)
			set_row.position.y = 612 - 88
			set_row.add_child(Ui.label("Dice", 40))
			set_row.add_child(Ui.gap(14))
			_list.add_child(set_row)
			_dice.clear()
			for i in Feats.DICE.size(): _dice_set(set_row, i)


## How much of this tab has been found.
func _tally() -> String:
	if _tab == 0:
		return "%d/%d" % [Defs.HERO_ORDER.filter(Profile.unlocked).size() + Defs.HERO_ORDER.filter(Profile.has_kit).size(), Defs.HERO_ORDER.size() * 2]
	var all: Array = [Defs.HERO_ORDER, Defs.monsters.keys(), Relics.all.keys(), Defs.gear.keys(), Feats.all, []][_tab]
	if all.is_empty():
		return ""
	var tests: Array[Callable] = [Profile.unlocked, func(k: StringName) -> bool: return Profile.killed(k) > 0,
		func(k: StringName) -> bool: return Profile.knows("relics", k), func(k: StringName) -> bool: return Profile.knows("gear", k),
		func(f: Feats.Feat) -> bool: return Profile.has_feat(f.id)]
	return "%d/%d" % [all.filter(tests[_tab]).size(), all.size()]


## A square that shows its details while the mouse is on it. The first one that has been
## found shows them from the start.
func _cell(grid: Control, size_of: Vector2, known: bool, paint: Callable, tell: Callable) -> void:
	var c := Control.new()
	c.custom_minimum_size = size_of
	var state := {"on": false}
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, size_of), Ui.LIT if state["on"] else Ui.TILE)
		paint.call(c))
	c.mouse_entered.connect(func() -> void:
		state["on"] = true
		Sound.play("hover")
		c.queue_redraw()
		tell.call())
	c.mouse_exited.connect(func() -> void:
		state["on"] = false
		c.queue_redraw())
	grid.add_child(c)
	if grid.get_child_count() == 1 or (known and not _told):
		_told = known
		tell.call()


func _hero(grid: Control, _kind: StringName, d: Defs.HeroDef, open: bool, how: String) -> void:
	var kind := d.id
	var size_of := Vector2(137, 290)
	var words: PackedStringArray = [d.reach_text, d.trait_text]
	for id in d.abilities:
		words.append("%s: %s" % [Defs.abilities[id].title, Defs.abilities[id].text])
	_cell(grid, size_of, open, func(c: Control) -> void:
		Figure.draw_figure(c, kind, 0, Vector2(68, 226), 3.0, Color.WHITE, not open)
		c.draw_string(Ui.font(), Vector2(0, 268), d.title if open else "Locked", HORIZONTAL_ALIGNMENT_CENTER, size_of.x, 27 if d.title.length() < 11 else 22, d.color if open else Ui.DIM),
		func() -> void:
			if open:
				_show(d.title, "\n".join(words), "", func() -> void: Figure.draw_centred(_icon, kind, UnitView.ATTACK + 2, Rect2(12, 12, 376, 238), 5.0), [d.hp, d.atk, d.def, d.move])
			else:
				_show("Locked", how, "", func() -> void: _icon.draw_texture_rect(Ui.icon(&"lock"), Rect2(128, 60, 144, 144), false)))


func _monster(grid: Control, kind: StringName) -> void:
	var d := Defs.monsters[kind]
	var n := Profile.killed(kind)
	var boss := kind in Defs.BOSSES
	var size_of := Vector2(137, 192)
	_cell(grid, size_of, n > 0, func(c: Control) -> void:
		if boss:
			Figure.draw_bust(c, kind, Rect2(4, 8, 129, 141), Color.WHITE, n == 0)
		else:
			Figure.draw_figure(c, kind, 0, Vector2(68, 148), 3.0, Color.WHITE, n == 0)
		if n > 0:
			c.draw_string(Ui.font(), Vector2(0, 178), str(n), HORIZONTAL_ALIGNMENT_CENTER, size_of.x, 27, Color.WHITE),
		func() -> void:
			var paint := func() -> void: Figure.draw_figure(_icon, kind, 0, Vector2(200, 250), 2.0 if boss else 5.0, Color.WHITE, n == 0)
			if n > 0:
				_show(d.title, "%s\nDefeated %d." % [d.note, n], "", paint, [d.hp, d.atk, d.def, d.move])
			else:
				_show("Not met yet", "", "", paint))


func _item(grid: Control, id: StringName, known: bool, title: String, text: String, joke: String) -> void:
	_cell(grid, Vector2(104, 104), known, func(c: Control) -> void:
		c.draw_texture_rect(Ui.icon(id) if known else Ui.silhouette(Ui.icon(id)), Rect2(4, 4, 96, 96), false),
		func() -> void:
			if known:
				_show(title, text, joke, func() -> void: _icon.draw_texture_rect(Ui.icon(id), Rect2(104, 39, 192, 192), false))
			else:
				_show("Not found yet", "", "", func() -> void: _icon.draw_texture_rect(Ui.silhouette(Ui.icon(id)), Rect2(104, 39, 192, 192), false)))


func _feat(grid: Control, f: Feats.Feat) -> void:
	var done := Profile.has_feat(f.id)
	var hidden := f.secret and not done
	var goal := f.goal if f.id != &"all" else Feats.all.size() - 1
	var at := goal if done else (Profile.feat_count() if f.id == &"all" else mini(Profile.progress(f.id), goal))
	var icon := &"lock" if hidden else f.icon
	_cell(grid, Vector2(80, 80), done, func(c: Control) -> void:
		c.draw_texture_rect(Ui.icon(icon) if done else Ui.silhouette(Ui.icon(icon)), Rect2(16, 12, 48, 48), false)
		if goal > 1 and not done and not hidden:
			c.draw_rect(Rect2(16, 68, 48, 4), Color("3b3652"))
			c.draw_rect(Rect2(16, 68, 48.0 * at / goal, 4), Ui.GOLD),
		func() -> void:
			_show("Secret" if hidden else f.title, "" if hidden else f.text, "" if done or goal <= 1 or hidden else "%d/%d" % [at, goal], func() -> void:
				_icon.draw_rect(Rect2(0, 0, 400, 270), Ui.TILE)
				_icon.draw_texture_rect(Ui.icon(icon) if done else Ui.silhouette(Ui.icon(icon)), Rect2(104, 39, 192, 192), false)))


## One of the dice sets. Click an open one to roll with it.
func _dice_set(line: Control, i: int) -> void:
	var id: StringName = Feats.DICE[i][0]
	var open := i < Profile.dice_owned()
	var c := Control.new()
	c.custom_minimum_size = Vector2(104, 88)
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if open else Control.CURSOR_ARROW
	var face := TextureRect.new()
	face.texture = Ui.keep("res://assets/tiles/die_skull.png")
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.position = Vector2(20, 12)
	face.size = Vector2(64, 64)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = load("res://src/shaders/dice_face.gdshader")
	paint.set_shader_parameter("paper", DiceTray.LOOKS[id][0] if open else Color("2b2838"))
	paint.set_shader_parameter("ink", DiceTray.LOOKS[id][1] if open else Color("15131c"))
	face.material = paint
	c.add_child(face)
	c.draw.connect(func() -> void:
		if i == Settings.dice:
			c.draw_rect(Rect2(14, 6, 76, 76), Ui.WHITE))
	c.mouse_entered.connect(func() -> void:
		Sound.play("hover")
		_show("%s dice" % Feats.DICE[i][1], "" if open else "%d achievements to go." % (Feats.dice_price(i) - Profile.feat_count()), "", Callable()))
	c.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		if not open:
			Sound.play("deny")
			return
		Settings.dice = i
		Settings.save()
		Sound.play("dice", 1.0, 0.12)
		for other in _dice:
			other.queue_redraw())
	line.add_child(c)
	_dice.append(c)


func _runs() -> void:
	var rows := Ui.column(4)
	_list.add_child(rows)
	var list := Profile.runs()
	if list.is_empty():
		rows.add_child(Ui.label("No runs yet.", 40))
		return
	rows.add_child(RunTable.make(list, -1, 12, 40))
