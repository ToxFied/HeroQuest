class_name GearSheet
extends Overlay
## Who wears what. Click a hero, then an item in the bag to put it on. In the shop you can sell too.

const SLOTS: Array[StringName] = [&"weapon", &"armor", &"trinket"]

var run: Run
var locked := false
var _hero: Unit
var _selling := false
var _purse := Ui.label("", 40, Ui.GOLD)
var _columns := Ui.row(12)
var _bag := HFlowContainer.new()
var _detail := Ui.wrapped("", 620, 27)
var _joke := Ui.wrapped("", 620, 22, Ui.VIOLET)
var _told := ""  ## What a finger tapped last. The second tap does it.


func open(p_run: Run, p_locked: bool = false, p_shop: bool = false) -> void:
	run = p_run
	locked = p_locked
	_hero = run.living()[0]
	var top := Ui.row(16)
	top.add_child(Ui.label("Gear", 64, Ui.WHITE, true))
	if locked:
		top.add_child(Ui.label("Closed during a fight", 27, Ui.RED))
	var push := Ui.gap(0)
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(push)
	if p_shop:
		var mode := Choice.make(["Wear", "Sell"], 0, 40)
		mode.picked.connect(func(i: int) -> void:
			_selling = i == 1
			_fill())
		top.add_child(mode)
	top.add_child(Ui.picture(&"gold", 2.0))
	top.add_child(_purse)
	body.add_child(top)
	body.add_child(_columns)
	var low := Ui.row(24)
	low.custom_minimum_size.y = 104
	_bag.custom_minimum_size = Vector2(680, 62)
	_bag.add_theme_constant_override("h_separation", 8)
	_bag.add_theme_constant_override("v_separation", 8)
	low.add_child(_bag)
	var words := Ui.column(2)
	words.custom_minimum_size = Vector2(620, 62)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	words.add_child(_detail)
	words.add_child(_joke)
	low.add_child(words)
	body.add_child(low)
	body.add_child(Ui.flush(_done()))
	_fill()


func _sure(what: String) -> bool:
	var again := not Touch.on or _told == what
	_told = "" if again else what
	return again


func _done() -> Button:
	var done := Ui.button("Done", close, 40)
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return done


func _key(code: Key) -> void:
	if code == Settings.key(&"gear"):
		close()
	elif code >= KEY_1 and code <= KEY_4 and code - KEY_1 < run.heroes.size() and run.heroes[code - KEY_1].alive:
		_hero = run.heroes[code - KEY_1]
		_fill()


func _show(id: StringName) -> void:
	var g := Defs.gear[id]
	_tell("%s. %s" % [g.title, g.summary()] + (" Sells for %d." % run.sell_price(id) if _selling else ""), g.joke)


func _tell(text: String, joke: String = "") -> void:
	_detail.text = text
	_joke.text = joke
	_joke.visible = not joke.is_empty()


func _item(id: StringName, at: int, action: Callable) -> Slot:
	var s := Slot.make(id, Defs.gear[id].title, Defs.gear[id].summary())
	s.custom_minimum_size = Vector2(Slot.BOX, Slot.BOX)
	s.mouse_entered.connect(func() -> void: _show(id))
	s.pressed.connect(func() -> void:
		if locked:
			Sound.play("deny")
			return
		if not _sure("bag%d" % at):
			Sound.play("click")
			return
		Sound.play("loot")
		action.call()
		_fill.call_deferred())
	return s


func _fill() -> void:
	for c in _columns.get_children():
		c.queue_free()
	for c in _bag.get_children():
		c.queue_free()
	_bag.custom_minimum_size.x = 536 if run.stash.size() <= 8 else 680
	for h in run.heroes:
		_columns.add_child(_column(h))
	for i in run.stash.size():
		_bag.add_child(_item(run.stash[i], i, func() -> void:
			if _selling:
				Sound.play("coins")
				run.sell(i)
			else:
				run.equip(_hero, i)))
	for i in range(run.stash.size(), 8):
		var hole := ColorRect.new()
		hole.color = Ui.TILE
		hole.custom_minimum_size = Vector2(54, 54)
		var held := MarginContainer.new()
		for edge: String in ["left", "top", "right", "bottom"]:
			held.add_theme_constant_override("margin_" + edge, 3)
		held.add_child(hole)
		_bag.add_child(held)
	_purse.text = str(run.gold)
	if run.stash.is_empty():
		_tell("The bag is empty")
	elif Touch.on:
		_tell("Tap something to read about it. Tap it again to %s it." % ("sell" if _selling else "wear"))


## Everything about one hero. Click anywhere on it to dress them.
func _column(h: Unit) -> Control:
	var chosen := h == _hero
	var colour := h.page().color
	var frame := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Ui.TILE if chosen else Color.BLACK
	back.border_color = colour if chosen else Color.BLACK
	back.border_width_top = 4
	back.set_content_margin_all(12)
	frame.add_theme_stylebox_override("panel", back)
	frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	frame.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and h.alive and not chosen:
			Sound.play("click")
			_hero = h
			_fill.call_deferred())
	var col := Ui.column(8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size = Vector2(GearRow.SIZE.x, 500 if not Touch.on else 330)
	frame.add_child(col)
	var figure := Figure.make(h.look(), 4.0)
	figure.custom_minimum_size.y = 172
	figure.fallen = not h.alive
	figure.dimmed = not chosen
	if Touch.on:
		figure.free()
	else:
		col.add_child(figure)
	col.add_child(Ui.centre_text(Ui.label(h.title if h.alive else h.title + " (fallen)", 40, colour if h.alive else Ui.DIM)))
	var stats := Ui.row(16)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pair: Array in [[&"heart", "%d/%d" % [h.hp, h.max_hp()]], [&"attack", str(h.atk_dice())], [&"defence", str(h.def_dice())], [&"move", str(h.move_points())]]:
		stats.add_child(Ui.stat(pair[0], pair[1]))
	col.add_child(stats)
	var worn := Ui.column(2)
	worn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for slot in SLOTS:
		var line := GearRow.make(slot, h.gear.get(slot, &""))
		if h.gear.has(slot):
			var id := h.gear[slot]
			line.mouse_entered.connect(func() -> void: _show(id))
			line.pressed.connect(func() -> void:
				if locked:
					Sound.play("deny")
					return
				if not _sure("%s%d" % [slot, h.id]):
					Sound.play("click")
					return
				Sound.play("loot")
				run.unequip(h, slot)
				_fill.call_deferred())
		worn.add_child(line)
	col.add_child(worn)
	var learned := HFlowContainer.new()
	learned.mouse_filter = Control.MOUSE_FILTER_IGNORE
	learned.add_theme_constant_override("h_separation", 14)
	learned.add_theme_constant_override("v_separation", 0)
	for id: StringName in h.boons:
		var n := h.boons[id]
		var l := Ui.label(Defs.boons[id].title + (" x%d" % n if n > 1 else ""), 22, Ui.GOLD)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.mouse_entered.connect(func() -> void: _tell("%s. %s" % [Defs.boons[id].title, Defs.boons[id].text]))
		learned.add_child(l)
	col.add_child(learned)
	return frame
