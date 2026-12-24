class_name Minds
## What each monster does on its turn. Everything here plays by the same rules as the heroes,
## except Zargon, who doesn't.

const BREATH := "Budget review"
const SHOOTERS: Array[Defs.Shape] = [Defs.Shape.ROOK, Defs.Shape.QUEEN]


static func act(d: Dungeon, m: Unit) -> void:
	if d.heroes().is_empty():
		return
	var busy := false
	match m.kind:
		&"shaman": busy = await _shaman(d, m)
		&"spider": busy = await _spider(d, m)
		&"necromancer": busy = await _necromancer(d, m)
		&"bomber":
			await _bomber(d, m)
			return
		&"ogre": busy = await _ogre(d, m)
		&"dragon": busy = await _dragon(d, m)
		&"slime_queen": busy = await _slime_queen(d, m)
		&"lich": busy = await _lich(d, m)
		&"zargon":
			await _zargon(d, m)
			return
	if not busy:
		await _fight(d, m)


## Walk to the best square and hit someone. Returns true if it attacked.
static func _fight(d: Dungeon, m: Unit, bonus: int = 0) -> bool:
	m.move_left = d.move_of(m)
	var bully := _bully(d, m)
	var target := _pick(d, m, m.pos, bully)
	# Half the time they panic and stay put, so nobody gets chased around a room forever.
	var cornered := target != null and m.shape in SHOOTERS and Board.steps(m.pos, target.pos) < 3 and d.rng.randf() < 0.5
	if target == null or cornered or d._hates(m, m.pos):
		var to := _best_stand(d, m, bully)
		if to != m.pos:
			await d.walk(m, Board.trace(d.reach(m), to))
		if not m.alive:
			return false
		target = _pick(d, m, m.pos, bully)
	if target == null:
		return false
	await d.strike(m, target, bonus)
	if m.kind == &"bat" and m.alive:
		await _flit(d, m)
	return true


## A hero this monster has to go for: a dwarf standing fast or a bard who said something.
static func _bully(d: Dungeon, m: Unit) -> Unit:
	if m.has_status(&"mocked") and m.mocked_by and m.mocked_by.alive and not m.mocked_by.has_status(&"hidden"):
		return m.mocked_by
	for h in d.heroes():
		if h.has_status(&"guard") and Board.distance(h.pos, m.pos) <= Defs.abilities[&"taunt"].reach:
			return h
	return null


static func _pick(d: Dungeon, m: Unit, from: Vector2i, bully: Unit) -> Unit:
	var best: Unit = null
	for c in d.targets(m, from):
		var h := d.board.units[c]
		if h == bully:
			return h
		# Nobody ever remembers Kevin.
		if best == null or (best.kind == &"kevin" and h.kind != &"kevin") or (h.hp < best.hp and h.kind != &"kevin"):
			best = h
	return best


## The reachable square with the best attack, or the one closest to a hero.
static func _best_stand(d: Dungeon, m: Unit, bully: Unit) -> Vector2i:
	var tree := d.reach(m)
	var best := m.pos
	var best_score := -INF
	var ways: Array[Dictionary] = []
	for h in d.heroes():
		if (bully == null or h == bully) and not h.has_status(&"hidden"):
			ways.append(_distances(d, h.pos))
	var burning := d.danger()
	for c in tree:
		if c != m.pos and not d.can_stop(m, c):
			continue
		var score := 0.0
		var prey := _pick(d, m, c, bully)
		if prey:
			score = 100.0 - prey.hp - (20.0 if prey.kind == &"kevin" else 0.0)
			if m.shape in SHOOTERS:
				score += mini(Board.steps(c, prey.pos), 5) * 2.0
			else:
				score -= Board.trace(tree, c).size() * 0.1
			if d.board.is_wet(c):
				score -= 0.5
		elif not ways.is_empty():
			var nearest := 999
			for w in ways:
				nearest = mini(nearest, w.get(c, 999))
			score = -float(nearest)
		else:
			score = -float(Board.steps(c, m.pos))
		if d._hates(m, c) or (c in burning and not m.is_boss()):
			score -= 60.0
		if score > best_score:
			best_score = score
			best = c
	return best


## Walking distances from a square, ignoring units. Kept for the length of one Zargon turn.
static func _distances(d: Dungeon, from: Vector2i) -> Dictionary:
	if d.walk_maps.has(from):
		return d.walk_maps[from]
	var out := {from: 0}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		for c in frontier:
			for dir in Board.DIRS:
				if not out.has(c + dir) and d.board.walkable(c + dir) and c + dir != d.board.stairs:
					out[c + dir] = out[c] + 1
					next.append(c + dir)
		frontier = next
	d.walk_maps[from] = out
	return out


