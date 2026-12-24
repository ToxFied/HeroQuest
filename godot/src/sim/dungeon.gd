class_name Dungeon
extends RefCounted
## Rules for one floor. Every action changes the state, then awaits the presenter.
## Monster turns live in Minds, Zargon's cheating in Cheats.

const ANY_DISTANCE := 9999
const FREE: Array[StringName] = [&"swap", &"vanish", &"ballad", &"plant", &"leap", &"gust", &"rob", &"march"]  ## Abilities that don't use the action.
const THROWABLE: Array[StringName] = [&"crate", &"barrel", &"keg", &"table", &"statue", &"urn", &"mug", &"candles", &"rack", &"anvil", &"globe", &"mushroom", &"bookcase", &"cooler", &"pipe"]
const BURNS: Array[StringName] = [&"crate", &"barrel", &"bookcase", &"table", &"server"]
const LOUD: Array[StringName] = [&"taunt", &"vanish", &"ballad", &"plant", &"leap", &"march"]  ## Pointless with nobody around.
const TOUCHABLE: Array[StringName] = [&"chest", &"fountain", &"event", &"seal", &"idol", &"reliquary", &"server"]

enum Result { PLAYING, CLEARED, LOST }

class Telegraph:
	var source: Unit
	var dice: int
	var title: String
	var follows := false  ## Moves with its source, like a lit fuse.
	var cells: Array[Vector2i]:
		get: return Dungeon.blast_cells(source.pos) if follows else cells

var run: Run
var plan: Generator.Plan
var board: Board
var monsters: Array[Unit] = []
var rng: RandomNumberGenerator
var view: Presenter
var result := Result.PLAYING
var in_combat := false
var heroes_turn := true
var busy := false  ## True while an action resolves, so input can wait.
var round_number := 0
var spite := 0
var rule: StringName = &""
var objective: StringName = &"purge"
var stairs_open := false
var telegraphs: Array[Telegraph] = []
var slain: Array[Unit] = []
var gold_found := 0
var party_follows := true
var last_reason := ""
var calm := false  ## Zargon can't cheat.
var watched := false  ## Zargon cheats twice as often.
var alarm := false  ## The idol is gone and everybody knows.
var loaded := false  ## The next monster attack rolls 2 extra dice.
var unhurt := true
var fight_used: Dictionary[StringName, bool] = {}
var round_used: Dictionary[StringName, bool] = {}
var floor_used: Dictionary[StringName, bool] = {}
var walk_maps: Dictionary[Vector2i, Dictionary] = {}  ## Kept for the length of one Zargon turn.
const FUSE := 2  ## Rounds before a planted keg goes off by itself.
var planted: Dictionary[Vector2i, int] = {}  ## Kegs the sapper put down this fight, and in which round.
var _next_id := 500
var _undo := {}
var _stood: Dictionary[int, Vector2i] = {}


func _init(p_run: Run, p_view: Presenter) -> void:
	run = p_run
	view = p_view
	rng = run.rng_for("floor")
	plan = run.plan(rng)
	objective = plan.objective
	calm = run.twist == &"calm"
	watched = run.twist == &"watching"
	board = Generator.build(plan, rng)
	for u: Unit in board.units.values():
		monsters.append(u)
	if objective == &"key":
		if monsters.is_empty():
			objective = &"purge"
		else:
			var far := monsters.duplicate()
			far.sort_custom(func(a: Unit, b: Unit) -> bool: return a.id < b.id)
			(far[rng.randi_range(0, far.size() - 1)] as Unit).carries_key = true
	_place_party()


func _place_party() -> void:
	var start: Board.Room
	for r in board.rooms:
		if r.kind == &"start":
			start = r
	start.revealed = true
	var cells := board.free_cells(start)
	var centre := Vector2(start.rect.get_center())
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(centre) < Vector2(b).distance_squared_to(centre))
	for h in run.living():
		h.status.clear()
		h.cooldowns.clear()
		h.used.clear()
		h.pos = cells.pop_front()
		board.units[h.pos] = h
	_refresh_party()


func begin() -> void:
	busy = true
	await view.play(&"floor", {"depth": run.depth})
	if run.has(&"blueprints"):
		await show_map()
	await _spot_traps()
	if watched:
		run.gain_fate(2)
	if objective == &"boss":
		await say(StringName("boss_" + plan.boss))
	else:
		await say(StringName("twist_" + run.twist) if run.twist != &"" else StringName("biome_" + run.biome))
	if objective == &"purge" and monsters.is_empty():
		await _open_stairs()
	busy = false


# --- Queries ---------------------------------------------------------------

func heroes() -> Array[Unit]:
	return run.living()


func awake_monsters() -> Array[Unit]:
	return monsters.filter(func(m: Unit) -> bool: return m.alive and m.awake)


func boss() -> Unit:
	for m in monsters:
		if m.is_boss() and m.alive:
			return m
	return null


func can_act(h: Unit) -> bool:
	return result == Result.PLAYING and heroes_turn and not busy and h.alive


func sight() -> int:
	return 4 if run.twist == &"dark" else Defs.SIGHT


## How far `u` moves this turn, with everything the floor and the relics add.
func move_of(u: Unit) -> int:
	var n := u.move_points()
	if n == 0:
		return 0
	if run.twist == &"rush":
		n += 2
	if u.is_hero:
		if run.has(&"coffee"): n += 1
		if run.has(&"pathfinding"): n += 1
		if run.has(&"egg_timer") and round_number == 1: n += 3
		if rule == &"sticky": n = ceili(n / 2.0)
	return n


func in_water(u: Unit) -> bool:
	return board.is_wet(u.pos) and u.kind not in [&"bat", &"ghost"] and not (u.is_hero and run.has(&"wellies"))


func webs_hold(u: Unit) -> bool:
	return u.kind not in [&"spider", &"bat", &"ghost", &"elf", &"dragon", &"zargon"] and not (u.is_hero and run.has(&"wellies"))


func _hates(u: Unit, c: Vector2i) -> bool:
	return (board.fires.has(c) and not u.fireproof()) or (in_combat and board.ground.get(c, &"") == &"web" and webs_hold(u))


## Cells `u` can walk to right now, with the path tree used to get there.
func reach(u: Unit, limit: int = -1) -> Dictionary[Vector2i, Vector2i]:
	var steps := u.move_left if limit < 0 else limit
	var slip := u.boon(&"slippery") > 0 or u.boon(&"keys") > 0 or (u.is_hero and run.has(&"pathfinding"))
	if u.kind == &"ghost":
		return board.flood(u.pos, steps, func(c: Vector2i) -> bool:
			return board.tile(c) != Board.Tile.VOID and board.revealed(c))
	return board.flood(u.pos, steps, func(c: Vector2i) -> bool:
		if not board.walkable(c) or c == board.stairs:
			return false
		if u.is_hero and (not board.revealed(c) or (board.traps.has(c) and board.traps[c].known and u.kind not in [&"dwarf", &"kevin"])):
			return false
		var other: Unit = board.units.get(c)
		return other == null or other.is_hero == u.is_hero or slip,
		func(c: Vector2i) -> bool: return board.is_nasty(c) and _hates(u, c))


func can_stop(u: Unit, c: Vector2i) -> bool:
	return c != u.pos and board.is_free(c) and board.revealed(c)


