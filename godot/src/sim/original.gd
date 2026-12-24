class_name Original
extends RefCounted
## The rules of the 2025 terminal game, carried over from engine.c line by line: the same rooms,
## the same dice, the same words. Only the random numbers come from somewhere else.

enum Cell { FLOOR, WALL, FURNITURE, HERO, MONSTER }

class Hero:
	var kind: StringName
	var title: String
	var symbol: String
	var health: int
	var most: int
	var reach: int
	var at := Vector2i(-1, -1)
	var moved := false
	var attacked := false

	func _init(p_kind: StringName, p_title: String, p_symbol: String, p_health: int, p_reach: int) -> void:
		kind = p_kind
		title = p_title
		symbol = p_symbol
		health = p_health
		most = p_health
		reach = p_reach

	func alive() -> bool:
		return health > 0

class Monster:
	var health: int
	var at: Vector2i

	func _init(p_health: int, p_at: Vector2i) -> void:
		health = p_health
		at = p_at

## Kind, title, symbol, health and movement, in the order the C enum has them.
const HEROES: Array[Array] = [
	[&"barbarian", "Barbarian", "B", 8, 8], [&"dwarf", "Dwarf", "D", 7, 6], [&"elf", "Elf", "E", 6, 12], [&"wizard", "Wizard", "W", 4, 10],
]
const DIFFICULTIES: Array[String] = ["", "Easy", "Medium", "Impossible"]
const MONSTER_REACH := 10
const FRAMES := 24  ## How many steps of Zargon's turn get shown.
const FLAVOUR: Array[String] = [
	"Cold air spills through the newly opened passages.",
	"Somewhere beyond the walls, Zargon is already waiting.",
	"The torchlight bends as the dungeon grows around the party.",
	"Stone grinds against stone. Another impossible floor takes shape.",
	"The heroes hear claws scraping in the darkness ahead.",
]
const AROUND: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var heroes: Array[Hero] = []
var monsters: Array[Monster] = []
var difficulty: int
var level := 1
var seed_value: int
var size: Vector2i
var turns := 0
var defeated := 0
var dealt := 0
var taken := 0
var helped := false  ## Somebody typed a monster out of existence.
## Called with a caption after every step worth watching. May be a coroutine.
var show: Callable = func(_caption: String) -> void: pass
var _cells: Array[Cell] = []
var _rooms: Array[Rect2i] = []
var _rng := RandomNumberGenerator.new()


static func make(symbols: String, p_difficulty: int, p_seed: int) -> Original:
	var g := Original.new()
	for letter in symbols:
		for h in HEROES:
			if h[2] == letter:
				g.heroes.append(Hero.new(h[0], h[1], h[2], h[3], h[4]))
	g.difficulty = p_difficulty
	g.seed_value = p_seed
	g._rng.seed = p_seed
	g._generate()
	return g


## Reads "BD", "b, e / w" or "all". Returns the letters in the order given, or nothing.
static func read_party(line: String) -> String:
	var text := line.to_upper().strip_edges()
	if text == "ALL":
		return "BDEW"
	var out := ""
	for letter in text:
		if letter in " ,/\t":
			continue
		if letter not in "BDEW" or letter in out:
			return ""
		out += letter
	return out


static func column(col: int) -> String:
	var out := ""
	var value := col + 1
	while value > 0:
		out = char(65 + (value - 1) % 26) + out
		value = (value - 1) / 26
	return out


static func name_of(c: Vector2i) -> String:
	return "%s%d" % [column(c.x), c.y + 1]


func cell(c: Vector2i) -> Cell:
	return _cells[c.y * size.x + c.x] if _inside(c) else Cell.WALL


func symbol(c: Vector2i) -> String:
	match cell(c):
		Cell.WALL: return "#"
		Cell.FURNITURE: return "@"
		Cell.HERO: return hero_at(c).symbol
		Cell.MONSTER: return str(clampi(monster_at(c).health, 0, 9))
	return "."


func hero_at(c: Vector2i) -> Hero:
	for h in heroes:
		if h.alive() and h.at == c:
			return h
	return null


func monster_at(c: Vector2i) -> Monster:
	for m in monsters:
		if m.at == c:
			return m
	return null


func lost() -> bool:
	return not heroes.any(func(h: Hero) -> bool: return h.alive())


func all_done() -> bool:
	return heroes.all(func(h: Hero) -> bool: return not h.alive() or (h.moved and h.attacked))


func next_level() -> void:
	level += 1
	_generate()


func flavour() -> String:
	return FLAVOUR[(level - 1) % FLAVOUR.size()]


# --- Building a level ----------------------------------------------------------------

func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y


func _put(c: Vector2i, what: Cell) -> void:
	_cells[c.y * size.x + c.x] = what


func _chance(one_in: int) -> bool:
	return _rng.randi() % one_in == 0


