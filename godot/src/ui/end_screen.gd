class_name EndScreen
extends Control
## The run is over, one way or the other.

signal wants(what: StringName)

var _face := AtlasTexture.new()
var _head := TextureRect.new()
var _zargon := ZargonBox.new()


func start(run: Run, reason: String, table: Array[Dictionary], place: int) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	add_child(Ui.backdrop())
	var won := run.won and reason == ""
	Sound.music("camp" if won else "")
	Sound.place("")
	Sound.play("win" if won else "lose")
	var body := Ui.column(12)
	var page := Ui.centred(body)
	add_child(page)
	_face.atlas = Ui.keep("res://assets/tiles/giant.png")
	_mood(&"neutral")
	_head.texture = _face
	_head.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_head.custom_minimum_size = Vector2(320, 252) if not Touch.on else Vector2(160, 126)
	_head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(_head)
	_zargon.show_face = false
	_zargon.mood_changed.connect(_mood)
	add_child(_zargon)
	body.add_child(Ui.centre_text(Ui.label("Zargon flips the table" if won else "The dungeon wins", 129 if not Touch.on else 86, Ui.GOLD if won else Ui.RED, true)))
	body.add_child(Ui.centre_text(Ui.label("You win. He says it doesn't count." if won else "%s on floor %d, %s" % [reason, run.depth, run.floor_title()], 27)))

	var middle := Ui.row(40)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	var party := Ui.row(0)
	for h in run.heroes:
		var col := Ui.column(2)
		col.custom_minimum_size.x = 210
		var f := Figure.make(h.look(), 4.0)
		f.fallen = not h.alive
		f.acting = won and h.alive
		col.add_child(f)
		col.add_child(Ui.centre_text(Ui.label(h.title, 40, h.page().color)))
		col.add_child(Ui.centre_text(Ui.label("%d kills" % h.kills, 27)))
		col.add_child(Ui.centre_text(Ui.label("%d dealt, %d taken" % [h.damage_dealt, h.damage_taken], 22)))
		party.add_child(col)
	middle.add_child(party)
	var right := Ui.column(10)
	var score := Ui.row(18)
	score.add_child(Ui.label(str(run.score()), 81, Ui.GOLD))
	if place == 0 and table.size() > 1:
		score.add_child(Ui.label("Best yet", 40, Ui.GREEN))
	right.add_child(score)
	right.add_child(RunTable.make(table, place, 7))
	middle.add_child(right)
	body.add_child(middle)

	if not run.relics.is_empty():
		var shelf := Ui.row(6)
		shelf.alignment = BoxContainer.ALIGNMENT_CENTER
		for id in run.relics:
			shelf.add_child(Ui.picture(id, 2.0))
		body.add_child(shelf)
	var facts: PackedStringArray = ["%d gold" % run.gold, "%d turns" % run.turns, "Zargon cheated %d times" % run.cheats_seen,
		"you objected %d times" % run.objections, "%d re-rolls" % run.rerolls, "seed %d" % run.seed_value]
	if run.grudge > 0:
		facts.append("Grudge %d" % run.grudge)
	body.add_child(Ui.centre_text(Ui.label(", ".join(facts), 22)))
	if run.target > 0:
		var short := run.target - run.score()
		body.add_child(Ui.centre_text(Ui.label("You beat the %d you were sent" % run.target if short < 0 else ("A tie. Neither of you gets to talk about it" if short == 0 else "%d short of the score you were sent" % short), 40, Ui.GREEN if short < 0 else Ui.RED)))
	if not won:
		body.add_child(Ui.centre_text(Ui.label("Here lies the party. \"%s\"" % Lore.EPITAPHS.pick_random(), 27, Ui.VIOLET)))
	var foot := Ui.row(24)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	if won:
		foot.add_child(Ui.button("Keep going down", func() -> void: wants.emit(&"deeper"), 40))
	var code := Challenge.of(run)
	var copy := Ui.button("Copy a challenge", func() -> void: pass, 40)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(code)
		copy.text = "Copied, send it")
	foot.add_child(copy)
	foot.add_child(Ui.button("Same party again", func() -> void: wants.emit(&"again"), 40))
	foot.add_child(Ui.button("New game", func() -> void: wants.emit(&"new"), 40))
	foot.add_child(Ui.button("Title", func() -> void: wants.emit(&"title"), 40))
	if Touch.on:
		# The page may scroll, and these have to stay in reach.
		foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
		foot.offset_bottom = -6
		add_child(foot)
		page.offset_bottom = -64
		page.clip_contents = true
	else:
		body.add_child(foot)
	await get_tree().create_timer(0.9).timeout
	_zargon.say(Lore.line(&"win" if won else &"lose", run), &"win" if won else &"lose")


func _mood(id: StringName) -> void:
	var wide := _face.atlas.get_width() / Tabletop.MOODS.size()
	_face.region = Rect2(Tabletop.MOODS.find(id) * wide + (wide - 160) / 2, 0, 160, 126)


func _process(_delta: float) -> void:
	_zargon.position = _head.global_position + (Vector2(-ZargonBox.WIDTH - 24, 70) if not Touch.on else Vector2(-ZargonBox.WIDTH - 24, 10))