## Cells an attack from `from` covers, including the unit or prop that stops it.
func attack_cells(u: Unit, from: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var diagonal := rule != &"no_diagonals"
	match u.shape:
		Defs.Shape.ORTHOGONAL:
			for d in Board.DIRS: out.append(from + d)
			if u.boon(&"long_arms") > 0 and diagonal:
				for d in Board.DIAGONALS: out.append(from + d)
		Defs.Shape.KING:
			for d in Board.DIRS: out.append(from + d)
			if diagonal:
				for d in Board.DIAGONALS: out.append(from + d)
			if u.boon(&"polearm") > 0:
				for d in Board.DIRS:
					if board.walkable(from + d): out.append(from + d * 2)
		Defs.Shape.ROOK, Defs.Shape.QUEEN:
			var dirs: Array[Vector2i] = Board.DIRS.duplicate()
			if (u.boon(&"queen") > 0 or u.shape == Defs.Shape.QUEEN) and diagonal:
				dirs.append_array(Board.DIAGONALS)
			for d in dirs:
				for i in range(1, sight() + 1):
					var c := from + d * i
					if board.opaque(c):
						break
					if i > 1 or u.boon(&"point_blank") > 0:
						out.append(c)
					if board.is_hole(c):
						continue
					if not board.walkable(c) or c == board.stairs:
						break
					if board.units.has(c) and board.units[c] != u and u.boon(&"pierce") == 0:
						break
		Defs.Shape.ROOK_THROUGH:
			for d in Board.DIRS:
				for i in range(1, sight() + 1):
					out.append(from + d * i)
	return out.filter(func(c: Vector2i) -> bool: return board.inside(c) and not board.opaque(c))


func is_keg(c: Vector2i) -> bool:
	return board.props.has(c) and board.props[c].kind == &"keg" and board.revealed(c)


## Things `u` could hit from `from`: living enemies, and explosive barrels for heroes.
func targets(u: Unit, from: Vector2i) -> Array[Vector2i]:
	return attack_cells(u, from).filter(func(c: Vector2i) -> bool:
		var other: Unit = board.units.get(c)
		if other and other != u:
			return other.is_hero != u.is_hero and other.awake and not other.has_status(&"hidden")
		return u.is_hero and is_keg(c))


## Every square a monster could hit next turn, for showing where it is safe to stand.
func threat(m: Unit) -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {}
	for spot in reach(m, move_of(m)):
		if spot == m.pos or can_stop(m, spot):
			for c in attack_cells(m, spot):
				if not board.is_hole(c) and board.revealed(c):
					seen[c] = true
	var out: Array[Vector2i] = []
	out.assign(seen.keys())
	return out


func ability_cells(u: Unit, id: StringName) -> Array[Vector2i]:
	var a := Defs.abilities[id]
	var out: Array[Vector2i] = []
	match id:
		&"cleave", &"volley", &"gust", &"knives", &"crescendo":
			return targets_for_sweep(u, id)
		&"taunt", &"vanish", &"ballad", &"march":
			return [u.pos]
		&"flurry", &"rob":
			for d in Board.DIRS:
				var other: Unit = board.units.get(u.pos + d)
				if other and not other.is_hero and other.awake and not (id == &"rob" and other.used.has(&"robbed")):
					out.append(u.pos + d)
			return out
		&"pin":
			return targets(u, u.pos).filter(func(c: Vector2i) -> bool: return board.units.has(c))
		&"shove", &"throw_out":
			for d in Board.DIRS:
				var other: Unit = board.units.get(u.pos + d)
				if other and not other.is_hero and other.awake and not other.is_heavy():
					out.append(u.pos + d)
			return out
		&"charge":
			for d in Board.DIRS:
				for i in range(1, a.reach + 1):
					var c := u.pos + d * i
					var other: Unit = board.units.get(c)
					if other:
						if not other.is_hero and other.awake: out.append(c)
						break
					if not board.is_free(c) or not board.revealed(c):
						break
			return out
	if id == &"throw" and _ammo(u).x < 0:
		return out
	var far := mini(a.reach, sight())
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			var c := u.pos + Vector2i(x, y)
			if not board.inside(c) or board.opaque(c) or not board.revealed(c) or not board.sees(u.pos, c):
				continue
			var other: Unit = board.units.get(c)
			match a.target:
				Defs.Target.CELL when id == &"plant" or id == &"leap":
					if can_stop(u, c) and not board.is_nasty(c) and board.tile(c) == Board.Tile.FLOOR and not (board.traps.has(c) and board.traps[c].known) and not board.ground.has(c):
						out.append(c)
				Defs.Target.CELL:
					if board.walkable(c) or is_keg(c): out.append(c)
				Defs.Target.ALLY:
					if other and other.is_hero and (other.hp < other.max_hp() if id == &"mend" else (other != u and other.acted)):
						out.append(c)
				Defs.Target.UNIT:
					if other and other != u and not other.is_boss() and (other.is_hero or other.awake): out.append(c)
				Defs.Target.ENEMY:
					if other == null or other.is_hero or not other.awake:
						continue
					if id == &"shadowstep" and _beside(u, c).x < 0:
						continue
					if id == &"meeting" and other.is_boss():
						continue
					if id == &"clock_out" and (other.is_boss() or other.hp > (5 if u.boon(&"union") > 0 else 3)):
						continue
					out.append(c)
	return out


func targets_for_sweep(u: Unit, id: StringName) -> Array[Vector2i]:
	if id == &"volley":
		return targets(u, u.pos).filter(func(c: Vector2i) -> bool: return board.units.has(c))
	var out: Array[Vector2i] = []
	if id in [&"gust", &"knives", &"crescendo"]:
		var far := mini(Defs.abilities[id].reach, sight())
		for m in awake_monsters():
			if Board.distance(m.pos, u.pos) <= far and board.sees(u.pos, m.pos) and not (id == &"gust" and m.is_heavy()):
				out.append(m.pos)
		return out
	for d: Vector2i in Board.DIRS + Board.DIAGONALS:
		var other: Unit = board.units.get(u.pos + d)
		if other and not other.is_hero and other.awake:
			out.append(u.pos + d)
	return out


## A free square next to `c` that is safe to appear on, closest to `u`.
func _beside(u: Unit, c: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for d in Board.DIRS:
		var n := c + d
		if n == u.pos:
			return n
		if board.is_free(n) and board.revealed(n) and not board.is_nasty(n) and not board.traps.has(n):
			if best.x < 0 or Board.steps(n, u.pos) < Board.steps(best, u.pos):
				best = n
	return best


## Furniture next to `u` that can be picked up. Kegs first.
func _ammo(u: Unit) -> Vector2i:
	var best := Vector2i(-1, -1)
	for d: Vector2i in Board.DIRS + Board.DIAGONALS:
		var c := u.pos + d
		if board.props.has(c) and board.props[c].kind in THROWABLE and board.props[c].blocks:
			if best.x < 0 or board.props[c].kind == &"keg":
				best = c
	return best


static func blast_cells(centre: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			out.append(centre + Vector2i(x, y))
	return out


## Why `u` can't use the ability now, or an empty string when it can.
func ability_block(u: Unit, id: StringName) -> String:
	if rule == &"no_magic" and id != &"shove":
		return "House rule: no special moves"
	if not u.ability_ready(id):
		return "Ready in %d" % u.cooldowns[id]
	if u.acted and id not in FREE:
		return "Already acted"
	if id in LOUD and not in_combat:
		return "Nobody is watching"
	if id == &"throw" and _ammo(u).x < 0:
		return "Nothing to throw next to you"
	if ability_cells(u, id).is_empty():
		return "Nobody to push" if id == &"shove" else "Nothing in range"
	return ""


func search_block(u: Unit) -> String:
	var room := board.room_at(u.pos)
	if room == null:
		return "Stand in a room first"
	if room.searched:
		return "Already searched"
	if in_combat:
		return "Not while monsters are watching"
	return ""


## Doors, chests, fountains, stairs and anything else worth touching.
func interactable(c: Vector2i) -> bool:
	if not board.revealed(c):
		return false
	if board.tile(c) in [Board.Tile.DOOR, Board.Tile.SECRET] or c == board.stairs:
		return true
	var p: Prop = board.props.get(c)
	return p != null and not p.used and p.kind in TOUCHABLE


const Prop := Board.Prop


## The nearest cell from which `u` can touch `c`, or (-1, -1).
func approach(u: Unit, c: Vector2i) -> Vector2i:
	if Board.steps(u.pos, c) == 1:
		return u.pos
	var tree := reach(u)
	var best := Vector2i(-1, -1)
	var best_steps := ANY_DISTANCE
	for d in Board.DIRS:
		var n := c + d
		if tree.has(n) and can_stop(u, n):
			var length := Board.trace(tree, n).size() + (50 if _hates(u, n) else 0)
			if length < best_steps:
				best_steps = length
				best = n
	return best


## Where `u` should stand to attack `c`: here if possible, otherwise the shortest walk.
## Returns (-1, -1) when the target is out of reach this turn.
func attack_spot(u: Unit, c: Vector2i) -> Vector2i:
	if c in targets(u, u.pos):
		return u.pos
	var tree := reach(u)
	var best := Vector2i(-1, -1)
	var fewest := ANY_DISTANCE
	for spot in tree:
		if can_stop(u, spot) and c in targets(u, spot):
			var length := Board.trace(tree, spot).size() + (50 if _hates(u, spot) else 0) + (1 if board.is_wet(spot) else 0)
			if length < fewest:
				fewest = length
				best = spot
	return best


func _friend_beside(c: Vector2i, except: Unit) -> bool:
	for d: Vector2i in Board.DIRS + Board.DIAGONALS:
		var other: Unit = board.units.get(c + d)
		if other and other.is_hero and other != except:
			return true
	return false


## Dice `a` rolls against `d`, with everything that applies right now.
func attack_dice(a: Unit, d: Unit) -> int:
	var n := a.atk_dice() + int(run.mutator(&"glass_table"))
	if a.is_hero:
		if a.has_status(&"ambush"): n += 2
		if a.kind == &"rogue" and _friend_beside(d.pos, a): n += 2
		if a.boon(&"closer") > 0 and d.hp < d.max_hp(): n += 1
		if run.has(&"own_dice") and not fight_used.has(&"own_dice"): n += 2
		if run.has(&"party_hat") and a.hp >= a.max_hp(): n += 1
		if run.has(&"whetstone") and a.gear.has(&"weapon"): n += 1
	else:
		if rule == &"friday": n += 1
		if loaded: n += 2
		if run.grudge >= 10 and round_number == 1: n += 1
	return maxi(1, n)


## Dice `d` rolls to defend, with everything that applies right now.
func defence_dice(d: Unit) -> int:
	var n := d.def_dice()
	if in_water(d): n -= 1
	if d.is_hero:
		if rule == &"soft_shields": n -= 1
		if run.has(&"plaster") and d.hp * 2 <= d.max_hp(): n += 1
		if d.boon(&"backup") > 0 and _friend_beside(d.pos, d): n += 2
	elif run.has(&"doorbell") and round_number == 1:
		n -= 1
	return maxi(0, n)


## Chance that an attack does any damage, and that it kills, from 0 to 1.
func odds(attacker: Unit, defender: Unit) -> Vector2:
	var attack_count := attack_dice(attacker, defender)
	var defence_count := defence_dice(defender)
	var guard := (0.5 if run.has(&"sock") else 1.0 / 3.0) if defender.is_hero else 1.0 / 6.0
	var out := Vector2.ZERO
	for skulls in attack_count + 1:
		for shields in defence_count + 1:
			var chance := _binomial(attack_count, skulls, 0.5) * _binomial(defence_count, shields, guard)
			if skulls > shields:
				out.x += chance
			if skulls - shields >= defender.hp:
				out.y += chance
	return out


static func _binomial(n: int, k: int, p: float) -> float:
	var ways := 1.0
	for i in k:
		ways = ways * (n - i) / (i + 1)
	return ways * pow(p, k) * pow(1.0 - p, n - k)


func all_done() -> bool:
	for h in heroes():
		if not h.acted or h.move_left > 0:
			return false
	return true


func explored() -> bool:
	return board.rooms.all(func(r: Board.Room) -> bool: return r.revealed)


func seals_left() -> int:
	return board.props.values().filter(func(p: Prop) -> bool: return p.kind == &"seal").size()


func objective_text() -> String:
	if alarm:
		return "Run for the stairs"
	if stairs_open:
		return "Take the stairs"
	match objective:
		&"boss":
			return "Defeat %s" % Defs.monsters[plan.boss].title
		&"key":
			return "Find the monster with the key"
		&"seals":
			return "Break the seals (%d left)" % seals_left()
		&"heist":
			return "Steal the golden idol"
	var left := monsters.filter(func(m: Unit) -> bool: return m.alive).size()
	return "Defeat every monster (%d left)" % left


# --- Hero actions ----------------------------------------------------------

func move_hero(u: Unit, to: Vector2i) -> bool:
	if not can_act(u) or not can_stop(u, to):
		return false
	var path := Board.trace(reach(u), to)
	if path.is_empty():
		return false
	busy = true
	var from := u.pos
	var before := u.move_left
	_undo = {}
	var stopped := await walk(u, path)
	if in_combat and not stopped and u.alive:
		_undo = {"unit": u, "from": from, "to": u.pos, "move": before}
	await settle()
	busy = false
	return true


## The hero whose last step can still be taken back, or null.
func undoable() -> Unit:
	if _undo.is_empty() or not in_combat:
		return null
	var u: Unit = _undo["unit"]
	return u if u.alive and u.pos == _undo["to"] and not board.units.has(_undo["from"]) and can_act(u) else null


func undo_move() -> bool:
	var u := undoable()
	if u == null:
		return false
	busy = true
	board.units.erase(u.pos)
	u.pos = _undo["from"]
	u.move_left = _undo["move"]
	board.units[u.pos] = u
	_undo = {}
	await view.play(&"undo", {"unit": u})
	busy = false
	return true


## Walk next to a door, chest, fountain or the stairs and use it.
func interact(u: Unit, c: Vector2i) -> bool:
	if not can_act(u) or not interactable(c):
		return false
	var spot := approach(u, c)
	if spot.x < 0:
		return false
	var prop: Prop = board.props.get(c)
	if prop and in_combat and (u.acted or prop.kind == &"event"):
		return false
	busy = true
	_undo = {}
	if spot != u.pos:
		var stopped := await walk(u, Board.trace(reach(u), spot))
		if stopped or not u.alive or u.pos != spot:
			await settle()
			busy = false
			return true
	if board.tile(c) == Board.Tile.SECRET:
		await find_secret(c)
		await _open_door(u, c)
	elif board.tile(c) == Board.Tile.DOOR:
		await _open_door(u, c)
	elif c == board.stairs:
		await _use_stairs()
	elif prop:
		await _touch(u, c, prop)
	await settle()
	busy = false
	return true


func _touch(u: Unit, c: Vector2i, prop: Prop) -> void:
	if prop.kind == &"event":
		var choice := await view.choose(prop.event, u)
		if Events.block(prop.event, choice, run, u) == "" and await Events.resolve(self, u, prop.event, choice):
			prop.used = true
			if prop.event not in run.events_seen:
				run.events_seen.append(prop.event)
			await view.play(&"event_done", {"cell": c})
		return
	u.acted = true
	match prop.kind:
		&"chest":
			await _open_chest(u, c, prop)
		&"reliquary":
			prop.used = true
			await view.play(&"chest", {"cell": c})
			await find_relic(u)
		&"fountain":
			prop.used = true
			await view.play(&"fountain", {"cell": c})
			for h in heroes():
				await heal(h, 3)
			await note("The fountain heals everyone for 3.")
		&"server":
			board.props.erase(c)
			walk_maps.clear()
			run.count(&"unplugged")
			await view.play(&"seal", {"cell": c, "left": 0})
			await note("The %s unplugs a server." % u.title)
			await say(&"unplug")
		&"seal":
			board.props.erase(c)
			await view.play(&"seal", {"cell": c, "left": seals_left()})
			await say(&"seal")
			if seals_left() == 0:
				await _open_stairs()
			elif rng.randf() < 0.5:
				await spawn(common_monster(), spot_near(u.pos, 2))
		&"idol":
			board.props.erase(c)
			alarm = true
			run.count(&"heists")
			await view.play(&"idol", {"cell": c, "unit": u})
			await say(&"heist")
			await _open_stairs()
			for i in 2:
				await spawn(common_monster(), spot_near(u.pos, 2 + i))


func attack(u: Unit, c: Vector2i) -> bool:
	if not can_act(u) or u.acted or c not in targets(u, u.pos):
		return false
	busy = true
	_undo = {}
	if u.boon(&"double") > 0 and in_combat and not u.used.has(&"double"):
		u.used[&"double"] = true
	else:
		u.acted = true
	var second := u.acted and u.used.has(&"double")
	if board.units.has(c):
		var hits: Array[Unit] = [board.units[c]]
		if u.boon(&"pierce") > 0:
			var d := (c - u.pos).sign()
			hits.clear()
			for cell in targets(u, u.pos):
				if (cell - u.pos).sign() == d and board.units.has(cell):
					hits.append(board.units[cell])
		if u.boon(&"chain") > 0:
			for n: Vector2i in Board.DIRS + Board.DIAGONALS:
				var other: Unit = board.units.get(c + n)
				if other and not other.is_hero and other.awake and hits.size() < 2:
					hits.append(other)
		for m in hits:
			if m.alive and u.alive:
				await strike(u, m, -1 if second else 0)
		if u.kind == &"wizard":
			await _shock(u, c)
	else:
		await view.play(&"swing", {"unit": u, "cell": c})
		await blow_keg(c, u)
	_spend(u)
	await settle()
	busy = false
	return true


## Lightning and water. Everyone else in the pool takes 1.
func _shock(u: Unit, c: Vector2i) -> void:
	var pool := board.pool(c)
	if pool.is_empty():
		return
	var hit := awake_monsters().filter(func(m: Unit) -> bool: return m.pos in pool and m.pos != c and in_water(m))
	if hit.is_empty():
		return
	await view.play(&"shock", {"cells": pool})
	for m: Unit in hit:
		await damage(m, 1, &"shock", u)


## Used up by any attack: hot sauce, ballads and hiding.
func _spend(u: Unit) -> void:
	for id: StringName in [&"rage", &"inspired", &"hidden", &"ambush"]:
		u.status.erase(id)
	u.boon_power = 0


func use_ability(u: Unit, id: StringName, c: Vector2i) -> bool:
	if not can_act(u) or ability_block(u, id) != "" or c not in ability_cells(u, id):
		return false
	busy = true
	_undo = {}
	if id not in FREE:
		u.acted = true
	if id != &"shove":
		u.cooldowns[id] = recharge(u, id)
	var before := slain.size()
	var other: Unit = board.units.get(c)
	await view.play(&"ability", {"unit": u, "id": id, "cell": c})
	match id:
		&"cleave", &"volley":
			for cell in targets_for_sweep(u, id):
				if board.units.has(cell) and u.alive:
					await strike(u, board.units[cell], u.boon(&"big_cleave") if id == &"cleave" else 0)
		&"knives":
			for cell in targets_for_sweep(u, id):
				if board.units.has(cell) and u.alive:
					await strike(u, board.units[cell], 0 if u.boon(&"good_knives") > 0 else -1)
		&"flurry":
			for i in 3 + u.boon(&"fourth_cut"):
				if other.alive and u.alive:
					await strike(u, other, -1)
		&"gust":
			for cell in targets_for_sweep(u, id):
				var m: Unit = board.units.get(cell)
				if m:
					await push(m, (cell - u.pos).sign(), 2 + int(run.has(&"megaphone")), 1, u)
		&"crescendo":
			for cell in targets_for_sweep(u, id):
				if board.units.has(cell):
					await damage(board.units[cell], 1 + u.boon(&"gong"), &"attack", u)
		&"throw_out":
			await push(other, c - u.pos, 3 + int(run.has(&"megaphone")), 2 + u.boon(&"bully") + int(u.has_flag(&"shover")) + u.boon(&"long_throw") * 2, u)
		&"plant":
			board.props[c] = Prop.new(&"keg")
			planted[c] = round_number
			walk_maps.clear()
			await view.play(&"prop_new", {"cell": c})
		&"leap":
			await teleport(u, c)
		&"freeze":
			await view.play(&"freeze", {"cell": c, "from": u.pos})
			for cell in blast_cells(c):
				var m: Unit = board.units.get(cell)
				if m and not m.is_hero and m.awake:
					await damage(m, roll(2 + u.boon(&"deep_freeze") * 2).count(Defs.Face.SKULL), &"attack", u)
					if m.alive:
						await set_status(m, &"rooted", 1)
				if board.fires.has(cell):
					await _put_out(cell)
		&"rob":
			other.used[&"robbed"] = true
			run.count(&"robbed")
			await find_gold(u, 8)
			if other.carries_key:
				other.carries_key = false
				await note("And the key. %s hasn't noticed." % other.title)
				await _open_stairs()
			await set_status(other, &"hexed", 1)
		&"march":
			for h in heroes():
				if Board.distance(h.pos, u.pos) <= Defs.abilities[id].reach and not h.has_status(&"rooted"):
					h.move_left += 3
					await view.play(&"status", {"unit": h, "status": &"speed"})
		&"meeting":
			run.count(&"meetings")
			await set_status(other, &"meeting", 1 + u.boon(&"long_meeting"))
			await say(&"meeting", {"name": other.title.get_slice(" ", 0)}, 0.7)
		&"pin":
			await strike(u, other, 1)
			if other.alive:
				await set_status(other, &"rooted", 1)
		&"charge":
			var d := (c - u.pos).sign()
			var path: Array[Vector2i] = []
			var step := u.pos + d
			while step != c:
				path.append(step)
				step += d
			var stopped := false
			if not path.is_empty():
				stopped = await walk(u, path, true)
			if not stopped and u.alive:
				await strike(u, other, 2)
		&"taunt":
			await set_status(u, &"guard", 1)
			if u.boon(&"nap") > 0:
				await heal(u, 1)
		&"bomb":
			await blast(c, 3 + u.boon(&"big_bomb") * 2, u, u.boon(&"big_bomb") > 0, &"bomb")
		&"fireball":
			await blast(c, 3 + u.boon(&"big_fire") * 2, u, u.boon(&"aimed_fire") > 0, &"fire")
		&"mend":
			await heal(other, 3 + u.boon(&"medic") * 2)
		&"swap":
			await swap(u, other)
		&"shove":
			var far := 1 + int(u.kind == &"barbarian") + int(run.has(&"megaphone"))
			await push(other, c - u.pos, far, 1 + u.boon(&"bully") + int(u.has_flag(&"shover")), u)
		&"shadowstep":
			var spot := _beside(u, c)
			if spot != u.pos:
				await teleport(u, spot)
			if u.alive and other.alive:
				await strike(u, other, 1 + u.boon(&"big_step") * 2)
		&"vanish":
			await _hide(u)
			if u.boon(&"smoke_bomb") > 0:
				for h in heroes():
					if h != u and Board.distance(h.pos, u.pos) <= 1:
						await _hide(h)
		&"ballad":
			for h in heroes():
				if Board.distance(h.pos, u.pos) <= Defs.abilities[id].reach:
					h.boon_power = u.boon(&"loud")
					await set_status(h, &"inspired", 2)
			if u.boon(&"solo") > 0:
				for cell in targets_for_sweep(u, &"cleave"):
					if board.units.has(cell):
						await damage(board.units[cell], 1, &"attack", u)
		&"encore":
			other.acted = false
			other.used.erase(&"double")
			await set_status(other, &"encore", 1)
		&"heckle":
			other.mocked_by = u
			await set_status(other, &"mocked", 1)
			if u.boon(&"lullaby") > 0:
				await set_status(other, &"rooted", 1)
			await say(&"heckle", {}, 0.6)
		&"throw":
			var from := _ammo(u)
			var kind := board.props[from].kind
			board.props.erase(from)
			walk_maps.clear()
			await view.play(&"throw", {"unit": u, "from": from, "cell": c, "kind": kind})
			if kind == &"keg":
				await blast(c, 4, u, false, &"keg")
			else:
				await strike(u, other, 0, 4 + u.boon(&"heavy") * 2)
		&"clock_out":
			await view.play(&"clock_out", {"unit": other})
			await note("%s goes home early." % other.title)
			await _remove(other, u, false)
			await say(&"clock_out", {"name": other.title.get_slice(" ", 0)})
	if id in [&"cleave", &"volley", &"pin", &"charge", &"shadowstep", &"throw", &"knives", &"flurry"]:
		_spend(u)
	var fell := slain.size() - before
	run.best(&"multi", fell)
	if fell >= 2:
		await say(&"multi_kill")
	await settle()
	busy = false
	return true


## Turns until an ability is ready again after using it now.
func recharge(u: Unit, id: StringName) -> int:
	return maxi(1, u.cooldown_of(id) - int(run.has(&"whiteboard")))


func _hide(u: Unit) -> void:
	await set_status(u, &"hidden", 1)
	u.status[&"ambush"] = 2


func search(u: Unit) -> bool:
	if not can_act(u) or search_block(u) != "":
		return false
	busy = true
	var room := board.room_at(u.pos)
	room.searched = true
	await view.play(&"search", {"unit": u})
	for c in board.room_cells(room):
		if board.traps.has(c) and not board.traps[c].known:
			board.traps[c].known = true
			await view.play(&"trap_seen", {"cell": c})
	var secret := false
	for c in room.doors:
		if board.tile(c) == Board.Tile.SECRET:
			secret = true
			await find_secret(c)
	var chance := rng.randf()
	if secret:
		pass
	elif chance < 0.42:
		await find_gold(u, rng.randi_range(8, 14) + run.depth * 2)
	elif chance < 0.62:
		await find_potion(u)
	elif chance < 0.72:
		await find_gear(u)
	elif chance < 0.84:
		await note("The %s finds nothing." % u.title)
		await say(&"search_nothing")
	else:
		var m := await spawn(common_monster(), spot_near(u.pos, 2))
		if m:
			await note("%s was hiding behind the furniture!" % m.title)
	await settle()
	busy = false
	return true


func drink_block() -> String:
	return "House rule: no potions" if rule == &"dry" else ""


func drink(u: Unit, index: int) -> bool:
	if not can_act(u) or index < 0 or index >= run.potions.size() or drink_block() != "":
		return false
	busy = true
	_undo = {}
	var id := run.potions[index]
	run.potions.remove_at(index)
	run.count(&"potions")
	await view.play(&"drink", {"unit": u, "id": id})
	if id == &"mystery":
		var effects: Array[StringName] = [&"healing", &"rage", &"stone", &"speed", &"smoke", &"hurt", &"swap", &"fate"]
		var effect := effects[rng.randi_range(0, effects.size() - 1)]
		match effect:
			&"hurt":
				await note("It was paint thinner.")
				await damage(u, mini(1, u.hp - 1), &"brew")
			&"swap":
				await note("The room spins. So does the %s." % u.title)
				var spot := spot_near(u.pos, 3)
				if spot.x >= 0:
					await teleport(u, spot)
			&"fate":
				run.gain_fate(1)
				await note("Tastes like destiny. +1 Fate.")
			_:
				await _apply_potion(u, effect)
	else:
		await _apply_potion(u, id)
	if run.has(&"energy") and u.alive:
		u.boon_power = maxi(1, u.boon_power)
		await set_status(u, &"inspired", 9)
	await settle()
	busy = false
	return true


func _apply_potion(u: Unit, id: StringName) -> void:
	match id:
		&"healing":
			await heal(u, 6 if run.has(&"ham") else 4)
			if run.has(&"ham"):
				for h in heroes():
					if h != u:
						await heal(h, 1)
		&"rage":
			await set_status(u, &"rage", 9)
		&"stone":
			await set_status(u, &"stone", 2)
		&"smoke":
			await _hide(u)
		&"tonic":
			u.acted = false
			await set_status(u, &"encore", 1)
		&"speed":
			u.move_left += u.base_move + 4
			await view.play(&"status", {"unit": u, "status": &"speed"})


func end_turn() -> bool:
	if result != Result.PLAYING or busy or not heroes_turn:
		return false
	if not in_combat:
		await say(&"idle")
		return false
	busy = true
	_undo = {}
	heroes_turn = false
	await _zargon_turn()
	if result == Result.PLAYING:
		heroes_turn = true
		await _new_round()
		await settle()
	busy = false
	return true


# --- Shared effects ---------------------------------------------------------

## Rolls attack against defence and applies the damage. Returns the damage dealt.
## `fixed` replaces the attacker's own dice, for thrown furniture.
func strike(attacker: Unit, defender: Unit, bonus: int = 0, fixed: int = 0) -> int:
	if defender.boon(&"dodge") > 0 and not defender.used.has(&"dodge"):
		defender.used[&"dodge"] = true
		await note("The %s wasn't there." % defender.title)
		await view.play(&"impact", {"attacker": attacker, "defender": defender, "damage": 0, "melee": true})
		await view.play(&"miss", {"unit": defender})
		return 0
	var attack_count := maxi(1, fixed if fixed > 0 else attack_dice(attacker, defender) + bonus)
	if attacker.is_hero:
		fight_used[&"own_dice"] = true
		attacker.status.erase(&"hexed")
	else:
		loaded = false
	var defence_count := defence_dice(defender)
	var melee := Board.distance(attacker.pos, defender.pos) <= 1
	var dealt := 0
	var rerolled := false
	while true:
		var faces := roll(attack_count)
		var guards := roll(defence_count)
		var lucky := int(attacker.has_flag(&"lucky"))
		if attacker.is_hero and run.has(&"loaded_die") and not round_used.has(&"loaded_die"):
			lucky += 1
		for luck in lucky:
			for i in faces.size():
				if faces[i] != Defs.Face.SKULL:
					faces[i] = Defs.Face.SKULL
					break
		var skulls := faces.count(Defs.Face.SKULL)
		var shields := guards.count(Defs.Face.WHITE if defender.is_hero else Defs.Face.BLACK)
		if defender.is_hero and run.has(&"sock"):
			shields += guards.count(Defs.Face.BLACK)
		dealt = maxi(0, skulls - shields)
		await view.play(&"strike", {
			"attacker": attacker, "defender": defender, "faces": faces, "guards": guards,
			"damage": dealt, "melee": melee, "reroll": rerolled,
		})
		round_used[&"loaded_die"] = round_used.get(&"loaded_die", false) or attacker.is_hero
		var free := run.has(&"mulligan") and not floor_used.has(&"mulligan") and not run.mutator(&"no_fate")
		if rerolled or (run.fate <= 0 and not free):
			break
		var question: StringName = &""
		if attacker.is_hero and dealt == 0:
			question = &"reroll_attack"
		elif defender.is_hero and dealt >= defender.hp:
			question = &"reroll_defence"
		if question == &"" or not await view.ask(question, {"attacker": attacker, "defender": defender, "damage": dealt, "free": free}):
			break
		if free:
			floor_used[&"mulligan"] = true
		else:
			run.fate -= 1
			run.count(&"fate_spent")
		run.rerolls += 1
		rerolled = true
		await view.play(&"fate", {})
		await say(&"reroll")
	if attacker.is_hero and dealt == attack_count and dealt >= 3 and run.fate < run.fate_limit():
		run.gain_fate(1)
		await note("A perfect roll! +1 Fate.")
	last_reason = Lore.REASONS[&"attack"].format({"who": attacker.title})
	await view.play(&"impact", {"attacker": attacker, "defender": defender, "damage": dealt, "melee": melee})
	if dealt > 0:
		await _hit(attacker, defender, dealt, melee)
	else:
		await note("%s misses %s." % [_cap(attacker.the_name()), defender.the_name()])
		await view.play(&"miss", {"unit": defender})
		if attacker.is_hero:
			await say(&"hero_miss", {}, 0.5)
		else:
			await say(&"hero_block", {}, 0.2)
			if melee and defender.is_hero and (defender.boon(&"spikes") > 0 or defender.has_flag(&"thorns")):
				await damage(attacker, 1, &"attack", defender)
	return dealt


## Everything that follows a hit that got through.
func _hit(attacker: Unit, defender: Unit, dealt: int, melee: bool) -> void:
	var from := attacker.pos
	if attacker.is_hero:
		run.count(&"hits")
		if run.has(&"calculator") and run.tally[&"hits"] % 6 == 0:
			dealt *= 2
			await note("Beep. The calculator says double.")
		if dealt >= defender.hp + 5:
			run.count(&"overkill")
		if dealt >= defender.hp and Board.steps(from, defender.pos) >= 7:
			run.count(&"long_shots")
		if dealt >= defender.hp and attacker.hp == 1:
			run.count(&"last_stands")
	attacker.damage_dealt += mini(dealt, defender.hp)
	if attacker.is_hero:
		run.best(&"big_hit", dealt)
		if attacker.boon(&"pockets") > 0:
			gold_found += run.earn(3)
			await view.play(&"coins", {"cell": defender.pos, "amount": 3})
	await note("%s hits %s for %d." % [_cap(attacker.the_name()), defender.the_name(), dealt])
	await damage(defender, dealt, &"attack", attacker)
	if defender.alive:
		if attacker.boon(&"frost") > 0 or attacker.has_flag(&"sticky"):
			await set_status(defender, &"rooted", 1)
		if attacker.is_hero and dealt >= 3:
			await say(&"hero_big", {}, 0.7)
		if attacker.kind == &"golem" and melee:
			await push(defender, (defender.pos - from).sign(), 1, 1, attacker)
		if attacker.kind == &"imp":
			await ignite(defender.pos)
	if not attacker.alive or not melee:
		return
	if defender.affix == &"prickly":
		await damage(attacker, 1, &"prickly")
	elif defender.is_hero and run.has(&"cactus") and not fight_used.has(&"cactus"):
		fight_used[&"cactus"] = true
		await damage(attacker, 1, &"attack", defender)


func roll(count: int) -> Array[Defs.Face]:
	var out: Array[Defs.Face] = []
	for i in count:
		var n := rng.randi_range(0, 5)
		out.append(Defs.Face.SKULL if n < 3 else (Defs.Face.WHITE if n < 5 else Defs.Face.BLACK))
	return out


func damage(u: Unit, amount: int, reason: StringName, source: Unit = null) -> void:
	if amount <= 0 or not u.alive:
		return
	var saved := false
	if u.is_hero and run.has(&"bubble_wrap") and not u.used.has(&"bubble_wrap"):
		u.used[&"bubble_wrap"] = true
		await note("Pop. The bubble wrap saves the %s." % u.title)
		await view.play(&"miss", {"unit": u})
		return
	if u.is_hero:
		unhurt = false
		u.damage_taken += mini(amount, u.hp)
		if amount >= u.hp:
			if u.boon(&"stubborn") > 0 and not u.used.has(&"stubborn"):
				u.used[&"stubborn"] = true
				amount = u.hp - 1
				await note("The %s is too angry to die." % u.title)
			elif run.has(&"insurance") and not floor_used.has(&"insurance"):
				floor_used[&"insurance"] = true
				saved = true
	u.hp = maxi(0, u.hp - amount)
	if reason != &"attack":
		last_reason = Lore.REASONS.get(reason, "")
	await view.play(&"hurt", {"unit": u, "amount": amount, "reason": reason})
	if saved:
		await note("The insurance pays out. The %s gets back up." % u.title)
		await heal(u, 3)
	elif u.hp == 0 and u.kind == &"lich" and _server().x >= 0:
		await _reboot(u)
	elif u.hp == 0:
		if u.is_hero and reason == &"friendly":
			run.count(&"friendly_kills")
		await _die(u, source)
	elif u.is_hero:
		await say(&"hero_hurt", {}, 0.3)
		if u.hp <= 2 and run.has(&"reset") and not floor_used.has(&"reset"):
			floor_used[&"reset"] = true
			await view.play(&"reset", {"unit": u})
			await note("The great reset. Everyone heals 2 and every ability is ready.")
			for h in heroes():
				h.cooldowns.clear()
				await heal(h, 2)
	elif u.is_boss() and not u.used.has(&"half") and u.hp * 2 <= u.max_hp():
		u.used[&"half"] = true
		await Minds.half_health(self, u)
	elif u.kind == &"slime_queen" and amount >= 2 and awake_monsters().size() < 6:
		var m := await spawn(&"slimelet", spot_near(u.pos, 1))
		if m:
			await note("A piece of Doris comes off and gets ideas.")


## A server that is still running, or (-1, -1).
func _server() -> Vector2i:
	for c: Vector2i in board.props:
		if board.props[c].kind == &"server":
			return c
	return Vector2i(-1, -1)


## Nigel turns himself off and on again.
func _reboot(u: Unit) -> void:
	var c := _server()
	board.props.erase(c)
	walk_maps.clear()
	await view.play(&"seal", {"cell": c, "left": 0})
	await say(&"reboot")
	await note("Nigel restarts from a server. %s." % ("That was the last one" if _server().x < 0 else "Unplug the rest"))
	await heal(u, ceili(u.max_hp() * 0.3))


func _die(u: Unit, source: Unit) -> void:
	await view.play(&"die", {"unit": u})
	if u.is_hero:
		u.alive = false
		board.units.erase(u.pos)
		run.killer = last_reason
		await note("The %s has fallen." % u.title)
		await say(&"hero_down", {"name": u.title})
		if heroes().is_empty():
			result = Result.LOST
			await say(&"lose")
		return
	slain.append(u)
	await _remove(u, source, true)
	if u.is_boss():
		if round_number <= 3:
			run.count(&"quick_bosses")
		if unhurt:
			run.count(&"clean_bosses")
		if heroes().size() == 1 and run.heroes.size() >= 3:
			run.count(&"last_one")
		await find_gear(source if source and source.alive else heroes()[0])
		for m in awake_monsters():
			if m.alive:
				await damage(m, 99, &"blast")
		await _open_stairs()
	elif not slain.is_empty() and result == Result.PLAYING:
		await say(&"kill", {"name": u.title.trim_prefix(Unit.AFFIXES[u.affix][0] + " " if u.affix != &"" else "").get_slice(" ", 0), "kind": String(Defs.monsters[u.kind].title).to_lower()}, 0.35)


## Takes a monster off the board and pays out. `violent` deaths have consequences.
func _remove(u: Unit, source: Unit, violent: bool) -> void:
	u.alive = false
	board.units.erase(u.pos)
	telegraphs = telegraphs.filter(func(t: Telegraph) -> bool: return t.source != u)
	spite += 1
	run.kills[u.kind] = run.kills.get(u.kind, 0) + 1
	run.count(&"kills")
	if run.has(&"tally") and run.tally[&"kills"] % 7 == 0:
		run.gain_fate(1)
		await view.play(&"fate", {})
	if source and source.is_hero:
		source.kills += 1
		if source.has_flag(&"lifesteal"):
			await heal(source, 1)
		if source.has_flag(&"greed"):
			await find_gold(source, 4)
		if source.boon(&"assassin") > 0:
			source.cooldowns.erase(&"shadowstep")
		if source.boon(&"bloodlust") > 0 and not source.used.has(&"bloodlust"):
			source.used[&"bloodlust"] = true
			source.acted = false
	var coins := Defs.monsters[u.kind].gold + run.depth + (15 if u.affix != &"" else 0)
	if run.twist == &"crowded":
		coins *= 2
	if u.used.has(&"raised"):
		coins = 1
	if run.twist != &"payday":
		gold_found += run.earn(coins)
		await view.play(&"coins", {"cell": u.pos, "amount": coins})
	if u.carries_key:
		u.carries_key = false
		await note("%s drops the key." % u.title)
		await _open_stairs()
	if run.has(&"first_aid") and (u.affix != &"" or u.is_boss()):
		for h in heroes():
			await heal(h, 3)
	if u.affix != &"":
		run.count(&"elites")
		var finder := source if source and source.alive and source.is_hero else (heroes()[0] if not heroes().is_empty() else null)
		if finder and run.twist == &"elites":
			await find_gear(finder)
		elif finder and rng.randf() < 0.5:
			await find_potion(finder)
	if violent:
		if u.kind == &"slime":
			for i in 2:
				var m := await spawn(&"slimelet", spot_near(u.pos, 0))
				if m: m.move_left = 0
		if u.kind == &"bomber" or u.affix == &"explosive":
			await blast(u.pos, 3, null, false, &"bomber")
		if source and source.is_hero and source.has_flag(&"igniter"):
			await ignite(u.pos)
		if run.has(&"dominoes"):
			for d: Vector2i in Board.DIRS + Board.DIAGONALS:
				var next: Unit = board.units.get(u.pos + d)
				if next and not next.is_hero and next.awake:
					await damage(next, 1, &"attack", source)
					break
	if objective == &"purge" and monsters.all(func(m: Unit) -> bool: return not m.alive):
		await _open_stairs()


func heal(u: Unit, amount: int) -> void:
	var gained := mini(amount, u.max_hp() - u.hp)
	if gained <= 0 or not u.alive:
		return
	u.hp += gained
	await view.play(&"heal", {"unit": u, "amount": gained})


func set_status(u: Unit, id: StringName, turns: int) -> void:
	if not u.alive or (u.is_heavy() and id == &"rooted"):
		return
	if id != &"encore":
		u.status[id] = maxi(turns, u.status.get(id, 0))
	await view.play(&"status", {"unit": u, "status": id})


func blast(centre: Vector2i, dice: int, source: Unit, spare_friends: bool, style: StringName) -> void:
	await view.play(&"blast", {"cell": centre, "style": style, "from": source.pos if source else centre})
	if run.has(&"paraffin") and (style == &"keg" or (source and source.is_hero)):
		dice += 2
	var hurt_friend := false
	for c in blast_cells(centre):
		if board.opaque(c) or not board.revealed(c):
			continue
		if board.ground.get(c, &"") == &"web":
			board.ground.erase(c)
			await view.play(&"web_gone", {"cell": c})
		var u: Unit = board.units.get(c)
		if u == null or (spare_friends and source and u.is_hero == source.is_hero):
			continue
		var amount := roll(dice).count(Defs.Face.SKULL)
		if u.is_hero:
			amount = mini(amount, 3) - int(run.has(&"oven_gloves"))
			if u.fireproof():
				amount = 0
			if amount > 0 and source and source.is_hero:
				hurt_friend = true
		if amount <= 0:
			await view.play(&"miss", {"unit": u})
			continue
		if source and source.is_hero and not u.is_hero:
			source.damage_dealt += mini(amount, u.hp)
		await damage(u, amount, &"friendly" if u.is_hero and source and source.is_hero else &"blast", source)
	for c in blast_cells(centre):
		if is_keg(c):
			await blow_keg(c, source)
		elif board.props.has(c) and board.props[c].kind in BURNS and board.revealed(c):
			await _smash(c)
			if style == &"fire":
				await ignite(c)
	if style == &"fire":
		await ignite(centre)
	if hurt_friend:
		await say(&"friendly_fire")


func blow_keg(c: Vector2i, source: Unit) -> void:
	board.props.erase(c)
	walk_maps.clear()
	run.count(&"kegs")
	await view.play(&"prop_gone", {"cell": c})
	await blast(c, 4, source, false, &"keg")
	await say(&"keg", {}, 0.5)


func _smash(c: Vector2i) -> void:
	board.props.erase(c)
	walk_maps.clear()
	await view.play(&"prop_gone", {"cell": c})
	if rng.randf() < 0.3:
		gold_found += run.earn(3)
		await view.play(&"coins", {"cell": c, "amount": 3})


## Sets a square on fire for a few turns. Wet squares don't burn, webs burn away.
func ignite(c: Vector2i, turns: int = 3) -> void:
	if board.opaque(c) or board.is_wet(c) or board.is_hole(c) or c == board.stairs or not board.revealed(c):
		return
	if is_keg(c):
		await blow_keg(c, null)
		return
	if board.props.has(c) and board.props[c].blocks:
		return
	if board.ground.get(c, &"") == &"web":
		board.ground.erase(c)
		await view.play(&"web_gone", {"cell": c})
	board.fires[c] = maxi(turns, board.fires.get(c, 0))
	await view.play(&"ignite", {"cell": c})


func _burn(u: Unit) -> void:
	if u.alive and board.fires.has(u.pos) and not u.fireproof():
		await damage(u, 1 - int(u.is_hero and run.has(&"oven_gloves")) + int(not u.is_hero and run.has(&"matches")), &"fire")


## Shoves `u` in a straight line. Walls hurt, holes are final.
func push(u: Unit, d: Vector2i, distance: int, harm: int, source: Unit) -> void:
	if not u.alive or u.is_heavy() or d == Vector2i.ZERO:
		return
	var from := u.pos
	var at := from
	var into := Vector2i(-1, -1)
	var fell := false
	if run.twist == &"mopped":
		distance += 2
	for i in distance:
		var n := at + d
		if board.is_hole(n):
			fell = true
			into = n
			break
		if not board.is_free(n) or not board.revealed(n):
			into = n
			break
		at = n
		if board.is_nasty(n) or board.traps.has(n):
			break
	board.units.erase(from)
	u.pos = at
	board.units[at] = u
	await view.play(&"push", {"unit": u, "from": from, "into": into, "fell": fell})
	if fell:
		if u.is_hero:
			await view.play(&"climb", {"unit": u})
			await damage(u, 2, &"fell")
		else:
			run.count(&"holes")
			u.used[&"gone"] = true
			slain.append(u)
			await view.play(&"fall", {"unit": u, "cell": into})
			await _remove(u, source, false)
			await say(&"fall", {"name": u.title.get_slice(" ", 0)}, 0.8)
		return
	if into.x >= 0:
		var other: Unit = board.units.get(into)
		await damage(u, harm, &"shove", source)
		if other and other.awake:
			await damage(other, 1 + 2 * int(run.has(&"bowling") and source != null and source.is_hero), &"shove", source if source and source.is_hero != other.is_hero else null)
		elif is_keg(into):
			await blow_keg(into, source)
	if u.alive:
		await _arrive(u)


## What the square does to whoever just stopped on it. Returns true if it stopped them for good.
func _arrive(u: Unit) -> bool:
	var c := u.pos
	var caught := false
	if board.traps.has(c) and u.kind != &"kevin":
		caught = true
		await _spring(u)
	if u.alive and board.ground.get(c, &"") == &"web" and webs_hold(u):
		board.ground.erase(c)
		u.move_left = 0
		caught = true
		await view.play(&"web", {"unit": u, "cell": c})
	if board.fires.has(c) and not u.fireproof():
		caught = true
		await _burn(u)
	return caught


func say(topic: StringName, words: Dictionary = {}, chance: float = 1.0) -> void:
	# Uses its own randomness so chatter never changes the dice.
	if chance < 1.0 and randf() > chance:
		return
	await view.play(&"say", {"text": Lore.line(topic, run).format(words), "topic": topic})


func note(text: String) -> void:
	await view.play(&"log", {"text": text})


static func _cap(text: String) -> String:
	return text[0].to_upper() + text.substr(1)


# --- Moving and exploring ----------------------------------------------------

## Walks a path one square at a time. Returns true if something stopped the walker early.
func walk(u: Unit, path: Array[Vector2i], free_move: bool = false) -> bool:
	var walked: Array[Vector2i] = []
	var trapped := false
	var from := u.pos
	for c in path:
		walked.append(c)
		if u.is_hero and board.traps.has(c) and u.kind != &"kevin":
			trapped = true
			break
	# Never stop on top of someone when a path crosses an ally.
	while not walked.is_empty() and board.units.has(walked[-1]) and board.units[walked[-1]] != u:
		if trapped:
			trapped = false
			walked = path.duplicate()
			break
		walked.pop_back()
	if walked.is_empty():
		return true
	board.units.erase(from)
	u.pos = walked[-1]
	board.units[u.pos] = u
	if not free_move:
		u.move_left = maxi(0, u.move_left - walked.size())
	var moves: Array[Dictionary] = [{"unit": u, "from": from, "path": walked}]
	if u.is_hero and not in_combat and party_follows and not trapped:
		moves.append_array(_followers(u))
	await view.play(&"walk", {"moves": moves})
	if u.is_hero and not in_combat:
		# With nobody watching there is time to cut a way through.
		for c in walked:
			if board.ground.get(c, &"") == &"web":
				board.ground.erase(c)
				await view.play(&"web_gone", {"cell": c})
	var caught := false
	if u.is_hero or board.is_nasty(u.pos):
		caught = await _arrive(u)
	if u.is_hero:
		await _spot_traps()
	return caught


func _followers(leader: Unit) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	for h in heroes():
		if h == leader:
			continue
		var tree := board.flood(h.pos, ANY_DISTANCE, func(c: Vector2i) -> bool:
			return board.walkable(c) and c != board.stairs and board.revealed(c) and not board.traps.has(c) and not board.is_nasty(c))
		var best := h.pos
		var best_score := Board.steps(h.pos, leader.pos)
		var ring := board.flood(leader.pos, 4, func(c: Vector2i) -> bool:
			return board.walkable(c) and c != board.stairs and board.revealed(c))
		if ring.has(h.pos):
			best_score = Board.trace(ring, h.pos).size()
			if best_score <= 2:
				continue
		else:
			best_score = ANY_DISTANCE
		for c in ring:
			if not tree.has(c) or not can_stop(h, c) or board.tile(c) == Board.Tile.OPEN_DOOR:
				continue
			var s := Board.trace(ring, c).size()
			if s < best_score:
				best_score = s
				best = c
		if best == h.pos:
			continue
		var path := Board.trace(tree, best)
		var from := h.pos
		board.units.erase(from)
		h.pos = best
		board.units[best] = h
		moves.append({"unit": h, "from": from, "path": path})
	return moves


func _spring(u: Unit) -> void:
	var c := u.pos
	var trap := board.traps[c]
	board.traps.erase(c)
	if u.kind == &"dwarf" and trap.known:
		await view.play(&"trap_gone", {"cell": c})
		await note("The Dwarf takes the trap apart and sells the parts.")
		await find_gold(u, 6)
		await say(&"trap_found")
		return
	await view.play(&"trap", {"cell": c, "unit": u})
	await damage(u, 1 if u.is_hero else 2, &"trap")
	if u.is_hero:
		await say(&"trap")


## Some heroes notice traps and hidden doors when they walk past.
func _spot_traps() -> void:
	for h in heroes():
		var eyes := 0
		if h.kind == &"dwarf": eyes = 2
		if h.has_flag(&"trapsense"): eyes = 3
		if h.kind == &"kevin": eyes = 5
		if eyes == 0:
			continue
		for c: Vector2i in board.traps:
			if not board.traps[c].known and board.revealed(c) and Board.distance(h.pos, c) <= eyes:
				board.traps[c].known = true
				await view.play(&"trap_seen", {"cell": c})


## Marks every trap, mimic and hidden door on the floor.
func show_map() -> void:
	for c: Vector2i in board.traps:
		board.traps[c].known = true
		if board.revealed(c):
			await view.play(&"trap_seen", {"cell": c})
	for r in board.rooms:
		if r.kind == &"secret" and board.tile(r.doors[0]) == Board.Tile.SECRET:
			await find_secret(r.doors[0])


func find_secret(c: Vector2i) -> void:
	board.set_tile(c, Board.Tile.DOOR)
	run.count(&"secrets")
	await view.play(&"secret", {"cell": c})
	if board.revealed(c):
		await say(&"secret")


func _open_door(u: Unit, c: Vector2i) -> void:
	board.set_tile(c, Board.Tile.OPEN_DOOR)
	await view.play(&"door", {"cell": c, "unit": u})
	for r in board.rooms:
		if c in r.doors and not r.revealed:
			await _reveal(r)
	await _spot_traps()


func _reveal(r: Board.Room) -> void:
	r.revealed = true
	var found: Array[Unit] = []
	for m in monsters:
		if m.alive and board.room_at(m.pos) == r:
			m.awake = true
			found.append(m)
	await view.play(&"reveal", {"room": r, "monsters": found})
	if run.has(&"doormat"):
		for m in found:
			if not m.is_heavy():
				m.status[&"rooted"] = 1
	for c in board.traps:
		if board.room_at(c) == r and board.traps[c].known:
			await view.play(&"trap_seen", {"cell": c})
	if r.kind == &"boss":
		return
	if found.is_empty():
		await say(&"reveal_empty", {}, 0.6)
	elif found.any(func(m: Unit) -> bool: return m.affix != &""):
		await say(&"reveal_elite", {}, 0.8)
	else:
		await say(&"reveal", {}, 0.6)


func _use_stairs() -> void:
	if not stairs_open:
		await note("The gate is locked. %s first." % objective_text())
		await say(&"locked")
		return
	if in_combat and not alarm:
		await note("Not with monsters around.")
		return
	result = Result.CLEARED
	if unhurt:
		run.count(&"clean_floors")
	await view.play(&"descend", {})


func _open_stairs() -> void:
	if stairs_open:
		return
	stairs_open = true
	await view.play(&"stairs", {})
	if objective != &"boss" and not alarm:
		await say(&"stairs")


func _open_chest(u: Unit, c: Vector2i, prop: Prop) -> void:
	if prop.mimic:
		board.props.erase(c)
		run.count(&"mimics")
		await view.play(&"prop_gone", {"cell": c})
		var m := await spawn(&"mimic", c)
		await say(&"mimic")
		if m and not in_combat and u.kind != &"kevin":
			await strike(m, u)
		return
	prop.used = true
	run.count(&"chests")
	await view.play(&"chest", {"cell": c})
	await find_gold(u, (rng.randi_range(10, 18) + run.depth * 3) * (3 if run.twist == &"payday" else 1))
	if rng.randf() < 0.55:
		await find_gear(u)
	else:
		await find_potion(u)


func find_gold(u: Unit, amount: int) -> void:
	var got := run.earn(amount)
	gold_found += got
	await view.play(&"loot", {"unit": u, "text": "%d gold" % got, "icon": &"gold"})


func find_potion(u: Unit) -> void:
	var ids: Array[StringName] = [&"healing", &"healing", &"healing", &"rage", &"stone", &"speed", &"smoke", &"tonic", &"mystery"]
	var id := ids[rng.randi_range(0, ids.size() - 1)]
	if run.mutator(&"dry"):
		await find_gold(u, 12)
	elif run.add_potion(id):
		await view.play(&"loot", {"unit": u, "text": Defs.potions[id].title, "icon": id})
	else:
		await note("The potion bag is full.")
		await find_gold(u, 10)


func find_gear(u: Unit) -> void:
	var id := run.random_gear(rng)
	var wearer := run.receive_gear(id, u)
	await view.play(&"loot", {"unit": wearer if wearer else u, "text": Defs.gear[id].title, "icon": id})
	if wearer:
		await note("The %s puts on the %s." % [wearer.title, Defs.gear[id].title])
	else:
		await note("%s goes into the bag." % Defs.gear[id].title)


func find_relic(u: Unit) -> void:
	var options := run.relic_options(rng, 1)
	if options.is_empty():
		await find_gold(u, 60)
		return
	run.add_relic(options[0])
	await view.play(&"relic", {"unit": u, "id": options[0]})


func spot_near(c: Vector2i, least: int) -> Vector2i:
	var tree := board.flood(c, 6, func(n: Vector2i) -> bool: return board.walkable(n) and board.revealed(n))
	if least == 0 and board.is_free(c):
		return c
	for n in tree:
		if board.is_free(n) and Board.steps(n, c) >= maxi(1, least) and not board.traps.has(n) and not board.is_nasty(n) and board.tile(n) == Board.Tile.FLOOR:
			return n
	return Vector2i(-1, -1)


## A cheap monster that fits where we are.
func common_monster() -> StringName:
	var options: Array[StringName] = []
	for kind in Places.biomes[run.biome].monsters:
		if Defs.monsters[kind].min_floor <= run.depth and Defs.monsters[kind].cost <= 2.4:
			options.append(kind)
	if options.is_empty():
		return &"goblin"
	return options[rng.randi_range(0, options.size() - 1)]


func spawn(kind: StringName, c: Vector2i) -> Unit:
	if c.x < 0 or not board.is_free(c):
		return null
	var m := Generator.make_monster(kind, _next_id, plan, rng)
	_next_id += 1
	m.pos = c
	m.awake = true
	monsters.append(m)
	board.units[c] = m
	await view.play(&"spawn", {"unit": m})
	return m


func teleport(u: Unit, to: Vector2i) -> void:
	var from := u.pos
	board.units.erase(from)
	u.pos = to
	board.units[to] = u
	await view.play(&"teleport", {"unit": u, "from": from})
	if u.is_hero:
		await _arrive(u)


func swap(a: Unit, b: Unit) -> void:
	var from_a := a.pos
	var from_b := b.pos
	a.pos = from_b
	b.pos = from_a
	board.units[a.pos] = a
	board.units[b.pos] = b
	await view.play(&"swap", {"a": a, "b": b, "from_a": from_a, "from_b": from_b})
	for u: Unit in [a, b]:
		if u.is_hero or board.is_nasty(u.pos):
			await _arrive(u)


# --- Rounds ------------------------------------------------------------------

## Starts or ends combat after an action, and refreshes the party outside it.
func settle() -> void:
	if result != Result.PLAYING:
		return
	var fighting := not awake_monsters().is_empty()
	if fighting and not in_combat:
		in_combat = true
		round_number = 1
		fight_used.clear()
		round_used.clear()
		_refresh_party()
		await view.play(&"combat", {"on": true})
	elif not fighting:
		var ended := in_combat
		in_combat = false
		rule = &""
		loaded = false
		if ended:
			spite = maxi(0, spite - 2)
			telegraphs.clear()
			# Left-over kegs go back in the bag, or they would block the way.
			for c in planted:
				if is_keg(c):
					board.props.erase(c)
					await view.play(&"prop_gone", {"cell": c})
			planted.clear()
			for c: Vector2i in board.fires.keys():
				await _put_out(c)
			for h in heroes():
				h.status.clear()
				h.cooldowns.clear()
				h.used.erase(&"dodge")
				h.boon_power = 0
		_refresh_party()
		if ended:
			await view.play(&"combat", {"on": false})
			var snack := int(run.has(&"snacks")) + int(heroes().any(func(h: Unit) -> bool: return h.kind == &"bard"))
			if snack > 0:
				for h in heroes():
					await heal(h, snack)


func _put_out(c: Vector2i) -> void:
	board.fires.erase(c)
	await view.play(&"fire_out", {"cell": c})


func _refresh_party() -> void:
	_undo = {}
	for h in heroes():
		h.acted = false
		h.used.erase(&"bloodlust")
		h.used.erase(&"double")
		h.move_left = move_of(h) if in_combat else ANY_DISTANCE
		_stood[h.id] = h.pos


func _new_round() -> void:
	round_number += 1
	run.turns += 1
	fight_used.erase(&"cactus")
	round_used.clear()
	run.best(&"long_fight", round_number)
	for h in heroes():
		_tick(h)
	_refresh_party()
	await view.play(&"round", {"number": round_number})
	for c: Vector2i in planted.keys():
		if round_number - planted[c] >= FUSE or not is_keg(c):
			planted.erase(c)
			if is_keg(c):
				await blow_keg(c, null)
			if result != Result.PLAYING:
				return
	if run.mutator(&"shot_clock") and round_number >= 6:
		await note("The shot clock runs out. Everybody pays.")
		for h in heroes():
			await damage(h, 1, &"clock")
		if result != Result.PLAYING:
			return
	if alarm and awake_monsters().size() < 6:
		var h := heroes()[rng.randi_range(0, heroes().size() - 1)]
		await spawn(common_monster(), spot_near(h.pos, 3))


func _tick(u: Unit) -> void:
	for key: StringName in u.status.keys():
		u.status[key] -= 1
		if u.status[key] <= 0:
			u.status.erase(key)
	for key: StringName in u.cooldowns.keys():
		u.cooldowns[key] = maxi(0, u.cooldowns[key] - 1)


func _zargon_turn() -> void:
	await view.play(&"zargon", {})
	walk_maps.clear()
	# Standing in a fire through your own turn costs you.
	for h in heroes():
		await _burn(h)
		if rule == &"chairs" and h.alive and h.pos == _stood.get(h.id, h.pos) and not h.has_status(&"rooted"):
			await note("The %s didn't change seats." % h.title)
			await damage(h, 1, &"chairs")
	if result != Result.PLAYING:
		return
	rule = &""
	loaded = false
	await Cheats.consider(self)
	if result != Result.PLAYING:
		return
	await _land_telegraphs()
	for m in awake_monsters():
		if result != Result.PLAYING:
			return
		if m.alive and m.has_status(&"meeting"):
			await view.play(&"status", {"unit": m, "status": &"meeting"})
			await _burn(m)
			_tick(m)
		elif m.alive:
			await Minds.act(self, m)
			await _burn(m)
			if m.alive and m.affix == &"healing":
				await heal(m, 1)
			_tick(m)
	for c: Vector2i in board.fires.keys():
		board.fires[c] -= 1
		if board.fires[c] <= 0:
			await _put_out(c)


func telegraph(m: Unit, cells: Array[Vector2i], dice: int, title: String, follows: bool = false) -> void:
	var t := Telegraph.new()
	t.source = m
	t.cells = cells.filter(func(c: Vector2i) -> bool: return not board.opaque(c))
	t.dice = dice
	t.title = title
	t.follows = follows
	telegraphs.append(t)
	await view.play(&"telegraph", {"cells": t.cells, "unit": m})


func danger() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t in telegraphs:
		out.append_array(t.cells.filter(func(c: Vector2i) -> bool: return not board.opaque(c)))
	return out


func _land_telegraphs() -> void:
	var due := telegraphs
	telegraphs = []
	for t in due:
		if not t.source.alive or result != Result.PLAYING:
			continue
		if t.follows:
			# The fuse ran out.
			await damage(t.source, 99, &"blast")
			continue
		await view.play(&"slam", {"cells": t.cells, "unit": t.source, "title": t.title})
		for c in t.cells:
			var u: Unit = board.units.get(c)
			if u and u != t.source:
				var amount := roll(t.dice).count(Defs.Face.SKULL)
				if u.is_hero:
					amount -= roll(defence_dice(u)).count(Defs.Face.WHITE)
				if t.title == Minds.BREATH and u.fireproof():
					amount = 0
				if amount > 0:
					await damage(u, amount, &"slam")
				else:
					await view.play(&"miss", {"unit": u})
			elif is_keg(c):
				await blow_keg(c, null)
			if t.title == Minds.BREATH and (c.x + c.y) % 2 == 0:
				await ignite(c, 2)
		if t.source.alive and t.source.kind == &"slime_queen" and not t.cells.is_empty():
			# She goes where she lands.
			var middle := t.cells[t.cells.size() / 2]
			if board.is_free(middle) and board.revealed(middle) and not board.is_nasty(middle):
				await teleport(t.source, middle)


## Homage to the terminal version: M>E2 creates or removes a monster.
func toggle_monster(c: Vector2i) -> bool:
	if busy or result != Result.PLAYING or not board.revealed(c):
		return false
	var u: Unit = board.units.get(c)
	if u and (u.is_hero or u.is_boss()):
		return false
	busy = true
	run.count(&"my_command")
	await say(&"my_command")
	if u:
		await damage(u, 99, &"blast")
	else:
		await spawn(common_monster(), c)
	await settle()
	busy = false
	return true
