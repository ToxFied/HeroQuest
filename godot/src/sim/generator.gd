class_name Generator
## Builds one floor: splits the board into rooms, gives each a shape, a layout and a purpose,
## and never cuts off walkable space while doing it.

const MIN_ROOM := 5
const ROOMS: Array[int] = [4, 5, 4, 6, 7, 5, 7, 8, 6]
const DECOR: Dictionary[StringName, Array] = {
	&"cellar": [&"bones", &"cobweb", &"puddle", &"cracks"],
	&"sewer": [&"puddle", &"puddle", &"moss", &"bones"],
	&"crypt": [&"bones", &"bones", &"cobweb", &"cracks"],
	&"forge": [&"cracks", &"soot", &"bones"],
	&"library": [&"papers", &"papers", &"cobweb", &"books"],
	&"paper": [&"papers", &"doodle", &"crumbs", &"doodle"],
}

## What the floor should be. Filled in by Dungeon, or by hand in tests.
class Plan:
	var depth := 1
	var difficulty := 2
	var party := 4
	var biome: StringName = &"cellar"
	var twist: StringName = &""
	var objective: StringName = &"purge"
	var crowd := 1.0  ## Scales how many monsters each room gets.
	var elites := 0
	var grudge := 0
	var boss: StringName = &""
	var events: Array[StringName] = []

	static func make(p_depth: int, p_difficulty: int = 2, p_party: int = 4, p_biome: StringName = &"cellar") -> Plan:
		var p := Plan.new()
		p.depth = p_depth
		p.difficulty = p_difficulty
		p.party = p_party
		p.biome = p_biome
		if p_depth % Defs.BOSS_EVERY == 0:
			p.objective = &"boss"
			p.boss = Places.boss_of(p_depth)
		return p


static func rooms_for(depth: int) -> int:
	return ROOMS[depth - 1] if depth <= ROOMS.size() else (6 if depth % Defs.BOSS_EVERY == 0 else 8)


static func build(plan: Plan, rng: RandomNumberGenerator) -> Board:
	for attempt in 80:
		var b := _layout(rooms_for(plan.depth), plan.objective == &"boss", rng)
		if b == null:
			continue
		_assign_rooms(b, plan, rng)
		_furnish(b, plan, rng)
		if not connected(b) or not _has_goals(b, plan):
			continue
		_populate(b, plan, rng)
		return b
	push_error("Could not lay out floor %d" % plan.depth)
	return null


# --- Rooms and doors -------------------------------------------------------------------

static func _layout(count: int, boss: bool, rng: RandomNumberGenerator) -> Board:
	# A few extra leaves are carved, then dropped, so the outline is not always a rectangle.
	var spare := 0 if count <= 3 else rng.randi_range(1, 2)
	var leaves_wanted := count + spare
	var across := ceili(sqrt(leaves_wanted * 1.7))
	var down := ceili(float(leaves_wanted) / across)
	var size := Vector2i(across * rng.randi_range(8, 9) + 1, down * rng.randi_range(7, 8) + 1)
	if boss:
		size += Vector2i(2, 2)
	var leaves: Array[Rect2i] = []
	var open: Array[Rect2i] = [Rect2i(1, 1, size.x - 2, size.y - 2)]
	if boss:
		# The arena comes first, along one side, and the rest is split around it.
		var arena := Vector2i(rng.randi_range(10, 11), rng.randi_range(8, 9))
		var whole := open[0]
		if whole.size.x < arena.x + MIN_ROOM + 1 or whole.size.y < arena.y:
			return null
		var left := rng.randf() < 0.5
		var x := whole.position.x if left else whole.end.x - arena.x
		var rest_x := whole.position.x + arena.x + 1 if left else whole.position.x
		open = [Rect2i(rest_x, whole.position.y, whole.size.x - arena.x - 1, whole.size.y)]
		if whole.size.y - arena.y - 1 >= MIN_ROOM:
			leaves.append(Rect2i(x, whole.position.y, arena.x, arena.y))
			open.append(Rect2i(x, whole.position.y + arena.y + 1, arena.x, whole.size.y - arena.y - 1))
		else:
			leaves.append(Rect2i(x, whole.position.y, arena.x, whole.size.y))
	while leaves.size() + open.size() < leaves_wanted:
		var pick := -1
		var best := 0
		for i in open.size():
			var area := open[i].get_area() + rng.randi_range(0, 8)
			var can := open[i].size.x >= MIN_ROOM * 2 + 1 or open[i].size.y >= MIN_ROOM * 2 + 1
			if can and area > best:
				best = area
				pick = i
		if pick < 0:
			return null
		var r := open[pick]
		open.remove_at(pick)
		var wide := r.size.x >= MIN_ROOM * 2 + 1
		var tall := r.size.y >= MIN_ROOM * 2 + 1
		var vertical := wide and (not tall or r.size.x >= r.size.y)
		if vertical:
			var cut := rng.randi_range(MIN_ROOM, r.size.x - MIN_ROOM - 1)
			open.append(Rect2i(r.position, Vector2i(cut, r.size.y)))
			open.append(Rect2i(r.position + Vector2i(cut + 1, 0), Vector2i(r.size.x - cut - 1, r.size.y)))
		else:
			var cut := rng.randi_range(MIN_ROOM, r.size.y - MIN_ROOM - 1)
			open.append(Rect2i(r.position, Vector2i(r.size.x, cut)))
			open.append(Rect2i(r.position + Vector2i(0, cut + 1), Vector2i(r.size.x, r.size.y - cut - 1)))
	leaves.append_array(open)
	if not _linked(leaves):
		return null

	for i in spare:
		var order := range(1 if boss else 0, leaves.size())
		_shuffle(order, rng)
		for index: int in order:
			var rest := leaves.duplicate()
			rest.remove_at(index)
			if _linked(rest):
				leaves = rest
				break
	if leaves.size() != count:
		return null

	var b := Board.new(size)
	for r in leaves:
		b.add_room(r)
	for r in b.rooms:
		if not (boss and r.index == 0):
			_shape(b, r, rng)
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if b.tile(c) == Board.Tile.VOID and _touches_floor(b, c):
				b.set_tile(c, Board.Tile.WALL)
			elif b.tile(c) == Board.Tile.WALL and not _touches_floor(b, c):
				b.set_tile(c, Board.Tile.VOID)
	_cut_doors(b, rng)
	return b


