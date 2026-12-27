class_name PauseMenu
extends Overlay

signal wants(what: StringName)

var run: Run
var _sure := false
var _menu := Ui.column(2 if not Touch.on else 8)


func _ready() -> void:
	var page := Ui.row(110)
	body.add_child(page)
	page.add_child(_menu)
	_menu.custom_minimum_size.x = 620
	_menu.add_child(Ui.flush(Ui.label("Paused", 129 if not Touch.on else 86, Ui.WHITE, true), 0))
	var first := _add("Resume", close)
	if not Touch.on:
		first.grab_focus.call_deferred()
	_add("How to play", func() -> void: wants.emit(&"help"))
	_add("Settings", func() -> void: wants.emit(&"settings"))
	_add("Collection", func() -> void: wants.emit(&"collection"))
	if Touch.on:
		_add("Type a command", func() -> void: wants.emit(&"command"))
	_add("Quit to title, restart this floor later", func() -> void: wants.emit(&"title"))
	var leave := _add("Give up", func() -> void: pass)
	leave.pressed.connect(func() -> void:
		if _sure:
			wants.emit(&"give_up")
		else:
			_sure = true
			leave.text = "Give up for real? The run ends"
			leave.add_theme_color_override("font_color", Ui.RED))
	if run:
		page.add_child(_so_far())


## What this run has picked up, which is worth looking at while nothing moves.
func _so_far() -> Control:
	var col := Ui.column(14)
	col.custom_minimum_size.x = 620
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(Ui.label("%d. %s" % [run.depth, run.floor_title()], 40))
	var facts := Ui.row(26)
	facts.add_child(Ui.stat(&"gold", str(run.gold)))
	facts.add_child(Ui.stat(&"fate", str(run.fate)))
	facts.add_child(Ui.label(Defs.DIFFICULTY_NAMES[run.difficulty], 27))
	facts.add_child(Ui.label("Score %d" % run.score(), 27, Ui.GOLD))
	facts.add_child(Ui.label("Seed %d" % run.seed_value, 27, Ui.DIM))
	col.add_child(facts)
	for id in run.mutators:
		col.add_child(Ui.label("%s: %s" % [Run.mutator_defs[id].title, Run.mutator_defs[id].text], 22, Ui.RED))
	var many := run.relics.size() > 7
	var shelf := GridContainer.new()
	shelf.columns = 2 if many else 1
	shelf.add_theme_constant_override("h_separation", 24)
	shelf.add_theme_constant_override("v_separation", 8)
	for id in run.relics:
		var line := Ui.row(14)
		var icon := Ui.picture(id, 2.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(icon)
		var words := Ui.column(0)
		words.add_child(Ui.label(Relics.all[id].title, 24, Ui.GOLD))
		words.add_child(Ui.wrapped(Relics.all[id].text, 330 if many else 540, 20))
		line.add_child(words)
		shelf.add_child(line)
	col.add_child(shelf)
	return col


func _add(text: String, action: Callable) -> Button:
	var b := Ui.menu_button(text, action, 40)
	_menu.add_child(Ui.flush(b))
	return b


func solid() -> bool:
	return false