func _generate() -> void:
	size = Vector2i(15, 9) + Vector2i.ONE * 2 * (level - 1)
	_cells.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			var edge := x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1
			_put(Vector2i(x, y), Cell.WALL if edge else Cell.FLOOR)
	_rooms = [Rect2i(Vector2i.ONE, size - Vector2i(2, 2))]
	while _rooms.size() < level:
		if not _split():
			break
	monsters.clear()
	for room in _rooms:
		_furnish(room)
	for room in _rooms:
		for i in _rng.randi_range(1, 2 * difficulty):
			var c := _free(room)
			if c.x >= 0:
				_summon(c)
	for h in heroes:
		h.moved = false
		h.attacked = false
		if not h.alive():
			continue
		var first := _rng.randi() % _rooms.size()
		for i in _rooms.size():
			var c := _free(_rooms[(first + i) % _rooms.size()])
			if c.x >= 0:
				h.at = c
				_put(c, Cell.HERO)
				break


## Cuts the largest room that can be cut in two, with a door or two in the wall.
func _split() -> bool:
	var at := -1
	for i in _rooms.size():
		if maxi(_rooms[i].size.x, _rooms[i].size.y) >= 7 and (at < 0 or _rooms[i].get_area() > _rooms[at].get_area()):
			at = i
	if at < 0:
		return false
	var room := _rooms[at]
	var tall := room.size.y >= 7
	if tall and room.size.x >= 7:
		tall = room.size.y > room.size.x + 2 or (room.size.x <= room.size.y + 2 and _chance(2))
	# `along` runs with the wall, `across` through it.
	var across := Vector2i.DOWN if tall else Vector2i.RIGHT
	var along := Vector2i.RIGHT if tall else Vector2i.DOWN
	var deep := room.size.y if tall else room.size.x
	var wide := room.size.x if tall else room.size.y
	var cut := _rng.randi_range(3, deep - 4)
	var from := room.position + across * cut
	for i in wide:
		_put(from + along * i, Cell.WALL)
	for i in 2 if wide >= 10 and _chance(3) else 1:
		_put(from + along * _rng.randi_range(0, wide - 1), Cell.FLOOR)
	# Never brick up a door that leads into this wall.
	if cell(from - along) == Cell.FLOOR:
		_put(from, Cell.FLOOR)
	if cell(from + along * wide) == Cell.FLOOR:
		_put(from + along * (wide - 1), Cell.FLOOR)
	_rooms[at] = Rect2i(room.position, along * wide + across * cut)
	_rooms.append(Rect2i(from + across, along * wide + across * (deep - cut - 1)))
	return true


func _free(room: Rect2i) -> Vector2i:
	for i in 512:
		var c := room.position + Vector2i(_rng.randi() % room.size.x, _rng.randi() % room.size.y)
		if cell(c) == Cell.FLOOR:
			return c
	return Vector2i(-1, -1)


func _furnish(room: Rect2i) -> void:
	for i in 2 if _chance(3) else 1:
		for attempt in 512:
			var c := _free(room)
			if c.x < 0:
				return
			_put(c, Cell.FURNITURE)
			if _connected():
				break
			_put(c, Cell.FLOOR)


func _connected() -> bool:
	var open := 0
	var start := -1
	for i in _cells.size():
		if _cells[i] != Cell.WALL and _cells[i] != Cell.FURNITURE:
			open += 1
			start = i
	var seen: Dictionary[int, bool] = {start: true}
	var queue: Array[int] = [start]
	while not queue.is_empty():
		var c := Vector2i(queue[-1] % size.x, queue.pop_back() / size.x)
		for d in AROUND:
			var next := (c.y + d.y) * size.x + c.x + d.x
			if cell(c + d) != Cell.WALL and cell(c + d) != Cell.FURNITURE and not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen.size() == open


func _summon(c: Vector2i) -> Monster:
	var m := Monster.new(_rng.randi_range(3 * (difficulty - 1) + 1, 3 * difficulty), c)
	monsters.append(m)
	_put(c, Cell.MONSTER)
	return m


# --- The heroes ----------------------------------------------------------------------

func _dice(count: int, good: int) -> int:
	var n := 0
	for i in count:
		n += int(_rng.randi() % 6 < good)
	return n


func hero(kind: StringName) -> Hero:
	for h in heroes:
		if h.kind == kind:
			return h
	return null


## Runs a move, an attack or a summoning. Returns whether it counted, and what to print.
func apply(c: Commands.Command) -> Array:
	if c.type == &"monster":
		return _toggle(c.cell)
	var h := hero(c.hero)
	if h == null:
		return [false, "That hero is not in this party."]
	if not h.alive():
		return [false, "%s has fallen and cannot act." % h.title]
	return await _move(h, c.steps) if c.type == &"move" else await _attack(h, c.cell)


func _move(h: Hero, steps: Array[Vector2i]) -> Array:
	if h.moved:
		return [false, "%s has already moved this turn." % h.title]
	if steps.size() > h.reach:
		return [false, "%s can move at most %d squares per turn." % [h.title, h.reach]]
	var at := h.at
	for d in steps:
		at += d
		if not _inside(at):
			return [false, "That path leaves the dungeon."]
		if cell(at) != Cell.FLOOR and at != h.at:
			return [false, "That path is blocked at row %d, column %d." % [at.y + 1, at.x + 1]]
	await show.call("%s begins moving..." % h.title)
	for i in steps.size():
		_put(h.at, Cell.FLOOR)
		h.at += steps[i]
		_put(h.at, Cell.HERO)
		if i + 1 < steps.size():
			await show.call("%s advances to %s..." % [h.title, name_of(h.at)])
	h.moved = true
	return [true, "%s moved %d square(s) to %s." % [h.title, steps.size(), name_of(h.at)]]