static func _touches_floor(b: Board, c: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if b.tile(c + Vector2i(x, y)) == Board.Tile.FLOOR:
				return true
	return false


## Cuts corners or bites out of a rectangle, as long as every neighbour can still have a door.
static func _shape(b: Board, r: Board.Room, rng: RandomNumberGenerator) -> void:
	var w := r.rect.size.x
	var h := r.rect.size.y
	var cut: Array[Vector2i] = []
	var style := rng.randi_range(0, 9)
	if style < 3 and w >= 6 and h >= 6:
		# An L: one corner missing.
		var bite := Vector2i(rng.randi_range(2, w / 2), rng.randi_range(2, h / 2))
		var right := rng.randf() < 0.5
		var bottom := rng.randf() < 0.5
		for y in bite.y:
			for x in bite.x:
				cut.append(Vector2i(w - 1 - x if right else x, h - 1 - y if bottom else y))
	elif style < 5 and w >= 7 and h >= 6:
		# A cross: all four corners missing.
		for y in rng.randi_range(1, 2):
			for x in rng.randi_range(1, 2):
				cut.append_array([Vector2i(x, y), Vector2i(w - 1 - x, y), Vector2i(x, h - 1 - y), Vector2i(w - 1 - x, h - 1 - y)])
	elif style < 7 and w >= 7 and h >= 5:
		# An alcove on each side of a bite in the middle.
		var wide := rng.randi_range(1, w - 6)
		var top := rng.randf() < 0.5
		for y in rng.randi_range(1, maxi(1, h - 4)):
			for x in wide:
				cut.append(Vector2i((w - wide) / 2 + x, y if top else h - 1 - y))
	if cut.is_empty():
		return
	var neighbours := b.rooms.filter(func(o: Board.Room) -> bool: return o != r and not _shared_wall(b, r, o).is_empty())
	for c in cut:
		b.carve(r.rect.position + c)
	for o: Board.Room in neighbours:
		if _shared_wall(b, r, o).size() < 2:
			for c in cut:
				b.uncarve(r.rect.position + c, r)
			return


## Wall cells where a door between two rooms could go, away from corners.
static func _shared_wall(b: Board, a: Board.Room, z: Board.Room) -> Array[Vector2i]:
	return _between(a.rect, z.rect).filter(func(c: Vector2i) -> bool:
		var step := Vector2i.RIGHT if a.rect.end.x + 1 == z.rect.position.x or z.rect.end.x + 1 == a.rect.position.x else Vector2i.DOWN
		return b.tile(c + step) == Board.Tile.FLOOR and b.tile(c - step) == Board.Tile.FLOOR)


static func _between(a: Rect2i, z: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if a.end.x + 1 == z.position.x or z.end.x + 1 == a.position.x:
		var x := a.end.x if a.end.x + 1 == z.position.x else z.end.x
		for y in range(maxi(a.position.y, z.position.y) + 1, mini(a.end.y, z.end.y) - 1):
			out.append(Vector2i(x, y))
	elif a.end.y + 1 == z.position.y or z.end.y + 1 == a.position.y:
		var y := a.end.y if a.end.y + 1 == z.position.y else z.end.y
		for x in range(maxi(a.position.x, z.position.x) + 1, mini(a.end.x, z.end.x) - 1):
			out.append(Vector2i(x, y))
	return out


static func _linked(leaves: Array[Rect2i]) -> bool:
	var seen: Dictionary[int, bool] = {0: true}
	var queue: Array[int] = [0]
	while not queue.is_empty():
		var i: int = queue.pop_back()
		for j in leaves.size():
			if not seen.has(j) and not _between(leaves[i], leaves[j]).is_empty():
				seen[j] = true
				queue.append(j)
	return seen.size() == leaves.size()


static func _cut_doors(b: Board, rng: RandomNumberGenerator) -> void:
	var joined: Dictionary[int, bool] = {0: true}
	var edges: Array[Vector2i] = []
	for i in b.rooms.size():
		for j in range(i + 1, b.rooms.size()):
			if not _shared_wall(b, b.rooms[i], b.rooms[j]).is_empty():
				edges.append(Vector2i(i, j))
	_shuffle(edges, rng)
	while joined.size() < b.rooms.size():
		var grew := false
		for e in edges:
			if joined.has(e.x) != joined.has(e.y):
				joined[e.x] = true
				joined[e.y] = true
				_door(b, e, rng)
				edges.erase(e)
				grew = true
				break
		if not grew:
			break
	# A few extra doors, so there is more than one way around.
	for e in edges:
		if rng.randf() < 0.3:
			_door(b, e, rng)


static func _door(b: Board, e: Vector2i, rng: RandomNumberGenerator) -> void:
	var spots := _shared_wall(b, b.rooms[e.x], b.rooms[e.y])
	var c := spots[rng.randi_range(0, spots.size() - 1)]
	b.set_tile(c, Board.Tile.DOOR)
	b.rooms[e.x].doors.append(c)
	b.rooms[e.y].doors.append(c)


static func _assign_rooms(b: Board, plan: Plan, rng: RandomNumberGenerator) -> void:
	# Start in a room with few doors, put the goal as many doors away as possible.
	var boss := plan.objective == &"boss"
	var start := -1
	var fewest := 99
	for r in b.rooms:
		var score := r.doors.size() * 10 + rng.randi_range(0, 9)
		if score < fewest and not (boss and r.index == 0):
			fewest = score
			start = r.index
	var depth_of: Dictionary[int, int] = {start: 0}
	var queue: Array[int] = [start]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for j in b.rooms.size():
			if depth_of.has(j):
				continue
			for d in b.rooms[i].doors:
				if b.rooms[j].doors.has(d):
					depth_of[j] = depth_of[i] + 1
					queue.append(j)
					break
	var goal := 0 if boss else start
	var best := -1
	if not boss:
		for r in b.rooms:
			if r.index != start and depth_of[r.index] * 100 + r.rect.get_area() > best:
				best = depth_of[r.index] * 100 + r.rect.get_area()
				goal = r.index
	b.rooms[start].kind = &"start"
	b.rooms[goal].kind = &"boss" if boss else &"exit"
	var others: Array[int] = []
	for r in b.rooms:
		if r.kind == &"normal":
			others.append(r.index)
	_shuffle(others, rng)
	# A room with one door can be hidden behind a cracked wall.
	if others.size() >= 3 and rng.randf() < 0.6:
		for i in others:
			if b.rooms[i].doors.size() == 1:
				b.rooms[i].kind = &"secret"
				b.set_tile(b.rooms[i].doors[0], Board.Tile.SECRET)
				others.erase(i)
				break
	if others.size() >= 2 and not plan.events.is_empty():
		b.rooms[others.pop_back()].kind = &"event"
	if others.size() >= 2:
		b.rooms[others.pop_back()].kind = &"treasure"
	if others.size() >= 2 and plan.depth > 1:
		b.rooms[others.pop_back()].kind = &"shrine"

	# In a heist the way out is where you came in.
	var home := b.rooms[start] if plan.objective == &"heist" else b.rooms[goal]
	var spots: Array[Vector2i] = []
	for c in b.room_cells(home):
		if b.tile(c + Vector2i.UP) == Board.Tile.WALL and not _near_door(b, home, c):
			spots.append(c)
	if spots.is_empty():
		spots = b.room_cells(home).filter(func(c: Vector2i) -> bool: return not _near_door(b, home, c))
	b.stairs = spots[rng.randi_range(0, spots.size() - 1)]


static func _near_door(b: Board, r: Board.Room, c: Vector2i) -> bool:
	for d in r.doors:
		if Board.steps(c, d) <= 1:
			return true
	return false


# --- What is in each room ------------------------------------------------------------------

static func _furnish(b: Board, plan: Plan, rng: RandomNumberGenerator) -> void:
	var biome := Places.biomes[plan.biome]
	var pieces := _pieces(plan)
	for r in b.rooms:
		match r.kind:
			&"start":
				_scatter(b, r, [biome.furniture[0], biome.furniture[-1]], rng)
			&"treasure":
				_feature(b, r, biome, &"vault", rng)
				_scatter(b, r, [&"chest", &"chest", &"statue"], rng)
			&"secret":
				_scatter(b, r, [&"chest", &"chest", &"reliquary", &"candles"], rng)
			&"shrine":
				_feature(b, r, biome, &"garden", rng)
				_scatter(b, r, [&"fountain", &"statue", &"statue"], rng)
			&"event":
				var middle := _middle(b, r)
				var p := Board.Prop.new(&"event")
				p.event = plan.events[0]
				b.props[middle] = p
				if not connected(b):
					b.props.erase(middle)
					_place(b, r, &"event", rng)
					for c: Vector2i in b.props:
						if b.props[c].kind == &"event":
							b.props[c].event = plan.events[0]
				_scatter(b, r, [&"candles", &"candles", biome.furniture[0]], rng)
			&"boss":
				_arena(b, r, plan, rng)
			_:
				_feature(b, r, biome, pieces[rng.randi_range(0, pieces.size() - 1)], rng)
				var wanted: Array[StringName] = []
				for i in rng.randi_range(1, 2):
					wanted.append(biome.furniture[rng.randi_range(0, biome.furniture.size() - 1)])
				if rng.randf() < 0.4 or plan.twist == &"kegs":
					wanted.append(&"keg")
				if plan.twist == &"kegs":
					wanted.append_array([&"keg", &"keg"])
				if rng.randf() < 0.22:
					wanted.append(&"chest")
				if rng.randf() < 0.4:
					wanted.append(&"brazier")
				_scatter(b, r, wanted, rng)
		if r.kind != &"start" and r.kind != &"secret":
			_traps(b, r, plan, rng)
		if plan.biome in [&"sewer", &"crypt"] and r.kind in [&"normal", &"exit", &"treasure"] and rng.randf() < 0.4:
			for i in rng.randi_range(2, 4):
				_ground(b, r, _any(b.free_cells(r), rng), &"web")
		if plan.twist == &"flood":
			var c := _any(b.free_cells(r), rng)
			for n: Vector2i in b.flood(c, 2, func(n: Vector2i) -> bool: return b.room_at(n) == r):
				if rng.randf() < 0.8:
					_ground(b, r, n, &"water")
		for i in rng.randi_range(1, 3):
			var c := _any(b.free_cells(r), rng)
			var decor: Array = DECOR[plan.biome]
			if not b.props.has(c) and not b.ground.has(c):
				b.props[c] = Board.Prop.new(decor[rng.randi_range(0, decor.size() - 1)], false)
	_goals(b, plan, rng)
	_mimics(b, plan, rng)


static func _goals(b: Board, plan: Plan, rng: RandomNumberGenerator) -> void:
	var far := b.rooms.filter(func(r: Board.Room) -> bool: return r.kind not in [&"start", &"secret"])
	if plan.objective == &"heist":
		for r: Board.Room in far:
			if r.kind == &"exit":
				_place(b, r, &"idol", rng)
	elif plan.objective == &"seals":
		_shuffle(far, rng)
		var left := 3
		for r: Board.Room in far + far:
			if left > 0 and _place(b, r, &"seal", rng):
				left -= 1
	var chests := {&"traps": 2, &"mimics": 4, &"payday": 2}.get(plan.twist, 0) as int
	for i in chests:
		var r: Board.Room = far[rng.randi_range(0, far.size() - 1)]
		_place(b, r, &"chest", rng)


static func _has_goals(b: Board, plan: Plan) -> bool:
	var kinds := b.props.values().map(func(p: Board.Prop) -> StringName: return p.kind)
	match plan.objective:
		&"seals": return kinds.count(&"seal") == 3
		&"heist": return kinds.count(&"idol") == 1
	return true


static func _mimics(b: Board, plan: Plan, rng: RandomNumberGenerator) -> void:
	# Mimics replace real chests, never the only one on the floor.
	var chests: Array[Vector2i] = []
	for c: Vector2i in b.props:
		if b.props[c].kind == &"chest" and b.room_at(c).kind != &"secret":
			chests.append(c)
	_shuffle(chests, rng)
	var count := 1 if plan.depth >= 2 and rng.randf() < 0.6 else 0
	if plan.twist == &"mimics":
		count = 2
	for i in mini(count, chests.size() - 1):
		b.props[chests[i]].mimic = true


## Layouts that suit the biome.
static func _pieces(plan: Plan) -> Array[StringName]:
	var out: Array[StringName] = [&"columns", &"barricade", &"corners", &"divider", &"none"]
	match plan.biome:
		&"cellar": out.append_array([&"stockroom", &"dining", &"holes", &"stockroom"])
		&"sewer": out.append_array([&"river", &"river", &"pool", &"pool", &"moat"])
		&"crypt": out.append_array([&"rows", &"rows", &"holes", &"chapel"])
		&"forge": out.append_array([&"river", &"pool", &"moat", &"river", &"smithy"])
		&"library": out.append_array([&"rows", &"rows", &"rows", &"dining", &"chapel"])
		&"paper": out.append_array([&"holes", &"river", &"pool", &"stockroom", &"dining"])
	return out


## Applies a layout. Anything that would cut the floor in two is taken back out.
static func _feature(b: Board, r: Board.Room, biome: Places.BiomeDef, id: StringName, rng: RandomNumberGenerator) -> void:
	var o := r.rect.position
	var w := r.rect.size.x
	var h := r.rect.size.y
	var set_down: Dictionary[Vector2i, StringName] = {}
	var liquid := biome.ground if biome.ground != &"" else &"pit"
	match id:
		&"columns":
			var step := 2 if w <= 6 else 3
			for x in range(1, w - 1, step):
				set_down[Vector2i(x, 1)] = &"#"
				set_down[Vector2i(x, h - 2)] = &"#"
		&"barricade":
			var y := h / 2
			var gap := rng.randi_range(1, w - 2)
			for x in w:
				if absi(x - gap) > 1:
					set_down[Vector2i(x, y)] = &"crate" if rng.randf() < 0.6 else &"barrel"
		&"divider":
			# A wall sticks out into the room, so there is a corner to fight around.
			var x := w / 2
			var from_top := rng.randf() < 0.5
			for i in h - 3:
				set_down[Vector2i(x, i if from_top else h - 1 - i)] = &"#"
		&"corners":
			for c: Vector2i in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
				set_down[c] = biome.furniture[rng.randi_range(0, biome.furniture.size() - 1)]
				if rng.randf() < 0.4:
					set_down[c + Vector2i(signi(w / 2 - c.x), 0)] = biome.furniture[0]
		&"stockroom":
			for i in 3:
				var c := Vector2i(rng.randi_range(0, w - 2), rng.randi_range(0, h - 2))
				for n: Vector2i in [c, c + Vector2i.RIGHT, c + Vector2i.DOWN]:
					set_down[n] = &"crate" if rng.randf() < 0.5 else &"barrel"
				if i == 0:
					set_down[c] = &"keg"
		&"dining":
			for x in range(1, w - 1):
				if x != w / 2:
					set_down[Vector2i(x, h / 2)] = &"table"
		&"rows":
			var piece := &"tomb" if biome.id == &"crypt" else &"bookcase"
			for y in range(1, h - 1, 2):
				for x in range(1, w - 1):
					if x != w / 2 and (w < 7 or x != w / 2 - 1):
						set_down[Vector2i(x, y)] = piece
		&"chapel":
			set_down[Vector2i(w / 2, 0)] = &"statue"
			for y in range(2, h - 1, 2):
				set_down[Vector2i(1, y)] = &"candles"
				set_down[Vector2i(w - 2, y)] = &"candles"
		&"smithy":
			set_down[Vector2i(w / 2, h / 2)] = &"anvil"
			set_down[Vector2i(w / 2 - 1, h / 2 - 1)] = &"brazier"
			set_down[Vector2i(w / 2 + 1, h / 2 - 1)] = &"brazier"
			set_down[Vector2i(0, 0)] = &"rack"
			set_down[Vector2i(w - 1, 0)] = &"rack"
		&"river":
			# Straight across, with one or two bridges.
			var upright := w > h
			var line := (w if upright else h) / 2
			var length := h if upright else w
			var bridge := rng.randi_range(0, length - 1)
			for i in length:
				if i != bridge and (length < 7 or i != (bridge + length / 2) % length):
					set_down[Vector2i(line, i) if upright else Vector2i(i, line)] = liquid
					if (w if upright else h) >= 8:
						set_down[Vector2i(line - 1, i) if upright else Vector2i(i, line - 1)] = liquid
		&"pool", &"holes":
			var c := Vector2i(rng.randi_range(2, w - 3), rng.randi_range(2, h - 3))
			for y in range(-1, 2):
				for x in range(-1, 2):
					if absi(x) + absi(y) < 2 or rng.randf() < (0.55 if id == &"pool" else 0.0):
						set_down[c + Vector2i(x, y)] = liquid
			if id == &"holes":
				set_down[Vector2i(rng.randi_range(1, w - 2), rng.randi_range(1, h - 2))] = liquid
		&"moat", &"vault":
			# Something worth having with a ring around it and one way in.
			if w >= 6 and h >= 6:
				var c := Vector2i(w / 2, h / 2)
				var ring := Board.DIRS + Board.DIAGONALS
				var way_in: Vector2i = Board.DIRS[rng.randi_range(0, 3)]
				for d: Vector2i in ring:
					if d != way_in:
						set_down[c + d] = liquid if id == &"moat" or biome.ground != &"" else &"bookcase"
				if id == &"vault" or rng.randf() < 0.5:
					set_down[c] = &"chest"
		&"garden":
			for c: Vector2i in [Vector2i(1, 1), Vector2i(w - 2, 1), Vector2i(1, h - 2), Vector2i(w - 2, h - 2)]:
				set_down[c] = &"candles"
	_apply(b, r, o, set_down, rng)


static func _apply(b: Board, r: Board.Room, o: Vector2i, wanted: Dictionary[Vector2i, StringName], rng: RandomNumberGenerator) -> void:
	var done: Array[Vector2i] = []
	for at: Vector2i in wanted:
		var c := o + at
		if b.room_at(c) != r or not b.is_free(c) or b.props.has(c) or b.ground.has(c) or _near_door(b, r, c) or Board.steps(c, b.stairs) <= 1:
			continue
		_put(b, c, wanted[at])
		done.append(c)
	_shuffle(done, rng)
	while not connected(b) and not done.is_empty():
		var c: Vector2i = done.pop_back()
		_take(b, r, c, wanted[c - o])


static func _put(b: Board, c: Vector2i, what: StringName) -> void:
	if what == &"#":
		b.carve(c)
	elif what in [&"water", &"lava", &"pit", &"web"]:
		b.ground[c] = what
	else:
		b.props[c] = Board.Prop.new(what)


static func _take(b: Board, r: Board.Room, c: Vector2i, what: StringName) -> void:
	if what == &"#":
		b.uncarve(c, r)
	b.ground.erase(c)
	b.props.erase(c)


static func _arena(b: Board, r: Board.Room, plan: Plan, rng: RandomNumberGenerator) -> void:
	var w := r.rect.size.x
	var h := r.rect.size.y
	var set_down: Dictionary[Vector2i, StringName] = {}
	match plan.boss:
		&"ogre":
			# Gary's office: a desk, filing and a corner nobody should smoke in.
			for x in range(w / 2 - 1, w / 2 + 2):
				set_down[Vector2i(x, 2)] = &"table"
			for x: int in [1, 2, w - 3, w - 2]:
				set_down[Vector2i(x, 0)] = &"bookcase"
			for c: Vector2i in [Vector2i(2, h - 3), Vector2i(w - 3, h - 3)]:
				set_down[c] = &"#"
			for c: Vector2i in [Vector2i(0, h - 1), Vector2i(w - 1, h - 1), Vector2i(w - 1, 2)]:
				set_down[c] = &"keg"
			set_down[Vector2i(0, 2)] = &"cooler"
		&"slime_queen":
			# The canteen, under water. Puddles to zap, tables to throw.
			for c: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(w - 2, 1), Vector2i(w - 3, 1), Vector2i(w - 2, 2),
					Vector2i(1, h - 2), Vector2i(2, h - 2), Vector2i(w - 2, h - 2), Vector2i(w - 3, h - 2)]:
				set_down[c] = &"water"
			for x: int in [w / 2 - 2, w / 2 + 1]:
				set_down[Vector2i(x, h - 3)] = &"table"
				set_down[Vector2i(x + 1, h - 3)] = &"table"
			for x in range(w / 2 - 1, w / 2 + 2):
				set_down[Vector2i(x, 0)] = &"barrel"
			set_down[Vector2i(0, 0)] = &"mushroom"
			set_down[Vector2i(w - 1, 0)] = &"mushroom"
			set_down[Vector2i(0, h - 1)] = &"keg"
			set_down[Vector2i(w - 1, h - 1)] = &"keg"
		&"lich":
			# The server room. Unplug things.
			for c: Vector2i in [Vector2i(1, 1), Vector2i(w - 2, 1), Vector2i(1, h - 2)]:
				set_down[c] = &"server"
			for x: int in [3, w - 4]:
				for y in range(2, h - 2):
					if y != h / 2:
						set_down[Vector2i(x, y)] = &"bookcase"
			set_down[Vector2i(w - 1, h - 1)] = &"cooler"
			set_down[Vector2i(w / 2, 0)] = &"candles"
		&"dragon":
			# Pillars to hide behind, lava to be pushed into, and the budget.
			for c: Vector2i in [Vector2i(2, 2), Vector2i(w - 3, 2), Vector2i(2, h - 3), Vector2i(w - 3, h - 3)]:
				set_down[c] = &"#"
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(w - 1, 0), Vector2i(w - 2, 0), Vector2i(w - 1, 1),
					Vector2i(0, h - 1), Vector2i(1, h - 1), Vector2i(w - 1, h - 1), Vector2i(w - 2, h - 1)]:
				set_down[c] = &"lava"
			for i in 3:
				set_down[Vector2i(w / 2 - 1 + i, 0)] = &"hoard"
		_:
			# His side of the table: snacks, mugs and places where the board just ends.
			for c: Vector2i in [Vector2i(2, 2), Vector2i(w - 3, 2)]:
				set_down[c] = &"mug"
			for c: Vector2i in [Vector2i(w / 2 - 3, h - 3), Vector2i(w / 2 - 2, h - 3), Vector2i(w / 2 + 2, h - 3), Vector2i(w / 2 + 3, h - 3)]:
				set_down[c] = &"pit"
			for c: Vector2i in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
				set_down[c] = &"keg"
			for c: Vector2i in [Vector2i(1, h / 2), Vector2i(w - 2, h / 2)]:
				set_down[c] = &"brazier"
	_apply(b, r, r.rect.position, set_down, rng)


