class_name Commands
## The typed commands from the original terminal game: B>L3U2, D>A*E2, M>E2, X, H and Q.

class Command:
	var type: StringName = &"invalid"
	var hero: StringName = &""
	var steps: Array[Vector2i] = []
	var cell := Vector2i(-1, -1)
	var error := ""

const HEROES: Dictionary[String, StringName] = {"B": &"barbarian", "D": &"dwarf", "E": &"elf", "W": &"wizard", "R": &"rogue", "L": &"bard", "K": &"kevin"}
const STEPS: Dictionary[String, Vector2i] = {"U": Vector2i.UP, "D": Vector2i.DOWN, "L": Vector2i.LEFT, "R": Vector2i.RIGHT}


static func parse(line: String) -> Command:
	var c := Command.new()
	var text := line.strip_edges().replace(" ", "").to_upper()
	match text:
		"X":
			c.type = &"end"
			return c
		"H":
			c.type = &"help"
			return c
		"Q":
			c.type = &"quit"
			return c
	if text.length() < 3 or text[1] != ">":
		c.error = "Try B>L3U2, D>A*E2, M>E2, X, H or Q."
		return c
	var who := text[0]
	var rest := text.substr(2)
	if who == "M":
		c.cell = parse_cell(rest)
		if c.cell.x < 0:
			c.error = "That is not a square. Try M>E2."
		else:
			c.type = &"monster"
		return c
	if not HEROES.has(who):
		c.error = "Heroes are B, D, E, W, R, L and K."
		return c
	c.hero = HEROES[who]
	if rest.begins_with("A*"):
		c.cell = parse_cell(rest.substr(2))
		if c.cell.x < 0:
			c.error = "That is not a square. Try %s>A*E2." % who
		else:
			c.type = &"attack"
		return c
	var i := 0
	while i < rest.length():
		if not STEPS.has(rest[i]):
			c.error = "Move with U, D, L and R, like %s>L3U2." % who
			return c
		var step := STEPS[rest[i]]
		i += 1
		var digits := ""
		while i < rest.length() and rest[i].is_valid_int():
			digits += rest[i]
			i += 1
		if digits == "" or digits.length() > 3 or int(digits) == 0:
			c.error = "Every direction needs a distance, like %s>L3U2." % who
			return c
		for n in int(digits):
			c.steps.append(step)
	c.type = &"move"
	return c


static func parse_cell(text: String) -> Vector2i:
	var x := 0
	var i := 0
	while i < text.length() and text[i] >= "A" and text[i] <= "Z":
		x = x * 26 + text.unicode_at(i) - 64
		i += 1
	var digits := text.substr(i)
	if i == 0 or i > 3 or not digits.is_valid_int() or int(digits) < 1:
		return Vector2i(-1, -1)
	return Vector2i(x - 1, int(digits) - 1)
