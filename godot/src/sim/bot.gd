class_name Bot
## Plays the game badly but legally. The tests use it to find crashes and check balance.

const SELF_CAST: Array[StringName] = [&"taunt", &"vanish", &"ballad"]


## Answers questions the way a careful player might.
class Mind extends Presenter:
	var run: Run
	var rng := RandomNumberGenerator.new()

	func _init(p_run: Run) -> void:
		run = p_run
		rng.seed = p_run.seed_value

	func ask(question: StringName, _data: Dictionary) -> bool:
		match question:
			&"reroll_defence": return true
			&"object": return run.fate >= 3
		return run.fate >= 4

	func choose(event: StringName, hero: Unit) -> int:
		var open: Array[int] = []
		for i in Events.all[event].choices.size():
			if Events.block(event, i, run, hero) == "":
				open.append(i)
		return open[rng.randi_range(0, open.size() - 1)]


static func play_floor(d: Dungeon) -> void:
	await d.begin()
	var guard := 0
	var declined: Array[Vector2i] = []
	while d.result == Dungeon.Result.PLAYING and guard < 400:
		guard += 1
		if d.alarm:
			await _flee(d)
		elif d.in_combat:
			for h in d.heroes():
				if d.result == Dungeon.Result.PLAYING and h.alive and d.in_combat:
					await _fight(d, h)
			if d.in_combat and d.result == Dungeon.Result.PLAYING:
				await d.end_turn()
		elif not await _explore(d, declined):
			return


static func _explore(d: Dungeon, declined: Array[Vector2i]) -> bool:
	for h in d.heroes():
		while h.hp <= h.max_hp() - 4 and &"healing" in d.run.potions:
			await d.drink(h, d.run.potions.find(&"healing"))
		if h.kind == &"wizard" and d.ability_block(h, &"mend") == "":
			for c in d.ability_cells(h, &"mend"):
				return await d.use_ability(h, &"mend", c)
	var idol := Vector2i(-1, -1)
	for h in d.heroes():
		if d.search_block(h) == "":
			return await d.search(h)
		for c: Vector2i in d.board.props:
			if c in declined or not d.interactable(c) or d.approach(h, c).x < 0:
				continue
			match d.board.props[c].kind:
				&"fountain":
					if d.heroes().all(func(o: Unit) -> bool: return o.hp > o.max_hp() - 2):
						continue
				&"idol":
					idol = c
					continue
				&"event":
					declined.append(c)
			return await d.interact(h, c)
		for y in d.board.size.y:
			for x in d.board.size.x:
				var c := Vector2i(x, y)
				if d.board.tile(c) == Board.Tile.DOOR and d.board.revealed(c) and d.approach(h, c).x >= 0:
					return await d.interact(h, c)
	for h in d.heroes():
		if idol.x >= 0 and d.approach(h, idol).x >= 0:
			return await d.interact(h, idol)
		if d.stairs_open and d.approach(h, d.board.stairs).x >= 0:
			return await d.interact(h, d.board.stairs)
	return false


## The idol is loose: run home, hit whatever is in the way.
static func _flee(d: Dungeon) -> void:
	for h in d.heroes():
		if d.result != Dungeon.Result.PLAYING:
			return
		if not h.alive:
			continue
		if d.approach(h, d.board.stairs).x >= 0:
			await d.interact(h, d.board.stairs)
			return
		var tree := d.reach(h)
		var ways := Minds._distances(d, _doormat(d))
		var best := h.pos
		for c in tree:
			if d.can_stop(h, c) and ways.get(c, 999) < ways.get(best, 999):
				best = c
		if best != h.pos:
			await d.move_hero(h, best)
		if h.alive and not h.acted and d.result == Dungeon.Result.PLAYING:
			var hits := d.targets(h, h.pos)
			if not hits.is_empty():
				await d.attack(h, hits[0])
	if d.in_combat and d.result == Dungeon.Result.PLAYING:
		await d.end_turn()


static func _doormat(d: Dungeon) -> Vector2i:
	for dir in Board.DIRS:
		if d.board.walkable(d.board.stairs + dir):
			return d.board.stairs + dir
	return d.board.stairs