static func _traps(b: Board, r: Board.Room, plan: Plan, rng: RandomNumberGenerator) -> void:
	if r.kind == &"boss":
		return
	var chance := 0.35 + plan.depth * 0.05
	if plan.twist == &"traps":
		chance = 1.6
	while rng.randf() < chance:
		var c := _any(b.free_cells(r), rng)
		if b.free_cells(r).size() < 8:
			break
		if not _near_door(b, r, c) and Board.steps(c, b.stairs) > 1 and not b.ground.has(c):
			# A spotted trap blocks the way, so it must never be the only way.
			b.traps[c] = Board.Trap.new()
			if not connected(b):
				b.traps.erase(c)
		chance *= 0.5


static func _ground(b: Board, r: Board.Room, c: Vector2i, kind: StringName) -> void:
	if not b.ground.has(c) and not b.props.has(c) and not b.traps.has(c) and not _near_door(b, r, c) and c != b.stairs:
		b.ground[c] = kind


static func _any(cells: Array[Vector2i], rng: RandomNumberGenerator) -> Vector2i:
	return cells[rng.randi_range(0, cells.size() - 1)]


static func _middle(b: Board, r: Board.Room) -> Vector2i:
	var cells := b.free_cells(r).filter(func(c: Vector2i) -> bool: return not _near_door(b, r, c))
	var centre := Vector2(r.rect.get_center())
	var best: Vector2i = cells[0]
	for c: Vector2i in cells:
		if Vector2(c).distance_squared_to(centre) < Vector2(best).distance_squared_to(centre):
			best = c
	return best