static func _nearest(d: Dungeon, m: Unit) -> Unit:
	var best: Unit = null
	for h in d.heroes():
		if not h.has_status(&"hidden") and (best == null or Board.steps(h.pos, m.pos) < Board.steps(best.pos, m.pos)):
			best = h
	return best


static func _sees(d: Dungeon, m: Unit, u: Unit, far: int) -> bool:
	return Board.distance(m.pos, u.pos) <= mini(far, d.sight()) and d.board.sees(m.pos, u.pos)


# --- One monster at a time ----------------------------------------------------

static func _flit(d: Dungeon, m: Unit) -> void:
	m.move_left = 4
	var tree := d.reach(m)
	var options: Array[Vector2i] = []
	for c in tree:
		if d.can_stop(m, c) and Board.steps(c, m.pos) >= 2 and not d._hates(m, c):
			options.append(c)
	if not options.is_empty():
		await d.walk(m, Board.trace(tree, options[d.rng.randi_range(0, options.size() - 1)]))


static func _shaman(d: Dungeon, m: Unit) -> bool:
	var hurt: Unit = null
	for other in d.awake_monsters():
		if other == m and m.cooldowns.get(&"self_care", 0) > 0:
			continue
		if other.hp < other.max_hp() and _sees(d, m, other, 6):
			if hurt == null or other.max_hp() - other.hp > hurt.max_hp() - hurt.hp:
				hurt = other
	if hurt:
		if hurt == m:
			m.cooldowns[&"self_care"] = 2  # Every turn would keep her alive forever against a weak hero.
		await d.view.play(&"cast", {"unit": m, "cell": hurt.pos, "style": &"heal"})
		await d.note("%s patches up %s." % [m.title, hurt.title if hurt != m else "nobody but %s" % m.title.get_slice(" ", 0)])
		await d.heal(hurt, 2)
		return true
	for h in d.heroes():
		if not h.has_status(&"hexed") and not h.has_status(&"hidden") and _sees(d, m, h, 6) and d.rng.randf() < 0.6:
			await d.view.play(&"cast", {"unit": m, "cell": h.pos, "style": &"hex"})
			await d.note("%s hexes the %s: 1 fewer die on the next attack." % [m.title, h.title])
			await d.set_status(h, &"hexed", 3)
			return true
	return false


static func _spider(d: Dungeon, m: Unit) -> bool:
	if m.cooldowns.get(&"web", 0) > 0:
		return false
	for h in d.heroes():
		var far := Board.distance(m.pos, h.pos)
		if far >= 2 and d.webs_hold(h) and not h.has_status(&"rooted") and not h.has_status(&"hidden") and _sees(d, m, h, 5):
			m.cooldowns[&"web"] = 3
			await d.view.play(&"cast", {"unit": m, "cell": h.pos, "style": &"web"})
			await d.note("%s webs the %s to the floor." % [m.title, h.title])
			await d.set_status(h, &"rooted", 2)
			return false  # Spitting leaves plenty of time to run over and bite.
	return false


static func _necromancer(d: Dungeon, m: Unit) -> bool:
	if m.cooldowns.get(&"raise", 0) > 0:
		return false
	for i in range(d.slain.size() - 1, -1, -1):
		var u := d.slain[i]
		if can_return(d, u) and u.kind != &"necromancer" and _sees(d, m, u, 7):
			m.cooldowns[&"raise"] = 3
			await d.view.play(&"cast", {"unit": m, "cell": u.pos, "style": &"raise"})
			await d.note("%s tells %s to get back to work." % [m.title, u.title])
			await get_up(d, u, ceili(u.max_hp() / 2.0))
			return true
	return false


## Whether a dead monster could plausibly stand back up where it fell.
static func can_return(d: Dungeon, u: Unit) -> bool:
	return not u.alive and not u.is_boss() and not u.used.has(&"gone") and u.kind not in [&"slime", &"slimelet", &"bomber", &"mimic"] and d.board.revealed(u.pos) and d.board.is_free(u.pos)


static func get_up(d: Dungeon, u: Unit, hp: int) -> void:
	d.slain.erase(u)
	u.alive = true
	u.hp = hp
	u.used[&"raised"] = true
	u.status.clear()
	d.board.units[u.pos] = u
	await d.view.play(&"spawn", {"unit": u})


