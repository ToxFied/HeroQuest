class_name RunTable
extends GridContainer
## Finished runs, best first.


static func make(runs: Array[Dictionary], lit: int, most: int = 12, letters: int = 27) -> RunTable:
	var t := RunTable.new()
	t.columns = 6
	t.add_theme_constant_override("h_separation", 28)
	t.add_theme_constant_override("v_separation", 4)
	for i in mini(most, runs.size()):
		var r := runs[i]
		var colour := Ui.GOLD if i == lit else Ui.WHITE
		for text: String in [str(i + 1), str(int(r["score"])), "Floor %d" % int(r["depth"]),
				Defs.DIFFICULTY_NAMES[int(r["difficulty"])] + (" +%d" % int(r["grudge"]) if int(r.get("grudge", 0)) > 0 else ""),
				"Won" if r["won"] else ("Daily" if str(r["daily"]) != "" else ("" if str(r["killer"]) == "" else str(r["killer"])))]:
			t.add_child(Ui.label(text, letters, colour))
		t.add_child(_party(str(r["party"])))
	return t


static func _party(letters: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(4 * 36, 32)
	c.draw.connect(func() -> void:
		var x := 0.0
		for kind in Defs.HERO_ORDER:
			var letter := Defs.heroes[kind].letter
			if letter in letters or letter.to_lower() in letters:
				Figure.draw_bust(c, kind if letter in letters else Defs.kits[kind].id, Rect2(x, 0, 32, 32))
				x += 36)
	return c