static func _scatter(b: Board, r: Board.Room, kinds: Array[StringName], rng: RandomNumberGenerator) -> void:
	for kind in kinds:
		_place(b, r, kind, rng)


static func _place(b: Board, r: Board.Room, kind: StringName, rng: RandomNumberGenerator) -> bool:
	var against_wall := kind in [&"bookcase", &"rack", &"tomb", &"chest", &"pipe", &"cooler"]
	for attempt in 30:
		var c := Vector2i(
			rng.randi_range(r.rect.position.x, r.rect.end.x - 1),
			rng.randi_range(r.rect.position.y, r.rect.end.y - 1))
		if against_wall and attempt < 20:
			c.y = r.rect.position.y
			while b.room_at(c) != r and c.y < r.rect.end.y:
				c.y += 1
		if not b.is_free(c) or b.room_at(c) != r or b.props.has(c) or b.traps.has(c) or b.ground.has(c) or _near_door(b, r, c) or Board.steps(c, b.stairs) <= 1:
			continue
		b.props[c] = Board.Prop.new(kind)
		if connected(b) and _touchable(b):
			return true
		b.props.erase(c)
	return false


## Things you have to walk up to must have a free square beside them.
static func _touchable(b: Board) -> bool:
	for c: Vector2i in b.props:
		if b.props[c].kind in [&"chest", &"event", &"seal", &"idol", &"fountain", &"reliquary"]:
			if not Board.DIRS.any(func(d: Vector2i) -> bool: return b.is_free(c + d) and not b.traps.has(c + d)):
				return false
	return true


