class_name Board
extends RefCounted
## The dungeon grid: walls, floors, doors, furniture, traps, rooms and who stands where.

enum Tile { VOID, WALL, FLOOR, DOOR, OPEN_DOOR, SECRET }

const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const DIAGONALS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]

class Room:
	var index: int
	var rect: Rect2i  ## Interior cells only.
	var kind: StringName = &"normal"
	var revealed := false
	var searched := false
	var doors: Array[Vector2i] = []

class Prop:
	var kind: StringName
	var used := false
	var mimic := false
	var blocks := true
	var event: StringName = &""  ## Which event waits here, for props of kind "event".

	func _init(p_kind: StringName, p_blocks: bool = true) -> void:
		kind = p_kind
		blocks = p_blocks

class Trap:
	var known := false

var size: Vector2i
var tiles: PackedByteArray
var rooms: Array[Room] = []
var props: Dictionary[Vector2i, Prop] = {}
var traps: Dictionary[Vector2i, Trap] = {}
var units: Dictionary[Vector2i, Unit] = {}
var ground: Dictionary[Vector2i, StringName] = {}  ## water, web, lava or pit.
var fires: Dictionary[Vector2i, int] = {}  ## Burning squares and how many turns they last.
var stairs := Vector2i(-1, -1)
var _room_of: PackedInt32Array


func _init(p_size: Vector2i) -> void:
	size = p_size
	tiles.resize(size.x * size.y)
	_room_of.resize(size.x * size.y)
	_room_of.fill(-1)


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y


func tile(c: Vector2i) -> Tile:
	return tiles[c.y * size.x + c.x] as Tile if inside(c) else Tile.VOID


func set_tile(c: Vector2i, t: Tile) -> void:
	tiles[c.y * size.x + c.x] = t


func add_room(rect: Rect2i) -> Room:
	var r := Room.new()
	r.index = rooms.size()
	r.rect = rect
	rooms.append(r)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			set_tile(Vector2i(x, y), Tile.FLOOR)
			_room_of[y * size.x + x] = r.index
	return r


## Turns a floor cell into solid wall, for pillars and rooms that aren't rectangles.
func carve(c: Vector2i) -> void:
	set_tile(c, Tile.WALL)
	_room_of[c.y * size.x + c.x] = -1


func uncarve(c: Vector2i, r: Room) -> void:
	set_tile(c, Tile.FLOOR)
	_room_of[c.y * size.x + c.x] = r.index


func room_at(c: Vector2i) -> Room:
	if not inside(c):
		return null
	var i := _room_of[c.y * size.x + c.x]
	return rooms[i] if i >= 0 else null


## True for cells the player has seen, including doors and walls of seen rooms.
func revealed(c: Vector2i) -> bool:
	var r := room_at(c)
	if r:
		return r.revealed
	for y in range(-1, 2):
		for x in range(-1, 2):
			var n := room_at(c + Vector2i(x, y))
			if n and n.revealed:
				return true
	return false


## Ground a unit could stand on, ignoring other units.
func walkable(c: Vector2i) -> bool:
	var t := tile(c)
	if t != Tile.FLOOR and t != Tile.OPEN_DOOR:
		return false
	if is_hole(c):
		return false
	var p: Prop = props.get(c)
	return p == null or not p.blocks


## Lava and pits. Nobody walks in, but anybody can be pushed.
func is_hole(c: Vector2i) -> bool:
	var g: StringName = ground.get(c, &"")
	return g == &"lava" or g == &"pit"


func is_wet(c: Vector2i) -> bool:
	return ground.get(c, &"") == &"water"


## Squares worth walking around: you can enter them, but you never pass through by accident.
func is_nasty(c: Vector2i) -> bool:
	return fires.has(c) or ground.get(c, &"") == &"web"


## Every connected water square, starting from `c`.
func pool(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if is_wet(c):
		out.assign(flood(c, 99, is_wet).keys())
	return out


func is_free(c: Vector2i) -> bool:
	return walkable(c) and not units.has(c) and c != stairs


func opaque(c: Vector2i) -> bool:
	var t := tile(c)
	return t != Tile.FLOOR and t != Tile.OPEN_DOOR


func room_cells(r: Room) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(r.rect.position.y, r.rect.end.y):
		for x in range(r.rect.position.x, r.rect.end.x):
			if tile(Vector2i(x, y)) == Tile.FLOOR:
				out.append(Vector2i(x, y))
	return out


func free_cells(r: Room) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in room_cells(r):
		if is_free(c) and not traps.has(c):
			out.append(c)
	return out


## Straight-line sight for spells and thrown things. Furniture does not block it.
func sees(a: Vector2i, b: Vector2i) -> bool:
	var d := (b - a).abs()
	var s := (b - a).sign()
	var err := d.x - d.y
	var c := a
	while c != b:
		if c != a and opaque(c):
			return false
		var e2 := err * 2
		if e2 > -d.y:
			err -= d.y
			c.x += s.x
		if e2 < d.x:
			err += d.x
			c.y += s.y
	return true


static func distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func steps(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Breadth-first flood from `from`. Returns each reachable cell's previous cell.
## Callers decide where a unit may stop. Cells where `dead_end` is true are entered but not crossed.
func flood(from: Vector2i, limit: int, can_enter: Callable, dead_end: Callable = Callable()) -> Dictionary[Vector2i, Vector2i]:
	var previous: Dictionary[Vector2i, Vector2i] = {from: from}
	var frontier: Array[Vector2i] = [from]
	var depth := 0
	while not frontier.is_empty() and depth < limit:
		var next: Array[Vector2i] = []
		for c in frontier:
			if c != from and dead_end.is_valid() and dead_end.call(c):
				continue
			for d in DIRS:
				var n := c + d
				if not previous.has(n) and can_enter.call(n):
					previous[n] = c
					next.append(n)
		frontier = next
		depth += 1
	return previous


static func trace(previous: Dictionary[Vector2i, Vector2i], to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not previous.has(to):
		return path
	var c := to
	while previous[c] != c:
		path.append(c)
		c = previous[c]
	path.reverse()
	return path


## Spreadsheet-style coordinates, the same as the terminal version: A1 is the top left.
static func label(c: Vector2i) -> String:
	var text := ""
	var x := c.x
	while x >= 0:
		text = char(65 + x % 26) + text
		x = x / 26 - 1
	return text + str(c.y + 1)