func _attack(h: Hero, c: Vector2i) -> Array:
	if not _inside(c):
		return [false, "That target is outside the dungeon."]
	var m := monster_at(c)
	if m == null:
		return [false, "There is no monster in that cell."]
	if h.attacked:
		return [false, "%s has already attacked this turn." % h.title]
	var no := _cannot_reach(h, c)
	if no != "":
		return [false, no]
	await show.call("%s attacks the monster at %s. The combat dice tumble..." % [h.title, name_of(c)])
	var skulls := _dice(3, 3)
	var shields := _dice(2, 1)
	var damage := maxi(0, skulls - shields)
	m.health -= damage
	h.attacked = true
	dealt += damage
	if m.health <= 0:
		_kill(m)
	return [true, "%s attacked with %d skull(s); the monster defended with %d black shield(s) and lost %d body point(s).%s" % [
		h.title, skulls, shields, damage, " The monster was slain." if m.health <= 0 else ""]]


func _kill(m: Monster) -> void:
	monsters.erase(m)
	_put(m.at, Cell.FLOOR)
	defeated += 1


func _cannot_reach(h: Hero, c: Vector2i) -> String:
	var off := (c - h.at).abs()
	var straight := off.x == 0 or off.y == 0
	match h.kind:
		&"barbarian":
			if off.x + off.y != 1:
				return "Barbarian can attack only an orthogonally adjacent monster."
		&"dwarf":
			if maxi(off.x, off.y) != 1:
				return "Dwarf can attack only an adjacent monster, including diagonals."
		&"elf":
			if not straight or off.x + off.y <= 1:
				return "Elf needs a non-adjacent monster in the same row or column."
			var step := (c - h.at).sign()
			var at := h.at + step
			while at != c:
				if cell(at) != Cell.FLOOR:
					return "Elf's line of sight is blocked."
				at += step
		&"wizard":
			if not straight:
				return "Wizard needs a monster in the same row or column."
	return ""


func _toggle(c: Vector2i) -> Array:
	if not _inside(c):
		return [false, "That cell is outside the dungeon."]
	match cell(c):
		Cell.FLOOR:
			return [true, "Zargon summoned a %d-health monster at %s." % [_summon(c).health, name_of(c)]]
		Cell.MONSTER:
			_kill(monster_at(c))
			helped = true
			return [true, "The monster at %s was eliminated." % name_of(c)]
	return [false, "Zargon cannot alter %s: it is not empty or occupied by a monster." % name_of(c)]


# --- Zargon --------------------------------------------------------------------------

func _beside(c: Vector2i) -> Hero:
	for h in heroes:
		if h.alive() and absi(h.at.x - c.x) + absi(h.at.y - c.y) == 1:
			return h
	return null


## Every monster next to a hero attacks, the rest walk. Returns what to print, headline first.
func zargon() -> Array[String]:
	var reports: Array[String] = []
	var moved := 0
	var frames := FRAMES
	for m: Monster in monsters.duplicate():
		if lost():
			break
		var h := _beside(m.at)
		if h:
			if frames > 0:
				frames -= 1
				await show.call("A monster lunges at %s. The combat dice tumble..." % h.title)
			var skulls := _dice(2, 3)
			var shields := _dice(2, 2)
			var damage := maxi(0, skulls - shields)
			h.health = maxi(0, h.health - damage)
			taken += damage
			if not h.alive():
				_put(h.at, Cell.FLOOR)
			reports.append("- %s was attacked with %d skull(s); defended with %d white shield(s) and lost %d body point(s).%s" % [
				h.title, skulls, shields, damage, "" if h.alive() else " The hero has fallen."])
			continue
		var path := _path(m.at)
		for i in mini(path.size(), MONSTER_REACH):
			_put(m.at, Cell.FLOOR)
			m.at = path[i]
			_put(m.at, Cell.MONSTER)
			if frames > 0:
				frames -= 1
				await show.call("Zargon's monster advances to %s..." % name_of(m.at))
		moved += int(not path.is_empty())
	turns += 1
	for h in heroes:
		h.moved = false
		h.attacked = false
	var hits := reports.size()
	reports.push_front("Zargon played: %d monster(s) moved, %d attack(s)." % [moved, hits])
	return reports


## The shortest way to a square next to any hero. This is the part that needed redoing.
func _path(from: Vector2i) -> Array[Vector2i]:
	var came: Dictionary[Vector2i, Vector2i] = {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c != from and _beside(c):
			var out: Array[Vector2i] = []
			while c != from:
				out.push_front(c)
				c = came[c]
			return out
		var turn := _rng.randi() % 4
		for i in 4:
			var next := c + AROUND[(turn + i) % 4]
			if not came.has(next) and cell(next) == Cell.FLOOR:
				came[next] = c
				queue.append(next)
	return []