## Every room must hold together on its own, with nothing in front of its doors, so a fight
## never ends up split across two sides of a river. The doors take care of the rest.
static func connected(b: Board) -> bool:
	for r in b.rooms:
		var cells := b.room_cells(r).filter(func(c: Vector2i) -> bool: return _open(b, c))
		if cells.is_empty():
			return false
		var reached := b.flood(cells[0], 9999, func(c: Vector2i) -> bool: return _open(b, c) and b.room_at(c) == r)
		if reached.size() != cells.size():
			return false
		for d in r.doors:
			if not Board.DIRS.any(func(dir: Vector2i) -> bool: return reached.has(d + dir)):
				return false
	return true


static func _open(b: Board, c: Vector2i) -> bool:
	var t := b.tile(c)
	return t == Board.Tile.DOOR or t == Board.Tile.SECRET or (b.walkable(c) and c != b.stairs and not b.traps.has(c))


# --- Monsters ---------------------------------------------------------------------------------

static func _populate(b: Board, plan: Plan, rng: RandomNumberGenerator) -> void:
	var id := 100
	for r in b.rooms:
		if r.kind in [&"start", &"secret", &"event"]:
			continue
		var budget := room_budget(plan.depth, plan.difficulty, plan.party) * rng.randf_range(0.8, 1.2) * plan.crowd
		if r.kind == &"treasure" or r.kind == &"shrine":
			budget *= 0.6
		if r.kind == &"boss":
			budget *= 0.45
			var boss := make_monster(plan.boss, id, plan, rng)
			id += 1
			_stand(b, boss, _middle(b, r))
		for kind in squad(plan, budget, rng):
			var cells := b.free_cells(r)
			if cells.size() < 6:
				break
			var spots := cells.filter(func(c: Vector2i) -> bool: return not _near_door(b, r, c) and not b.ground.has(c))
			if spots.is_empty():
				spots = cells
			_stand(b, make_monster(kind, id, plan, rng), _post(b, r, kind, spots, rng))
			id += 1
	_promote(b, plan, rng)