static func _bomber(d: Dungeon, m: Unit) -> void:
	m.move_left = d.move_of(m)
	var near := func() -> bool:
		return d.heroes().any(func(h: Unit) -> bool: return not h.has_status(&"hidden") and Board.distance(h.pos, m.pos) <= 1)
	if not near.call():
		var to := _best_stand(d, m, _bully(d, m))
		if to != m.pos:
			await d.walk(m, Board.trace(d.reach(m), to))
	if m.alive and near.call():
		await d.note("%s lights the fuse. Push it, kill it from far away, or leave." % m.title)
		await d.telegraph(m, Dungeon.blast_cells(m.pos), 3, "Fuse", true)


# --- Bosses ---------------------------------------------------------------------

static func _ogre(d: Dungeon, m: Unit) -> bool:
	var victim := _nearest(d, m)
	if victim == null:
		return true
	if d.round_number % 3 == 2:
		await d.telegraph(m, Dungeon.blast_cells(victim.pos), 4, "Slam")
		await d.note("Gary winds up. Get out of the red squares.")
		return true
	if not await _fight(d, m) and m.alive and _sees(d, m, victim, 8):
		await d.view.play(&"throw", {"unit": m, "from": m.pos, "cell": victim.pos, "kind": &"crate"})
		await d.note("Gary can't reach the %s, so he throws his chair." % victim.title)
		await d.strike(m, victim, 0, 2)
	return true


static func _slime_queen(d: Dungeon, m: Unit) -> bool:
	var victim := _nearest(d, m)
	if victim == null:
		return true
	if d.round_number % 3 == 2:
		await d.telegraph(m, Dungeon.blast_cells(victim.pos), 4, "Bellyflop")
		await d.note("Doris climbs on a table. Get out of the red squares.")
		return true
	return false


static func _lich(d: Dungeon, m: Unit) -> bool:
	var victim := _nearest(d, m)
	if victim == null:
		return true
	match d.round_number % 3:
		1:
			var cross: Array[Vector2i] = []
			for dir in Board.DIRS:
				var c := victim.pos
				while not d.board.opaque(c) and d.board.revealed(c) and Board.steps(c, victim.pos) <= 6:
					if c != m.pos and c not in cross:
						cross.append(c)
					c += dir
			await d.telegraph(m, cross, 3, "Forced update")
			await d.note("Nigel pushes an update to the %s. Get out of the red squares." % victim.title)
			return true
		2:
			if d.awake_monsters().size() < 4:
				await d.view.play(&"cast", {"unit": m, "cell": m.pos, "style": &"raise"})
				await d.note("Nigel opens two new tickets. They have swords.")
				for i in 2:
					await d.spawn(&"skeleton", d.spot_near(m.pos, 1))
				return true
	# He doesn't like people at his desk.
	if _crowd(d, m.pos) <= 2:
		var far := m.pos
		var room := d.board.room_at(m.pos)
		if room:
			for c in d.board.free_cells(room):
				if not d.board.is_nasty(c) and _crowd(d, c) > _crowd(d, far):
					far = c
		if far != m.pos:
			await d.teleport(m, far)
	return false


static func _dragon(d: Dungeon, m: Unit) -> bool:
	var victim := _nearest(d, m)
	if victim == null:
		return true
	match d.round_number % 3:
		1:
			var gap := victim.pos - m.pos
			var dir := Vector2i(signi(gap.x), 0) if absi(gap.x) >= absi(gap.y) else Vector2i(0, signi(gap.y))
			var side := Vector2i(dir.y, dir.x)
			var lane: Array[Vector2i] = []
			for i: int in [-1, 0, 1]:
				var c := m.pos + side * i
				while not d.board.opaque(c) and d.board.revealed(c):
					if c != m.pos:
						lane.append(c)
					c += dir
			await d.telegraph(m, lane, 4, BREATH)
			await d.note("Brenda breathes in. Get out of the lane, or behind a pillar.")
			return true
		0:
			var close := d.heroes().filter(func(h: Unit) -> bool: return Board.distance(h.pos, m.pos) <= 1)
			if close.size() >= 2 or (close.size() == 1 and m.used.has(&"half")):
				await d.view.play(&"sweep", {"unit": m})
				await d.note("Brenda turns around. Her tail clears the desk.")
				for h: Unit in close:
					if h.alive:
						await d.strike(m, h, 0, 3)
					if h.alive:
						await d.push(h, (h.pos - m.pos).sign(), 2, 1, m)
				return true
	await _fight(d, m, 1 if m.used.has(&"half") else 0)
	return true


