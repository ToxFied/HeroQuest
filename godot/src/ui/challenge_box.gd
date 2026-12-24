class_name ChallengeBox
extends Overlay
## Shows what a friend's code asks for before anyone agrees to it.

signal taken


func offer(c: Challenge) -> void:
	body.add_theme_constant_override("separation", 18)
	body.add_child(Ui.centre_text(Ui.label("Beat %d" % c.score, 129, Ui.GOLD, true)))
	var party := Ui.row(0)
	party.alignment = BoxContainer.ALIGNMENT_CENTER
	for kind in c.party:
		var page := Defs.kits[kind] if kind in c.seconds else Defs.heroes[kind]
		var col := Ui.column(4)
		col.custom_minimum_size.x = 220
		col.add_child(Figure.make(page.id, 4.0))
		col.add_child(Ui.centre_text(Ui.label(page.title, 40, page.color)))
		party.add_child(col)
	body.add_child(party)
	var words: PackedStringArray = [Defs.DIFFICULTY_NAMES[c.difficulty]]
	if c.grudge > 0:
		words.append("Grudge %d" % c.grudge)
	for id in c.rules:
		words.append(Run.mutator_defs[id].title)
	body.add_child(Ui.centre_text(Ui.label(", ".join(words), 27)))
	var line := Ui.row(24)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var go := Ui.button("Accept", func() -> void: taken.emit(), 54)
	go.add_theme_color_override("font_color", Ui.GOLD)
	line.add_child(go)
	line.add_child(Ui.button("Back out", close, 54))
	body.add_child(line)