## Which monsters a budget buys: one group that belongs together, then whoever still fits.
static func squad(plan: Plan, budget: float, rng: RandomNumberGenerator) -> Array[StringName]:
	var biome := Places.biomes[plan.biome]
	var out: Array[StringName] = []
	var allowed := func(kind: StringName) -> bool: return Defs.monsters[kind].min_floor <= plan.depth
	var teams: Array[Array] = []
	for team in biome.squads:
		var cost := 0.0
		for kind: StringName in team:
			cost += Defs.monsters[kind].cost
		if cost <= budget + 0.6 and team.all(allowed):
			teams.append(team)
	if not teams.is_empty() and rng.randf() < 0.75:
		for kind: StringName in teams[rng.randi_range(0, teams.size() - 1)]:
			out.append(kind)
			budget -= Defs.monsters[kind].cost
	while budget > 0.4:
		var options: Array[StringName] = []
		for kind in biome.monsters:
			if allowed.call(kind) and Defs.monsters[kind].cost <= budget + 0.5:
				options.append(kind)
		if options.is_empty():
			break
		var pick := options[rng.randi_range(0, options.size() - 1)]
		# Lean towards newer monsters as the party goes deeper.
		var other := options[rng.randi_range(0, options.size() - 1)]
		if Defs.monsters[other].min_floor > Defs.monsters[pick].min_floor and rng.randf() < 0.6:
			pick = other
		budget -= Defs.monsters[pick].cost
		out.append(pick)
	return out