static func _zargon(d: Dungeon, m: Unit) -> void:
	# He keeps his distance, blinks around the room and draws lines across the board.
	var room := d.board.room_at(m.pos)
	if room == null:
		room = d.board.rooms[0]
	var cells := d.board.free_cells(room).filter(func(c: Vector2i) -> bool: return not d.board.is_nasty(c))
	if d.round_number % 2 == 0 and not cells.is_empty():
		var far: Vector2i = cells[0]
		var most := -1
		for c: Vector2i in cells:
			var near := 99
			for h in d.heroes():
				near = mini(near, Board.steps(h.pos, c))
			near += d.rng.randi_range(0, 2)
			if near > most:
				most = near
				far = c
		await d.teleport(m, far)
	await _fight(d, m, 1 if m.used.has(&"half") else 0)
	if d.result != Dungeon.Result.PLAYING or not m.alive or d.round_number % 2 == 0:
		return
	var h := d.heroes()[d.rng.randi_range(0, d.heroes().size() - 1)]
	var line: Array[Vector2i] = []
	var horizontal := d.rng.randf() < 0.5
	for c in d.board.room_cells(d.board.room_at(h.pos) if d.board.room_at(h.pos) else room):
		if (horizontal and c.y == h.pos.y) or (not horizontal and c.x == h.pos.x):
			line.append(c)
	if m.used.has(&"half"):
		for c in Dungeon.blast_cells(h.pos):
			if c not in line:
				line.append(c)
	await d.telegraph(m, line, 3, "Ruler of doom")
	await d.note("Zargon reaches for the ruler. Get out of the red squares.")


## Every boss has a second page.
static func half_health(d: Dungeon, m: Unit) -> void:
	match m.kind:
		&"ogre":
			m.base_atk += 1
			m.base_move += 2
			await d.view.play(&"status", {"unit": m, "status": &"rage"})
			await d.note("Gary takes off his tie. 1 more attack die, 2 more move.")
			await d.say(&"ogre_half")
		&"dragon":
			await d.say(&"dragon_half")
			await d.note("Brenda takes off and sets fire to the edges of the room.")
			var room := d.board.room_at(m.pos)
			if room == null:
				return
			for c in d.board.room_cells(room):
				if c.x == room.rect.position.x or c.x == room.rect.end.x - 1 or c.y == room.rect.position.y or c.y == room.rect.end.y - 1:
					await d.ignite(c, 4)
			if not m.alive or d.result != Dungeon.Result.PLAYING:
				return
			var far := m.pos
			for c in d.board.free_cells(room):
				if not d.board.is_nasty(c) and _crowd(d, c) > _crowd(d, far):
					far = c
			if far != m.pos:
				await d.teleport(m, far)
			await d.spawn(&"imp", d.spot_near(m.pos, 1))
		&"slime_queen":
			m.base_move += 2
			await d.say(&"slime_queen_half")
			await d.note("Doris splits. Two slimes, and she moves 2 squares further.")
			for i in 2:
				await d.spawn(&"slime", d.spot_near(m.pos, 1))
		&"lich":
			await d.say(&"lich_half")
			await d.note("Nigel resets everyone's password. No abilities for 2 turns.")
			for h in d.heroes():
				for id in h.abilities():
					h.cooldowns[id] = maxi(2, h.cooldowns.get(id, 0))
				await d.set_status(h, &"hexed", 1)
		&"zargon":
			await d.say(&"zargon_half")
			await _flip_table(d, m)


static func _crowd(d: Dungeon, c: Vector2i) -> int:
	var near := 99
	for h in d.heroes():
		near = mini(near, Board.steps(h.pos, c))
	return near


static func _flip_table(d: Dungeon, m: Unit) -> void:
	await d.view.play(&"flip", {})
	var room := d.board.room_at(m.pos)
	if room == null:
		return
	for c in d.board.room_cells(room):
		if d.board.props.has(c) and d.board.props[c].blocks and d.board.props[c].kind not in Dungeon.TOUCHABLE:
			d.board.props.erase(c)
			await d.view.play(&"prop_gone", {"cell": c})
	for u: Unit in d.heroes():
		if d.board.room_at(u.pos) == room:
			var cells := d.board.free_cells(room).filter(func(c: Vector2i) -> bool: return not d.board.is_nasty(c))
			if not cells.is_empty():
				await d.teleport(u, cells[d.rng.randi_range(0, cells.size() - 1)])
	for i in 2:
		await d.spawn(d.common_monster(), d.spot_near(m.pos, 1))
