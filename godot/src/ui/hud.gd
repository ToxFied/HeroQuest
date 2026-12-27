class_name Hud
extends Control
## Everything flat on top of the dungeon.

signal hero_picked(hero: Unit)
signal ability_picked(id: StringName)
signal potion_picked(index: int)
signal search_picked
signal end_picked
signal answered(yes: bool)
signal command_entered(text: String)
signal undo_picked
signal bag_picked
signal menu_picked
signal danger_picked

var dungeon: Dungeon
var selected: Unit
var armed: StringName = &""

var zargon := ZargonBox.new()
var dice := DiceTray.new()
var _cards: Array[HeroCard] = []
var _objective := Ui.wrapped("", HeroCard.box().x - 56, 20)
var _money := Ui.label("", 27, Ui.GOLD)
var _fate := HBoxContainer.new()
var _bar := Ui.row(6)
var _bar_panel := PanelContainer.new()
var _slots: Dictionary[StringName, Slot] = {}
var _bar_key := ""
var _tip_title := Ui.label("", 27, Ui.GOLD)
var _tip_text := Ui.label("", 22, Ui.WHITE)
var _tip := PanelContainer.new()
var _info := PanelContainer.new()
var _info_rows := Ui.column(5)
var _info_key := ""
var _log: Array[Dictionary] = []
var _band := ColorRect.new()  ## Black strip behind the big words.
var _banner := Ui.label("", 86, Ui.WHITE, true)
var _banner_note := Ui.label("", 27)
var _banner_run: Tween
var _turn := Ui.label("", 27)
var _hint := Ui.label("", 24, Ui.GOLD)
var _news := PanelContainer.new()  ## Round, house rule and tips, at the top.
var _prompt := PanelContainer.new()
var _prompt_rows := Ui.column(6)
var _console := LineEdit.new()
var _end: Button
var _end_lit := false
var _undo: Button
var _relics := HFlowContainer.new()
var _relic_box: Control
var _relic_count := -1
var _relic_tip: StringName = &""
var _goal := Ui.picture(&"stairs", 1.0)
var _side := PanelContainer.new()
var _tools := Ui.column(6)  ## Buttons for what a computer has keys for.
var _danger: Button
var _pad: KeyPad
var _hint_box := PanelContainer.new()  ## Tips sit over the abilities on a phone, clear of Zargon's bubble.
var _told: StringName = &""  ## The slot a finger tapped last, which shows its tip.
var _told_at := 0
const TOLD := 6000
const FACE_ROOM := 130.0  ## What Zargon's face takes up in the corner of a phone.
const INFO := 420.0  ## How wide text about a figure runs.
const GOALS: Dictionary[StringName, StringName] = {&"purge": &"skull", &"key": &"key", &"seals": &"seal", &"heist": &"idol", &"boss": &"boss"}


const STATUS: Dictionary[StringName, String] = {
	&"guard": "2 extra defence dice", &"stone": "2 extra defence dice", &"rage": "3 extra dice on the next attack",
	&"rooted": "Can't move", &"hexed": "1 fewer attack die", &"hidden": "Monsters can't see this hero",
	&"inspired": "Extra dice on the next attack", &"mocked": "Furious, and 2 fewer attack dice",
	&"meeting": "In a meeting. Misses its turn",
}