static func _fight(d: Dungeon, h: Unit) -> void:
	if h.hp <= 2 and &"healing" in d.run.potions:
		await d.drink(h, d.run.potions.find(&"healing"))
	if h.kind == &"wizard" and d.ability_block(h, &"mend") == "":
		for c in d.ability_cells(h, &"mend"):
			if d.board.units[c].hp <= 3:
				await d.use_ability(h, &"mend", c)
				break
	if h.kind == &"bard" and d.ability_block(h, &"ballad") == "":
		await d.use_ability(h, &"ballad", h.pos)
	for id: StringName in [&"march", &"gust", &"plant"]:
		if id in h.abilities() and d.ability_block(h, id) == "" and (id != &"gust" or d.rng.randf() < 0.5):
			var cells := d.ability_cells(h, id)
			await d.use_ability(h, id, cells[-1])
	if d.boss() and d.boss().kind == &"lich" and not h.acted:
		var plug := d._server()
		if plug.x >= 0 and d.approach(h, plug).x >= 0:
			await d.interact(h, plug)
	for id: StringName in [&"fireball", &"bomb", &"freeze"]:
		if id in h.abilities() and d.ability_block(h, id) == "":
			for c in d.ability_cells(h, id):
				var score := 0
				for n in Dungeon.blast_cells(c):
					var u: Unit = d.board.units.get(n)
					if u: score += -3 if u.is_hero else (1 if u.awake else 0)
				if score >= 2:
					await d.use_ability(h, id, c)
					break
	if h.acted or d.result != Dungeon.Result.PLAYING or not h.alive:
		await _finish(d, h)
		return
	await _step(d, h)
	if d.result != Dungeon.Result.PLAYING or not h.alive:
		return
	if await _drop(d, h):
		return
	for id in h.abilities():
		if h.acted or not h.alive or d.ability_block(h, id) != "" or id in [&"swap", &"mend", &"fireball", &"bomb", &"ballad", &"freeze", &"march", &"gust", &"plant", &"leap"]:
			continue
		var cells := d.ability_cells(h, id)
		var worth := false
		match id:
			&"cleave", &"volley", &"knives", &"crescendo": worth = cells.size() >= 2
			&"pin", &"charge", &"shadowstep", &"throw", &"clock_out", &"flurry", &"rob", &"throw_out", &"meeting": worth = true
			&"heckle": worth = d.targets(h, h.pos).is_empty() and h.hp > 3
			&"encore": worth = d.targets(h, h.pos).is_empty()
			&"taunt": worth = h.hp > 4 and d.targets(h, h.pos).is_empty()
		if worth:
			await d.use_ability(h, id, cells[0])
	for i in 2:
		if d.result != Dungeon.Result.PLAYING or not h.alive:
			return
		var hits := d.targets(h, h.pos).filter(func(t: Vector2i) -> bool: return d.board.units.has(t))
		if not h.acted and not hits.is_empty():
			hits.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return d.board.units[a].hp < d.board.units[b].hp)
			await d.attack(h, hits[0])
	await _finish(d, h)


## Things to do after acting: hide, or get out of the red.
static func _finish(d: Dungeon, h: Unit) -> void:
	if d.result != Dungeon.Result.PLAYING or not h.alive or not d.in_combat:
		return
	if h.kind == &"rogue" and d.ability_block(h, &"vanish") == "":
		await d.use_ability(h, &"vanish", h.pos)
	if h.pos in d.danger() or d.board.fires.has(h.pos):
		await _step(d, h)


## Shoving someone into a hole beats any number of dice.
static func _drop(d: Dungeon, h: Unit) -> bool:
	if h.acted:
		return false
	for c in d.ability_cells(h, &"shove"):
		if d.board.is_hole(c + (c - h.pos)):
			return await d.use_ability(h, &"shove", c)
	return false


static func _step(d: Dungeon, h: Unit) -> void:
	var tree := d.reach(h)
	var danger := d.danger()
	var best := h.pos
	var best_score := -999.0
	var ways := d.awake_monsters().map(func(m: Unit) -> Dictionary: return Minds._distances(d, m.pos))
	for c in tree:
		if c != h.pos and not d.can_stop(h, c):
			continue
		var hits := d.targets(h, c).filter(func(t: Vector2i) -> bool: return d.board.units.has(t))
		var near := 99
		for w in ways: near = mini(near, w.get(c, 99))
		var score := (50.0 if not hits.is_empty() and not h.acted else 0.0) - near * (1.0 if hits.is_empty() else -0.5)
		if c in danger: score -= 80.0
		if d._hates(h, c): score -= 60.0
		if score > best_score:
			best_score = score
			best = c
	if best != h.pos:
		await d.move_hero(h, best)


## Spends gold and picks upgrades between floors. Takes the first thing on offer.
static func camp(run: Run) -> void:
	run.camp_rest()
	if not run.claim_reward():
		match run.route.reward:
			&"relic", &"boss":
				var options := run.relic_options(run.rng_for("reward"), 3)
				if not options.is_empty(): run.add_relic(options[0])
			&"gear": run.receive_gear(run.gear_options(run.rng_for("reward"), 3)[0], null)
			&"boon": _train(run, "reward")
	for i in 2:
		_train(run, "boon%d" % i)
	for h in run.heroes:
		if run.can_revive(h) and run.gold >= run.revive_price():
			run.gold -= run.revive_price()
			h.alive = true
			h.hp = ceili(h.max_hp() / 2.0)
	for item in run.shop_stock(run.rng_for("shop")):
		if run.gold >= int(item["price"]):
			match item["type"]:
				&"relic":
					run.gold -= int(item["price"])
					run.add_relic(item["id"])
				&"gear":
					run.gold -= int(item["price"])
					run.receive_gear(item["id"], null)
				&"potion":
					if item["id"] == &"healing" and run.add_potion(&"healing"):
						run.gold -= int(item["price"])
	var doors := run.next_routes()
	run.travel(doors[run.rng_for("door").randi_range(0, doors.size() - 1)])


static func _train(run: Run, purpose: String) -> void:
	var cards := run.boon_choices(run.rng_for(purpose))
	if not cards.is_empty():
		run.take_boon(cards[0]["hero"], cards[0]["boon"])
