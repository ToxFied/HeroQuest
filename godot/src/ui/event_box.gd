class_name EventBox
extends Overlay
## Something in the room wants to talk. Emits the chosen option.

signal chosen(index: int)

var _blocks: Array[String] = []


func open(id: StringName, hero: Unit, run: Run) -> void:
	var event := Events.all[id]
	var line := Ui.row(60)
	body.add_child(line)
	var art := TextureRect.new()
	art.texture = Ui.keep("res://assets/tiles/event_%s.png" % id)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.custom_minimum_size = Vector2(64, 60) * 9
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(art)
	var words := Ui.column(16)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(words)
	words.add_child(Ui.label(event.title, 86, Ui.WHITE, true))
	words.add_child(Ui.wrapped(event.text % run.depth if "%d" in event.text else event.text, 700, 27))
	words.add_child(Ui.gap(0, 8))
	for i in event.choices.size():
		var why := Events.block(id, i, run, hero)
		_blocks.append(why)
		words.add_child(_option(i, event.choices[i], why))
	words.add_child(Ui.gap(0, 4))
	var facts := Ui.row(20)
	facts.add_child(Ui.label(hero.title, 27, hero.page().color))
	facts.add_child(Ui.stat(&"heart", "%d/%d" % [hero.hp, hero.max_hp()]))
	facts.add_child(Ui.stat(&"gold", str(run.gold)))
	words.add_child(facts)


func _option(i: int, option: Events.Option, why: String) -> Control:
	var col := Ui.column(0)
	var b := Ui.button("%d.  %s" % [i + 1, option.label], func() -> void: _pick(i), 40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.disabled = why != ""
	col.add_child(Ui.flush(b))
	var note := why if why != "" else option.note
	if note != "":
		col.add_child(Ui.flush(Ui.label(note, 22, Ui.RED if why != "" else Ui.WHITE), 40))
	return col


func _pick(i: int) -> void:
	if _blocks[i] != "":
		Sound.play("deny")
		return
	chosen.emit(i)
	queue_free()


func _key(code: Key) -> void:
	var i := code - KEY_1
	if i >= 0 and i < _blocks.size():
		_pick(i)


func close() -> void:
	_pick(_blocks.size() - 1)


func solid() -> bool:
	return false