## Shooters stand at the back, everyone else wherever.
static func _post(b: Board, r: Board.Room, kind: StringName, spots: Array[Vector2i], rng: RandomNumberGenerator) -> Vector2i:
	if Defs.monsters[kind].shape not in [Defs.Shape.ROOK, Defs.Shape.QUEEN]:
		return _any(spots, rng)
	var best := spots[0]
	var most := -1
	for c in spots:
		var near := 99
		for d in r.doors:
			near = mini(near, Board.steps(c, d))
		near = near * 2 + rng.randi_range(0, 3)
		if near > most:
			most = near
			best = c
	return best


## Turns some ordinary monsters into elites.
static func _promote(b: Board, plan: Plan, rng: RandomNumberGenerator) -> void:
	var count := plan.elites
	if plan.depth >= 2 and plan.objective != &"boss":
		count += 1 if rng.randf() < 0.35 + plan.depth * 0.06 else 0
	var ranks: Array[Unit] = []
	for u: Unit in b.units.values():
		if not u.is_boss():
			ranks.append(u)
	_shuffle(ranks, rng)
	for i in mini(count, ranks.size()):
		ranks[i].promote(Unit.AFFIXES.keys()[rng.randi_range(0, Unit.AFFIXES.size() - 1)])


static func room_budget(depth: int, difficulty: int, party: int) -> float:
	var scale := [0.0, 0.95, 1.12, 1.35][difficulty] as float
	return (2.7 + depth * 0.35) * scale * (0.14 + party * 0.3)