static func panel(p: PanelContainer, margin: int = 14) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.94)
	box.set_content_margin_all(margin)
	p.add_theme_stylebox_override("panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(d: Dungeon) -> void:
	dungeon = d
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()

	panel(_side, 0)
	_side.position = Vector2(12, 12)
	add_child(_side)
	var corner := Ui.column(0)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(corner)
	var top := Ui.column(4 if not Touch.on else 0)
	corner.add_child(_padded(top, 12, 8, 10))
	top.add_child(Ui.wrapped("%d. %s" % [d.run.depth, d.run.floor_title()], HeroCard.box().x - 24, 27 if not Touch.on else 22))
	if d.run.twist != &"":
		top.add_child(Ui.label(Places.twists[d.run.twist].title, 22, Ui.RED))
	var goal := Ui.row(8)
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	goal.add_child(_goal)
	goal.add_child(_objective)
	top.add_child(goal)
	var purse := Ui.row(8)
	purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purse.add_child(Ui.picture(&"gold", 1.0))
	purse.add_child(_money)
	purse.add_child(Ui.gap(10))
	_fate.add_theme_constant_override("separation", 2)
	_fate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purse.add_child(_fate)
	top.add_child(purse)
	for h in d.run.heroes:
		var card := HeroCard.make(h)
		card.picked.connect(func() -> void: hero_picked.emit(h))
		corner.add_child(card)
		_cards.append(card)
	_relics.custom_minimum_size.x = HeroCard.box().x - 20
	_relics.add_theme_constant_override("h_separation", 6)
	_relics.add_theme_constant_override("v_separation", 6)
	_relics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_relic_box = _padded(_relics, 10, 10, 10)
	corner.add_child(_relic_box)

	add_child(zargon)
	add_child(dice)
	if Touch.on:
		_finger_tools()

	panel(_news, 8)
	var lines := Ui.column(0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(Ui.centre_text(_turn))
	lines.add_child(Ui.centre_text(_hint))
	_news.add_child(lines)
	add_child(_news)
	_band.color = Color(0, 0, 0, 0.9)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	move_child(_band, 0)
	for l: Label in [_banner, _banner_note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
	_band.modulate.a = 0
	_banner.modulate.a = 0
	_banner_note.modulate.a = 0

	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel(_bar_panel, 8)
	_bar_panel.add_child(_bar)
	add_child(_bar_panel)
	_end = Ui.solid_button("End turn", func() -> void: end_picked.emit(), 40)
	_undo = Ui.solid_button("Take back", func() -> void: undo_picked.emit(), 27)
	_undo.icon = Ui.icon(&"undo")
	_undo.add_theme_constant_override("icon_max_width", 24)
	add_child(_undo)
	add_child(_end)

	panel(_tip)
	var tip_rows := Ui.column(0)
	tip_rows.add_child(_tip_title)
	tip_rows.add_child(_tip_text)
	_tip.add_child(tip_rows)
	_tip.hide()
	add_child(_tip)
	panel(_info)
	_info.add_child(_info_rows)
	_info.hide()
	add_child(_info)
	panel(_prompt)
	_prompt.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt.add_child(_prompt_rows)
	_prompt.hide()
	add_child(_prompt)

	_console.placeholder_text = "B>L3U2  D>A*E2  M>E2  X  H  Q"
	_console.add_theme_font_size_override("font_size", 28)
	_console.custom_minimum_size.x = 460
	_console.virtual_keyboard_enabled = false
	_console.hide()
	_console.text_submitted.connect(func(text: String) -> void:
		close_console()
		if text.strip_edges() != "":
			command_entered.emit(text))
	add_child(_console)
	refresh()


func _finger_tools() -> void:
	zargon.scale = Vector2.ONE * 0.8
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel(_hint_box, 8)
	add_child(_hint_box)
	_hint.reparent.call_deferred(_hint_box)
	_turn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_tools)
	for b: Button in [Ui.solid_button("Menu", func() -> void: menu_picked.emit(), 24), Ui.solid_button("Danger", func() -> void: danger_picked.emit(), 24)]:
		b.custom_minimum_size = Vector2(96, 56)
		_tools.add_child(b)
		_danger = b


## True the second time in a row. The first tap only says what the thing does.
func _sure(id: StringName) -> bool:
	if not Touch.on:
		return true
	var again := _told == id and Time.get_ticks_msec() - _told_at < TOLD
	_told = id
	_told_at = Time.get_ticks_msec()
	return again


func telling() -> bool:
	return Touch.on and _tip.visible


func forget() -> void:
	_told = &""


static func _padded(what: Control, side: int, top: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: Array in [["left", side], ["right", side], ["top", top], ["bottom", bottom]]:
		m.add_theme_constant_override("margin_" + edge[0], edge[1])
	m.add_child(what)
	return m


static func _outlined(l: Label) -> Label:
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l


func _process(_delta: float) -> void:
	var w := size.x
	var h := size.y
	if Touch.on:
		_place_for_fingers(w, h)
		queue_redraw()
		return
	zargon.position = Vector2(w - zargon.size.x - 12, 10)
	dice.position = Vector2((w - DiceTray.SIZE.x) / 2, h - 392)
	_turn.visible = _turn.text != ""
	_hint.visible = _hint.text != "" and not _tip.visible and not _prompt.visible
	_news.visible = _turn.visible or _hint.visible
	_news.size = Vector2.ZERO
	_news.position = Vector2(roundf((w - _news.size.x) / 2), 12)
	var at := roundf(h * 0.2)
	_band.position = Vector2(0, at)
	_banner.position = Vector2(0, at + 6)
	_banner.size.x = w
	_banner_note.position = Vector2(0, at + 98)
	_banner_note.size.x = w
	_bar_panel.size = Vector2.ZERO
	_bar_panel.position = Vector2(roundf((w - _bar_panel.size.x) / 2), h - 12 - _bar_panel.size.y)
	_end.size = _end.get_combined_minimum_size()
	_end.position = Vector2(w - _end.size.x - 12, h - 12 - _end.size.y)
	_undo.size = _undo.get_combined_minimum_size()
	_undo.position = Vector2(_end.position.x - _undo.size.x - 8 if _end.visible else w - _undo.size.x - 12, h - 12 - _undo.size.y)
	_tip.size = Vector2.ZERO
	_tip.position = Vector2((w - _tip.size.x) / 2, h - 124 - _tip.size.y)
	_info.size = Vector2.ZERO
	_info.position = Vector2(w - _info.size.x - 12, h - 86 - _info.size.y)
	_prompt.size = Vector2.ZERO
	_prompt.position = Vector2((w - _prompt.size.x) / 2, h - 124 - _prompt.size.y)
	_console.position = Vector2((w - _console.size.x) / 2, h - 172)
	queue_redraw()


## Where the party panel ends, as a share of the height.
func covered() -> float:
	return (_side.position.x + _side.size.x * _side.scale.x) / size.y


## Everything a thumb needs is in the bottom corners.
func _place_for_fingers(w: float, h: float) -> void:
	var edge := Touch.edges(get_viewport())
	var left := edge.x
	var right := w - edge.y
	_side.size = Vector2.ZERO
	_side.scale = Vector2.ONE * minf(1.0, (h - 16) / _side.size.y)
	_side.position = Vector2(left, 8)
	var past := left + _side.size.x * _side.scale.x + 8
	_tools.position = Vector2(past, 8)
	zargon.position = Vector2(right - zargon.size.x * zargon.scale.x, 6)
	dice.position = Vector2((past + right - DiceTray.SIZE.x) / 2, h - 330)

	_end.size = _end.get_combined_minimum_size()
	_end.position = Vector2(right, h - 8) - _end.size
	_undo.size = _undo.get_combined_minimum_size()
	_undo.position = Vector2(right - _undo.size.x, (_end.position.y if _end.visible else h) - 8 - _undo.size.y)
	var bar_end := (_end.position.x if _end.visible else (_undo.position.x if _undo.visible else right)) - 8
	_bar_panel.size = Vector2.ZERO
	_bar_panel.scale = Vector2.ONE * minf(1.0, (bar_end - past) / _bar_panel.size.x)
	var bar := _bar_panel.size * _bar_panel.scale
	_bar_panel.position = Vector2(clampf((w - bar.x) / 2, past, bar_end - bar.x), h - 8 - bar.y).round()
	var middle := _bar_panel.position.x + bar.x / 2
	var low := _bar_panel.position.y - 8

	_turn.visible = _turn.text != ""
	_news.visible = _turn.visible and not console_open()
	var from := past + 104
	_turn.custom_minimum_size.x = _wide(_turn, right - FACE_ROOM - from - 16)
	_news.size = Vector2.ZERO
	_news.position = Vector2(from, 8).round()

	var at := roundf(h * 0.2)
	_band.position = Vector2(-1, at)
	_banner.position = Vector2(0, at + 6)
	_banner.size.x = w
	_banner_note.position = Vector2(0, at + 98)
	_banner_note.size.x = w
	_tip_text.custom_minimum_size.x = minf(500, Ui.font().get_string_size(_tip_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 2)
	_tip.size = Vector2.ZERO
	_tip.position = Vector2(clampf(middle - _tip.size.x / 2, past, right - _tip.size.x), low - _tip.size.y).round()
	_prompt.size = Vector2.ZERO
	_prompt.position = Vector2(clampf(middle - _prompt.size.x / 2, past, right - _prompt.size.x), low - _prompt.size.y).round()
	_info.size = Vector2.ZERO
	var over := h
	for b: Button in [_undo, _end]:
		if b.visible:
			over = minf(over, b.position.y)
	_info.position = Vector2(right - _info.size.x, minf(over - 8, low if right - _info.size.x < _bar_panel.position.x + bar.x else h) - _info.size.y)
	_hint_box.visible = _hint.text != "" and not _tip.visible and not _prompt.visible and not console_open()
	var hint_end := _info.position.x - 8 if _info.visible else right
	_hint.custom_minimum_size.x = _wide(_hint, minf(560, hint_end - past - 16))
	_hint_box.size = Vector2.ZERO
	_hint_box.position = Vector2(clampf(middle - _hint_box.size.x / 2, past, hint_end - _hint_box.size.x), low - _hint_box.size.y).round()
	for c: Control in [_bar_panel, _tip, _info, _end, _undo]:
		c.modulate.a = 0.0 if console_open() else 1.0
	_console.position = Vector2(past + 104, 8)
	if _pad:
		_pad.size = Vector2.ZERO
		_pad.position = Vector2(right, h - 8) - _pad.size


static func _wide(l: Label, most: float) -> float:
	return maxf(10, minf(most, Ui.font().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 2))


func _draw() -> void:
	var now := Time.get_ticks_msec()
	var y := size.y - 20.0
	if Touch.on:
		_draw_log_small(now)
		return
	for i in range(_log.size() - 1, -1, -1):
		var entry := _log[i]
		var age := (now - int(entry["at"])) / 1000.0
		var fade := clampf(9.0 - age, 0.0, 1.0)
		if fade <= 0:
			break
		Ui.draw_text(self, Vector2(18, y), entry["text"], 20, Color(1, 1, 1, fade))
		y -= 25


func _draw_log_small(now: int) -> void:
	var at := Vector2(_side.position.x + _side.size.x * _side.scale.x + 14, (_hint_box.position.y if _hint_box.visible else _bar_panel.position.y) - 12)
	for i in range(_log.size() - 1, maxi(-1, _log.size() - 4), -1):
		var fade := clampf(5.0 - (now - int(_log[i]["at"])) / 1000.0, 0.0, 1.0)
		if fade <= 0 or _tip.visible or _prompt.visible:
			break
		Ui.draw_text(self, at, _log[i]["text"], 20, Color(1, 1, 1, fade))
		at.y -= 24


func show_danger(on: bool) -> void:
	if _danger:
		(_danger.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Ui.RED if on else Color.BLACK


## Updates numbers and which buttons work. Cheap enough to call every frame.
func refresh() -> void:
	var run := dungeon.run
	var ready := dungeon.heroes_turn and not dungeon.busy and dungeon.result == Dungeon.Result.PLAYING
	_objective.text = dungeon.objective_text()
	_goal.texture = Ui.icon(&"stairs" if dungeon.stairs_open else GOALS.get(dungeon.objective, &"skull"))
	if _relic_count != run.relics.size():
		_relic_count = run.relics.size()
		# On a phone they are in the menu, with what they do.
		_relic_box.visible = _relic_count > 0 and not Touch.on
		for c in _relics.get_children():
			c.queue_free()
		for id in run.relics:
			var icon := Ui.picture(id, 1.0)
			icon.mouse_filter = Control.MOUSE_FILTER_STOP
			icon.mouse_entered.connect(func() -> void: _relic_tip = id)
			icon.mouse_exited.connect(func() -> void: _relic_tip = &"")
			_relics.add_child(icon)
	_money.text = str(run.gold)
	if _fate.get_child_count() != run.fate:
		for c in _fate.get_children():
			c.free()
		for i in run.fate:
			_fate.add_child(Ui.picture(&"fate", 1.0))
	for card in _cards:
		card.selected = card.hero == selected
		card.in_combat = dungeon.in_combat
	if dungeon.in_combat:
		var text := "Round %d" % dungeon.round_number if dungeon.heroes_turn else "Zargon's turn"
		if dungeon.rule != &"":
			text += "    House rule: " + Lore.RULES[dungeon.rule]
		_turn.text = text
	else:
		_turn.text = ""
	_end.visible = dungeon.in_combat
	_end.disabled = not ready
	_light_end(ready and run.heroes.all(func(u: Unit) -> bool: return not u.alive or u.acted))
	_undo.visible = ready and dungeon.undoable() != null
	_build_bar()
	if selected == null:
		return
	for id: StringName in _slots:
		var s := _slots[id]
		s.active = id == armed
		s.badge = ""
		if Defs.abilities.has(id):
			var why := dungeon.ability_block(selected, id)
			s.enabled = ready and why == ""
			s.badge = str(selected.cooldowns[id]) if selected.cooldowns.get(id, 0) > 0 else ""
			s.text = Defs.abilities[id].text + ("" if why == "" else "\n" + why)
		elif id == &"search":
			var why := dungeon.search_block(selected)
			s.enabled = ready and why == ""
			s.text = "Check this room for loot and traps. Sometimes it checks you back." + ("" if why == "" else "\n" + why)
		else:
			s.enabled = ready
		s.queue_redraw()
	var tip: Slot = null
	for s: Slot in _slots.values():
		if s.hovered and not Touch.on:
			tip = s
	if Touch.on:
		if dungeon.busy:
			forget()
		elif _told != &"" and Time.get_ticks_msec() - _told_at < TOLD:
			tip = _slots.get(_told)
	_tip.visible = (tip != null and not _prompt.visible and not dungeon.busy) or _relic_tip != &""
	if _relic_tip != &"":
		_tip_title.text = Relics.all[_relic_tip].title
		_tip_text.text = Relics.all[_relic_tip].text
	elif tip:
		_tip_title.text = tip.title
		_tip_text.text = tip.text


## The button turns gold once there is nothing better to press.
func _light_end(on: bool) -> void:
	if on == _end_lit:
		return
	_end_lit = on
	(_end.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Ui.GOLD if on else Color.BLACK
	_end.add_theme_color_override("font_color", Color.BLACK if on else Ui.WHITE)


func _build_bar() -> void:
	var key := "%s%s%s" % [selected.kind if selected else &"", dungeon.run.potions, dungeon.in_combat]
	if key == _bar_key:
		return
	_bar_key = key
	for c in _bar.get_children():
		c.queue_free()
	_slots.clear()
	if selected == null:
		return
	for i in selected.abilities().size():
		var id := selected.abilities()[i]
		var a := Defs.abilities[id]
		_slot(id, Slot.make(id, a.title, a.text, Settings.key_name(StringName("ability_%d" % (i + 1))))).pressed.connect(func() -> void:
			_sure(id)
			ability_picked.emit(id))
	var push := Defs.abilities[&"shove"]
	_slot(&"shove", Slot.make(&"shove", push.title, push.text, Settings.key_name(&"shove"))).pressed.connect(func() -> void:
		_sure(&"shove")
		ability_picked.emit(&"shove"))
	if not dungeon.in_combat:
		_slot(&"search", Slot.make(&"search", "Search", "", Settings.key_name(&"search"))).pressed.connect(func() -> void: search_picked.emit())
		_slot(&"bag", Slot.make(&"bag", "Gear", "See what everyone is wearing and move it around.", Settings.key_name(&"gear"))).pressed.connect(func() -> void: bag_picked.emit())
	if not dungeon.run.potions.is_empty():
		var gap := Control.new()
		gap.custom_minimum_size.x = 14
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(gap)
	for i in dungeon.run.potions.size():
		var p := Defs.potions[dungeon.run.potions[i]]
		var id := StringName("potion%d" % i)
		_slot(id, Slot.make(p.id, p.title, p.text + (" Free action." if not Touch.on else " Tap again to drink it. Free action."), "")).pressed.connect(func() -> void:
			if _sure(id):
				forget()
				potion_picked.emit(i))


func _slot(id: StringName, s: Slot) -> Slot:
	_bar.add_child(s)
	_slots[id] = s
	return s


func log_line(text: String) -> void:
	# Long ones break before they reach the abilities.
	var room := _bar_panel.position.x - 30
	var cut := text.length()
	while cut > 0 and room > 200 and Ui.font().get_string_size(text.left(cut), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > room:
		cut = text.rfind(" ", cut - 1)
	_log.append({"text": text.left(cut) if cut > 0 else text, "at": Time.get_ticks_msec()})
	if cut > 0 and cut < text.length():
		_log.append({"text": text.substr(cut + 1), "at": Time.get_ticks_msec()})
	if _log.size() > 7:
		_log.pop_front()


func hint(text: String) -> void:
	_hint.text = text


## Big words in the middle of the screen.
func banner(text: String, note: String = "", colour: Color = Color.WHITE, hold: float = 1.1, slam: bool = false) -> void:
	if _banner_run:
		_banner_run.kill()
	_banner.text = text
	_banner_note.text = note
	_banner.add_theme_color_override("font_color", colour)
	_banner.pivot_offset = Vector2(size.x / 2, 46)
	_band.size = Vector2(size.x + 2, 142 if note != "" else 108)
	_band.pivot_offset = _band.size / 2
	_band.modulate.a = 1.0
	_band.scale = Vector2(1, 0)
	_banner_run = create_tween()
	_banner_run.tween_property(_band, "scale:y", 1.0, 0.09)
	_banner.modulate.a = 1.0
	_banner_note.modulate.a = 1.0 if note != "" else 0.0
	if slam:
		_banner.scale = Vector2.ONE * 3.2
		_banner_run.tween_property(_banner, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_IN)
	else:
		_banner.scale = Vector2.ONE * 0.92
		_banner_run.tween_property(_banner, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT)
	_banner_run.tween_interval(hold)
	_banner_run.tween_property(_banner, "modulate:a", 0.0, 0.2)
	_banner_run.parallel().tween_property(_band, "scale:y", 0.0, 0.2)
	_banner_run.parallel().tween_property(_banner_note, "modulate:a", 0.0, 0.3)


# --- Facts about the thing under the mouse -------------------------------------------

func describe(u: Unit, attacker: Unit) -> void:
	var key := "%d/%d/%s/%s" % [u.id, u.hp, attacker.kind if attacker else &"", u.status]
	if attacker:
		key += str(attacker.atk_dice())
	if key == _info_key and _info.visible:
		return
	_info_key = key
	_clear_info()
	var head := Ui.row(12)
	var face := Control.new()
	face.custom_minimum_size = Vector2(76, 76)
	face.draw.connect(func() -> void:
		face.draw_rect(Rect2(0, 0, 76, 76), (u.page().color if u.is_hero else Color("8a2a30")).darkened(0.72))
		Figure.draw_bust(face, u.look(), Rect2(0, 0, 76, 76)))
	head.add_child(face)
	var words := Ui.column(4)
	words.add_child(Ui.label(u.title, 27))
	if u.bio != "":
		words.add_child(Ui.label(u.bio, 20))
	var stats := Ui.row(14)
	for pair: Array in [[&"heart", "%d/%d" % [u.hp, u.max_hp()]], [&"attack", str(u.atk_dice())], [&"defence", str(u.def_dice())], [&"move", str(dungeon.move_of(u))]]:
		stats.add_child(Ui.stat(pair[0], pair[1]))
	words.add_child(stats)
	head.add_child(words)
	_info_rows.add_child(head)
	if not u.is_hero:
		_info_rows.add_child(Ui.wrapped(Defs.monsters[u.kind].note, INFO, 20))
		if u.affix != &"":
			_info_rows.add_child(Ui.wrapped(Unit.AFFIXES[u.affix][1], INFO, 20, Ui.RED))
		if attacker and Settings.odds:
			var odds := dungeon.odds(attacker, u)
			_info_rows.add_child(Ui.label("%s: %d%% to hurt, %d%% to kill" % [attacker.title, roundi(odds.x * 100), roundi(odds.y * 100)], 27, Ui.GOLD))
	else:
		_info_rows.add_child(Ui.wrapped(u.page().reach_text, INFO, 20))
		_info_rows.add_child(Ui.wrapped(u.page().trait_text, INFO, 20))
	for id: StringName in u.status:
		if STATUS.has(id):
			var line := Ui.row(6)
			line.add_child(Ui.picture(id, 1.0))
			line.add_child(Ui.label(STATUS[id], 20, Ui.GOLD))
			_info_rows.add_child(line)
	_info.show()


func describe_text(title: String, text: String) -> void:
	var key := title + text
	if key == _info_key and _info.visible:
		return
	_info_key = key
	_clear_info()
	_info_rows.add_child(Ui.label(title, 27))
	if text != "":
		_info_rows.add_child(Ui.label(text, 20))
	_info.show()


func _clear_info() -> void:
	for c in _info_rows.get_children():
		c.free()


func hide_info() -> void:
	_info.hide()


# --- Questions ------------------------------------------------------------------------

func show_prompt(title: String, text: String, yes: String = "", no: String = "", colour: Color = Ui.VIOLET, price: StringName = &"fate") -> void:
	dice.hush()
	for c in _prompt_rows.get_children():
		c.free()
	var head := Ui.label(title, 34, colour)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_rows.add_child(head)
	if text != "":
		var body := Ui.label(text, 24)
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_prompt_rows.add_child(body)
	if yes != "":
		var row := Ui.row(18)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var big := 28 if not Touch.on else 40
		var accept := Ui.button(yes, func() -> void: answered.emit(true), big)
		accept.icon = Ui.icon(price)
		accept.add_theme_constant_override("icon_max_width", 30)
		row.add_child(accept)
		row.add_child(Ui.button(no, func() -> void: answered.emit(false), big))
		_prompt_rows.add_child(row)
	_prompt.show()


func asking() -> bool:
	return _prompt.visible


func hide_prompt() -> void:
	_prompt.hide()


# --- The old command line -----------------------------------------------------------------

func open_console() -> void:
	_console.text = ""
	_console.show()
	if Touch.on:
		_pad = KeyPad.new(Ui.WHITE, true)
		_pad.closed.connect(close_console)
		_pad.typed.connect(func(letter: String) -> void: _console.text += letter)
		_pad.erased.connect(func() -> void: _console.text = _console.text.left(-1))
		_pad.entered.connect(func() -> void: _console.text_submitted.emit(_console.text))
		add_child(_pad)
		zargon.hide()  # He talks right over the line you type on.
		return
	_console.grab_focus.call_deferred()


func close_console() -> void:
	_console.release_focus()
	_console.hide()
	if _pad:
		_pad.queue_free()
		_pad = null
		zargon.show()


func console_open() -> bool:
	return _console.visible