static func make_monster(kind: StringName, id: int, plan: Plan, rng: RandomNumberGenerator) -> Unit:
	var u := Unit.monster(kind, id)
	if u.is_boss():
		u.base_hp = roundi(u.base_hp * (0.16 + plan.party * 0.32) * [0.0, 0.95, 1.25, 1.55][plan.difficulty] * (1.25 if plan.grudge >= 4 else 1.0))
	var laps := maxi(0, plan.depth - Defs.LAST_FLOOR)
	u.base_hp += laps / 2
	u.base_atk += laps / 3
	if not u.is_boss() and kind != &"slimelet":
		# Fewer, tougher monsters as the party improves, so deep floors don't drag.
		u.base_hp += (plan.depth * [0, 3, 3, 4][plan.difficulty] + 1) / 4
		u.base_atk += plan.depth * [0, 4, 5, 6][plan.difficulty] / 15
		u.base_def += plan.depth * [0, 1, 1, 1][plan.difficulty] / 3
		if plan.grudge >= 6: u.base_hp += 1
	u.hp = u.base_hp
	if not u.is_boss():
		u.title = "%s the %s" % [Lore.NAMES[rng.randi_range(0, Lore.NAMES.size() - 1)], u.title.to_lower()]
		u.bio = Lore.BIOS[rng.randi_range(0, Lore.BIOS.size() - 1)]
	return u


static func _stand(b: Board, u: Unit, c: Vector2i) -> void:
	u.pos = c
	b.units[c] = u


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held: Variant = list[i]
		list[i] = list[j]
		list[j] = held
