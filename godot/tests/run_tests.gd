extends SceneTree
## godot/tests/run.sh runs everything, split into parallel parts.
## One part alone: godot --headless --path godot --script tests/run_tests.gd -- --part=rules
## Parts: maps, goals, rules, easy, medium, impossible. Bot parts also take --party=0..4 and --runs=N.

var _checks := 0
var _failures := 0


func _initialize() -> void:
	var part := _arg("part", "all")
	if part in ["all", "maps"]:
		_test_generator()
		_test_routes()
	if part in ["all", "goals"]:
		await _test_goals()
	if part in ["all", "rules"]:
		_test_commands()
		await _test_combat_rules()
		await _test_reach_rules()
		await _test_objection()
		await _test_shoves()
		await _test_ground()
		await _test_new_heroes()
		await _test_kits()
		await _test_signed_relics()
		await _test_new_bosses()
		_test_gifts()
		_test_challenge()
		_test_feats()
		await _test_original()
		_test_voice()
		await _test_relics()
		await _test_new_monsters()
		await _test_events()
		_test_profile()
		await _test_save()
	for difficulty in [1, 2, 3]:
		if part in ["all", Defs.DIFFICULTY_NAMES[difficulty].to_lower()]:
			await _test_bot_runs(difficulty)
	print("%s: %d checks, %d failures" % [part, _checks, _failures])
	quit(1 if _failures > 0 else 0)


func _arg(key: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % key):
			return arg.get_slice("=", 1)
	return fallback


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAILED: ", what)


func _party(kinds: Array[StringName] = [&"barbarian", &"dwarf", &"elf", &"wizard"], seed_value: int = 1) -> Run:
	return Run.start(kinds, 2, seed_value)


## A bare 12x12 room with the party where the test wants it and no monsters.
func _arena(run: Run) -> Dungeon:
	var d := Dungeon.new(run, Presenter.new())
	d.board = Board.new(Vector2i(14, 14))
	d.board.add_room(Rect2i(1, 1, 12, 12)).revealed = true
	d.monsters.clear()
	for i in run.heroes.size():
		_put(d, run.heroes[i], Vector2i(1 + i, 12))
	d.objective = &"boss"
	return d


func _put(d: Dungeon, u: Unit, c: Vector2i) -> void:
	if d.board.units.get(u.pos) == u:
		d.board.units.erase(u.pos)
	u.pos = c
	d.board.units[c] = u


func _foe(d: Dungeon, kind: StringName, c: Vector2i, hp: int = 50) -> Unit:
	var m := Unit.monster(kind, 900 + d.monsters.size())
	m.base_hp = hp
	m.hp = hp
	m.awake = true
	d.monsters.append(m)
	_put(d, m, c)
	return m


func _test_commands() -> void:
	var move := Commands.parse(" b>l3u2 ")
	check(move.type == &"move" and move.hero == &"barbarian" and move.steps.size() == 5, "B>L3U2 parses")
	check(Commands.parse("D>A*E2").cell == Vector2i(4, 1), "D>A*E2 targets column 5, row 2")
	check(Commands.parse("M>AA10").cell == Vector2i(26, 9), "columns continue after Z")
	for bad: String in ["", "B", "Z>L1", "B>L", "B>L0", "E>A*", "M>4", "B>Q2"]:
		check(Commands.parse(bad).type == &"invalid", "'%s' is rejected" % bad)
	check(Board.label(Vector2i(27, 0)) == "AB1", "labels match the parser")


func _test_generator() -> void:
	var biomes: Array[StringName] = []
	biomes.assign(Places.biomes.keys())
	var twists: Array[StringName] = [&""]
	twists.append_array(Places.twists.keys())
	var jobs: Array[StringName] = [&"purge", &"key", &"seals", &"heist"]
	for depth in range(1, 13):
		for s in 24:
			var rng := _rng(s * 1000 + depth)
			var plan := Generator.Plan.make(depth, 2, 4, biomes[s % biomes.size()])
			plan.twist = twists[s % twists.size()]
			if plan.objective == &"boss":
				plan.boss = Places.boss_of(depth, Places.cast_for(_rng(s)))
			plan.elites = 3 if plan.twist == &"elites" else 0
			if s % 2 == 0:
				plan.events.append(&"stew")
			if plan.objective != &"boss":
				plan.objective = jobs[s % jobs.size()]
			var b := Generator.build(plan, rng)
			var where := "floor %d seed %d (%s, %s)" % [depth, s, plan.biome, plan.objective]
			check(b != null and Generator.connected(b), "%s is connected" % where)
			if b == null:
				continue
			check(b.rooms.size() == Generator.rooms_for(depth), "%s has the right room count" % where)
			check(Board.DIRS.any(func(dir: Vector2i) -> bool: return b.walkable(b.stairs + dir)), "stairs can be used on %s" % where)
			var bosses := b.units.values().filter(func(u: Unit) -> bool: return u.is_boss()).size()
			check(bosses == (1 if plan.objective == &"boss" else 0), "boss count on %s" % where)
			var kinds := b.props.values().map(func(p: Board.Prop) -> StringName: return p.kind)
			check(kinds.count(&"seal") == (3 if plan.objective == &"seals" else 0), "seal count on %s" % where)
			check(kinds.count(&"idol") == (1 if plan.objective == &"heist" else 0), "idol count on %s" % where)
			for r in b.rooms:
				check(not r.doors.is_empty(), "every room has a door on %s" % where)
			for c: Vector2i in b.units:
				check(b.walkable(c), "nobody starts in a hole on %s" % where)
	var same := Generator.build(Generator.Plan.make(5), _rng(7)).tiles == Generator.build(Generator.Plan.make(5), _rng(7)).tiles
	check(same, "the same seed builds the same floor")


func _rng(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _test_combat_rules() -> void:
	var d := _arena(_party())
	var skulls := 0
	var faces := d.roll(60000)
	skulls = faces.count(Defs.Face.SKULL)
	check(absf(skulls / 60000.0 - 0.5) < 0.02, "half the faces are skulls")
	check(absf(faces.count(Defs.Face.BLACK) / 60000.0 - 1.0 / 6.0) < 0.02, "one face is a black shield")
	var barb := d.run.heroes[0]
	var foe := _foe(d, &"goblin", barb.pos + Vector2i.UP, 1)
	await d.settle()
	check(d.in_combat, "an awake monster starts combat")
	barb.boons[&"bloodlust"] = 1
	await d.damage(foe, 1, &"attack", barb)
	check(not foe.alive and barb.kills == 1 and not d.board.units.has(foe.pos), "a dead monster leaves the board")
	await d.settle()
	check(not d.in_combat, "combat ends with the last monster")
	barb.boons[&"stubborn"] = 1
	await d.damage(barb, 99, &"attack")
	check(barb.alive and barb.hp == 1, "too angry to die works once")
	await d.damage(barb, 99, &"attack")
	check(not barb.alive, "and only once")
	var slime := _foe(d, &"slime", Vector2i(6, 6), 1)
	await d.damage(slime, 5, &"attack", d.run.heroes[1])
	check(d.awake_monsters().size() == 2, "a slime splits in two")
	d.board.props[Vector2i(5, 3)] = Board.Prop.new(&"keg")
	d.board.props[Vector2i(6, 3)] = Board.Prop.new(&"keg")
	await d.blow_keg(Vector2i(5, 3), null)
	check(d.board.props.is_empty(), "kegs set off other kegs")


func _test_reach_rules() -> void:
	var d := _arena(_party())
	var at := Vector2i(6, 6)
	var hero_of := func(kind: StringName) -> Unit:
		for h in d.run.heroes:
			if h.kind == kind: return h
		return null
	var can_hit := func(kind: StringName, offset: Vector2i) -> bool:
		var h: Unit = hero_of.call(kind)
		_put(d, h, at)
		var m := _foe(d, &"orc", at + offset)
		var ok := m.pos in d.targets(h, at)
		d.board.units.erase(m.pos)
		_put(d, h, Vector2i(12, 12))
		d.monsters.clear()
		return ok
	check(can_hit.call(&"barbarian", Vector2i(1, 0)) and not can_hit.call(&"barbarian", Vector2i(1, 1)), "barbarian reach")
	check(can_hit.call(&"dwarf", Vector2i(1, 1)) and not can_hit.call(&"dwarf", Vector2i(2, 0)), "dwarf reach")
	check(can_hit.call(&"elf", Vector2i(4, 0)) and not can_hit.call(&"elf", Vector2i(1, 0)), "elf shoots far, not close")
	check(not can_hit.call(&"elf", Vector2i(2, 2)), "elf can't shoot diagonals")
	d.board.props[at + Vector2i(2, 0)] = Board.Prop.new(&"table")
	check(not can_hit.call(&"elf", Vector2i(4, 0)), "furniture blocks arrows")
	check(can_hit.call(&"wizard", Vector2i(4, 0)), "zaps pass furniture")
	d.rule = &"no_diagonals"
	check(not can_hit.call(&"dwarf", Vector2i(1, 1)), "a house rule cancels diagonals")
	d.rule = &""
	var elf: Unit = hero_of.call(&"elf")
	elf.boons[&"queen"] = 1
	elf.boons[&"point_blank"] = 1
	check(can_hit.call(&"elf", Vector2i(3, 3)) and can_hit.call(&"elf", Vector2i(1, 0)), "elf boons bend the rules")


func _hero(d: Dungeon, kind: StringName) -> Unit:
	for h in d.run.heroes:
		if h.kind == kind: return h
	return null


func _test_shoves() -> void:
	var d := _arena(_party())
	var dwarf := _hero(d, &"dwarf")
	var barbarian := _hero(d, &"barbarian")
	_put(d, dwarf, Vector2i(5, 5))
	var foe := _foe(d, &"orc", Vector2i(6, 5))
	await d.settle()
	await d.use_ability(dwarf, &"shove", foe.pos)
	check(foe.pos == Vector2i(7, 5) and foe.hp == 50 and dwarf.acted, "a shove moves a monster one square")
	_put(d, barbarian, Vector2i(6, 5))
	_put(d, foe, Vector2i(7, 5))
	await d.use_ability(barbarian, &"shove", foe.pos)
	check(foe.pos == Vector2i(9, 5), "the barbarian shoves two squares")
	d.board.props[Vector2i(10, 5)] = Board.Prop.new(&"crate")
	await d.push(foe, Vector2i.RIGHT, 1, 1, dwarf)
	check(foe.pos == Vector2i(9, 5) and foe.hp == 49, "furniture hurts")
	var other := _foe(d, &"orc", Vector2i(9, 6))
	await d.push(foe, Vector2i.DOWN, 1, 1, dwarf)
	check(foe.hp == 48 and other.hp == 49, "so do other monsters, and it is mutual")
	d.board.ground[Vector2i(9, 4)] = &"lava"
	await d.push(foe, Vector2i.UP, 1, 1, dwarf)
	check(not foe.alive and dwarf.kills == 1 and not Minds.can_return(d, foe), "lava is final")
	var golem := _foe(d, &"golem", Vector2i(5, 6))
	check(golem.pos not in d.ability_cells(dwarf, &"shove"), "golems can't be shoved")
	var hp := dwarf.hp
	d.board.ground[Vector2i(5, 4)] = &"pit"
	await d.push(dwarf, Vector2i.UP, 1, 1, golem)
	check(dwarf.alive and dwarf.hp == hp - 2 and dwarf.pos == Vector2i(5, 5), "heroes climb back out")


func _test_ground() -> void:
	var d := _arena(_party())
	var barbarian := _hero(d, &"barbarian")
	var elf := _hero(d, &"elf")
	var wizard := _hero(d, &"wizard")
	_put(d, barbarian, Vector2i(2, 5))
	_foe(d, &"orc", Vector2i(11, 2))
	await d.settle()
	d.board.ground[Vector2i(4, 5)] = &"web"
	check(d.reach(barbarian).get(Vector2i(5, 5), Vector2i(4, 5)) != Vector2i(4, 5), "paths go around webs")
	await d.move_hero(barbarian, Vector2i(4, 5))
	check(barbarian.move_left == 0 and not d.board.ground.has(Vector2i(4, 5)), "a web holds whoever walks in")
	check(d.undoable() == null, "no undo after a web")
	_put(d, elf, Vector2i(2, 7))
	d.board.ground[Vector2i(3, 7)] = &"web"
	await d.move_hero(elf, Vector2i(3, 7))
	check(elf.move_left > 0, "elves ignore webs")
	check(d.undoable() == elf and await d.undo_move() and elf.pos == Vector2i(2, 7), "a clean step can be undone")
	await d.ignite(Vector2i(8, 8))
	var orc := _foe(d, &"orc", Vector2i(8, 9))
	await d.push(orc, Vector2i.UP, 1, 1, null)
	check(orc.hp == 49, "fire burns whoever lands in it")
	d.board.ground[Vector2i(8, 11)] = &"water"
	await d.ignite(Vector2i(8, 11))
	check(not d.board.fires.has(Vector2i(8, 11)), "water doesn't burn")
	d.board.ground[Vector2i(9, 11)] = &"water"
	var wet := _foe(d, &"slime", Vector2i(8, 11))
	var also := _foe(d, &"slime", Vector2i(9, 11))
	check(d.defence_dice(wet) == wet.def_dice() - 1, "water costs a defence die")
	_put(d, wizard, Vector2i(8, 6))
	await d._shock(wizard, wet.pos)
	check(also.hp == 49 and wet.hp == 50, "a zap spreads through water")
	d.board.ground[Vector2i(6, 2)] = &"pit"
	check(not d.reach(elf, 99).has(Vector2i(6, 2)), "nobody walks into a pit")


func _test_new_heroes() -> void:
	var d := _arena(_party([&"rogue", &"bard", &"kevin", &"barbarian"]))
	var rogue := _hero(d, &"rogue")
	var bard := _hero(d, &"bard")
	var kevin := _hero(d, &"kevin")
	var barbarian := _hero(d, &"barbarian")
	var foe := _foe(d, &"orc", Vector2i(6, 6))
	await d.settle()
	_put(d, rogue, Vector2i(6, 7))
	var alone := d.attack_dice(rogue, foe)
	_put(d, kevin, Vector2i(5, 5))
	check(d.attack_dice(rogue, foe) == alone + 2, "the rogue likes company")
	await d.use_ability(rogue, &"vanish", rogue.pos)
	check(rogue.pos not in d.targets(foe, foe.pos), "monsters can't attack what they can't see")
	check(Minds._pick(d, foe, Vector2i(5, 6), null) == kevin, "with nobody else around, Kevin will do")
	_put(d, barbarian, Vector2i(4, 6))
	check(Minds._pick(d, foe, Vector2i(5, 6), null) == barbarian, "otherwise nobody remembers Kevin")
	await d.use_ability(bard, &"ballad", bard.pos)
	check(bard.has_status(&"inspired") and not bard.acted, "a ballad is free")
	barbarian.acted = true
	_put(d, bard, Vector2i(3, 6))
	await d.use_ability(bard, &"encore", barbarian.pos)
	check(not barbarian.acted and bard.acted, "an encore gives the action back")
	var chair := Vector2i(4, 5)
	d.board.props[chair] = Board.Prop.new(&"table")
	await d.use_ability(kevin, &"throw", foe.pos)
	check(not d.board.props.has(chair) and kevin.acted, "Kevin throws the furniture")
	kevin.acted = false
	foe.hp = 3
	await d.use_ability(kevin, &"clock_out", foe.pos)
	check(not foe.alive and foe not in d.slain, "and sends people home")


func _test_kits() -> void:
	var run := Run.start([&"barbarian", &"dwarf", &"elf", &"wizard"], 2, 1, [], 0, [&"barbarian", &"dwarf", &"elf", &"wizard"])
	var d := _arena(run)
	var bouncer := _hero(d, &"barbarian")
	check(bouncer.title == "Bouncer" and bouncer.abilities() == Defs.kits[&"barbarian"].abilities, "a second kit changes the page")
	for h in run.heroes:
		for id in run.boon_options(h):
			check(not Defs.BOON_NEEDS.has(id) or Defs.BOON_NEEDS[id] in h.abilities(), "%s can use %s" % [h.title, id])
	_put(d, bouncer, Vector2i(3, 3))
	var foe := _foe(d, &"orc", Vector2i(4, 3))
	await d.settle()
	await d.use_ability(bouncer, &"throw_out", foe.pos)
	check(foe.pos == Vector2i(7, 3) and foe.hp == 50, "the bouncer throws three squares")
	var sapper := _hero(d, &"dwarf")
	_put(d, sapper, Vector2i(7, 7))
	await d.use_ability(sapper, &"plant", Vector2i(8, 7))
	check(d.is_keg(Vector2i(8, 7)) and not sapper.acted, "planting a keg is free")
	var fencer := _hero(d, &"elf")
	_put(d, fencer, Vector2i(6, 3))
	var hp := foe.hp
	await d.use_ability(fencer, &"flurry", foe.pos)
	check(fencer.acted and foe.hp <= hp, "a flurry is an attack")
	await d.use_ability(fencer, &"leap", Vector2i(6, 6))
	check(fencer.pos == Vector2i(6, 6), "a leap lands where it was aimed")
	var intern := _hero(d, &"wizard")
	_put(d, intern, Vector2i(9, 3))
	await d.use_ability(intern, &"gust", foe.pos)
	check(foe.pos == Vector2i(5, 3) and not intern.acted, "a gust blows people away")
	_put(d, fencer, Vector2i(5, 4))
	hp = fencer.hp
	await d.use_ability(intern, &"freeze", foe.pos)
	check(foe.has_status(&"rooted") and fencer.hp == hp, "air conditioning only bothers monsters")
	run = Run.start([&"rogue", &"bard", &"kevin"], 2, 1, [], 0, [&"rogue", &"bard", &"kevin"])
	d = _arena(run)
	var thief := _hero(d, &"rogue")
	var drummer := _hero(d, &"bard")
	var manager := _hero(d, &"kevin")
	_put(d, thief, Vector2i(5, 5))
	_put(d, manager, Vector2i(8, 8))
	_put(d, drummer, Vector2i(4, 9))
	foe = _foe(d, &"orc", Vector2i(5, 6))
	foe.carries_key = true
	await d.settle()
	var gold := run.gold
	await d.use_ability(thief, &"rob", foe.pos)
	check(run.gold > gold and d.stairs_open and not thief.acted, "a pickpocket takes the key too")
	thief.cooldowns.clear()
	check(d.ability_cells(thief, &"rob").is_empty(), "but only once")
	var left := thief.move_left
	await d.use_ability(drummer, &"march", drummer.pos)
	check(thief.move_left == left + 3, "a march moves everyone")
	hp = foe.hp
	await d.use_ability(drummer, &"crescendo", foe.pos)
	check(foe.hp == hp - 1, "a crescendo hurts")
	await d.use_ability(manager, &"meeting", foe.pos)
	var health := thief.hp
	d.calm = true
	await d.end_turn()
	check(thief.hp == health and foe.pos == Vector2i(5, 6) and not foe.has_status(&"meeting"), "a meeting takes a whole turn")
	run.save()
	check(Run.load_saved().heroes.all(func(h: Unit) -> bool: return h.second), "kits survive a save")
	Run.clear_save()


func _test_signed_relics() -> void:
	var run := _party()
	run.add_relic(&"pathfinding")
	run.add_relic(&"reset")
	run.add_relic(&"bubble_wrap")
	var d := _arena(run)
	var barbarian := _hero(d, &"barbarian")
	_put(d, barbarian, Vector2i(1, 6))
	for y in range(1, 13):
		if y != 12:
			_foe(d, &"orc", Vector2i(2, y))
	await d.settle()
	check(d.reach(barbarian).has(Vector2i(3, 6)), "good pathfinding goes through monsters")
	await d.damage(barbarian, 6, &"slam")
	check(barbarian.hp == 8, "bubble wrap takes the first hit")
	barbarian.cooldowns[&"cleave"] = 3
	await d.damage(barbarian, 6, &"slam")
	check(barbarian.hp == 4 and barbarian.ability_ready(&"cleave"), "the great reset")
	await d.damage(barbarian, 3, &"slam")
	check(barbarian.hp == 1, "happens once per floor")
	run.add_relic(&"mulligan")
	run.fate = 0
	d.view = Objector.new()
	(d.view as Objector).always = true
	var foe := _foe(d, &"orc", Vector2i(8, 8))
	foe.base_def = 60
	await d.strike(barbarian, foe)
	check(run.fate == 0 and run.rerolls == 1, "a mulligan is free")
	await d.strike(barbarian, foe)
	check(run.rerolls == 1, "and there is only one")


func _test_new_bosses() -> void:
	var d := _arena(_party())
	var barbarian := _hero(d, &"barbarian")
	_put(d, barbarian, Vector2i(6, 6))
	var doris := _foe(d, &"slime_queen", Vector2i(6, 4), 40)
	await d.settle()
	var there := d.awake_monsters().size()
	await d.damage(doris, 3, &"attack", barbarian)
	check(d.awake_monsters().size() == there + 1, "bits of Doris come off")
	d.round_number = 2
	await Minds.act(d, doris)
	check(barbarian.pos in d.danger(), "Doris jumps at people")
	var spot := barbarian.pos
	_put(d, barbarian, Vector2i(11, 11))
	await d._land_telegraphs()
	check(doris.pos == spot, "and lands where they were")
	d = _arena(_party())
	barbarian = _hero(d, &"barbarian")
	_put(d, barbarian, Vector2i(6, 6))
	var nigel := _foe(d, &"lich", Vector2i(6, 3), 20)
	nigel.used[&"half"] = true
	d.board.props[Vector2i(2, 2)] = Board.Prop.new(&"server")
	await d.settle()
	d.round_number = 1
	await Minds.act(d, nigel)
	check(barbarian.pos in d.danger(), "Nigel pushes an update")
	await d.damage(nigel, 99, &"attack", barbarian)
	check(nigel.alive and nigel.hp == 6 and d._server().x < 0, "Nigel restarts from a server")
	await d.damage(nigel, 99, &"attack", barbarian)
	check(not nigel.alive, "and has no more servers")


func _test_gifts() -> void:
	for g in Run.gifts:
		var run := _party()
		run.take_gift(g.id)
		check(run.gift == g.id and run.gold >= 0 and run.heroes.all(func(h: Unit) -> bool: return h.hp == h.max_hp()), "%s can be unwrapped" % g.title)
	for s in 30:
		var ids := Run.start([&"elf"], 2, s, [&"dry", &"no_fate"]).gift_options().map(func(g: Run.GiftDef) -> StringName: return g.id)
		check(ids.size() == 3 and &"minibar" not in ids and &"horseshoe" not in ids, "no useless gifts")
	var hard := Run.start([&"elf"], 2, 5, [], 10)
	check(hard.fate == 0 and is_equal_approx(hard.bonus(), 2.0), "Grudge 10 starts empty-handed and doubles the score")
	check(hard.doors(5).all(func(r: Places.Route) -> bool: return r.twist != &""), "and every floor has a twist")


func _test_challenge() -> void:
	var run := Run.start([&"rogue", &"elf", &"kevin"], 3, 987654321987, [&"dry", &"crowd"], 7, [&"elf"])
	run.depth = 6
	run.gold = 312
	var code := Challenge.of(run)
	var back := Challenge.read("hey, beat this: %s !!" % code)
	check(back != null, "a code can be read out of a message")
	var again := back.start()
	check(again.letters() == run.letters() and again.seed_value == run.seed_value and again.grudge == 7 and again.cast == run.cast, "a challenge is the same dungeon")
	check(again.mutators.size() == 2 and again.difficulty == 3 and again.target == run.score() and _hero_in(again, &"elf").second and not _hero_in(again, &"rogue").second, "with the same rules, kits and a score to beat")
	check(Challenge.read(code.replace("-3", "-2")) == null and Challenge.read("HQ-") == null and Challenge.read("") == null, "a mistyped code is refused")
	check(Challenge.RULES.size() == Run.mutator_defs.size(), "every house rule fits in a code")


func _hero_in(run: Run, kind: StringName) -> Unit:
	return run.heroes.filter(func(h: Unit) -> bool: return h.kind == kind)[0]


## Lines are matched to recordings by their words, so a reworded one would go quiet.
func _test_voice() -> void:
	var sound: GDScript = load("res://src/sound.gd")
	for topic: StringName in Lore.LINES:
		for text: String in Lore.LINES[topic]:
			if "{" not in text:
				check(ResourceLoader.exists("res://assets/audio/voice/%s.ogg" % sound.slug(text)), "\"%s\" is recorded" % text)


## The 2025 game, against what engine.c does.
func _test_original() -> void:
	for level in range(1, 9):
		for difficulty in range(1, 4):
			var g := Original.make("BDEW", difficulty, level * 10 + difficulty)
			while g.level < level:
				g.next_level()
			check(g.size == Vector2i(15 + 2 * (level - 1), 9 + 2 * (level - 1)), "the original board grows by two")
			check(g._connected(), "level %d of the original is all one piece" % level)
			check(g.monsters.size() >= level and g.monsters.size() <= level * 2 * difficulty, "one to %d monsters a room" % (2 * difficulty))
			check(g.monsters.all(func(m: Original.Monster) -> bool: return m.health > 3 * (difficulty - 1) and m.health <= 3 * difficulty), "monsters have the right health")
			check(g.heroes.all(func(h: Original.Hero) -> bool: return g.hero_at(h.at) == h), "everybody has a square")
	check(Original.column(0) == "A" and Original.column(25) == "Z" and Original.column(26) == "AA", "columns are lettered like a spreadsheet")
	check(Original.read_party("b, w") == "BW" and Original.read_party("BB") == "" and Original.read_party("all") == "BDEW", "parties are read like the original")
	var g := Original.make("BE", 1, 4)
	for m: Original.Monster in g.monsters.duplicate():
		g._kill(m)
	var e := g.hero(&"elf")
	var said: Array = await g.apply(Commands.parse("E>U99"))
	check(not said[0] and said[1] == "Elf can move at most 12 squares per turn.", "movement has a limit")
	said = await g.apply(Commands.parse("D>U1"))
	check(said[1] == "That hero is not in this party.", "only the party can act")
	for d in Original.AROUND:
		if g.cell(e.at + d) == Original.Cell.FLOOR:
			await g.apply(Commands.parse("M>" + Original.name_of(e.at + d)))
			said = await g.apply(Commands.parse("E>A*" + Original.name_of(e.at + d)))
			break
	check(not said[0] and said[1].begins_with("Elf needs a non-adjacent"), "the elf can't shoot next to her")
	var turns := 0
	while not g.lost() and turns < 200:
		var words := await g.zargon()
		check(words[0].begins_with("Zargon played: "), "Zargon reports in")
		turns += 1
	check(g.lost() and not e.alive() and g.taken >= 14, "one monster gets everybody in the end")


func _test_feats() -> void:
	var blank := Run.new()
	var ids := {}
	for f in Feats.all:
		check(not ids.has(f.id), "%s is listed once" % f.id)
		ids[f.id] = true
		check(f.measure.call(blank) is int, "%s can be measured" % f.id)
		check(ResourceLoader.exists("res://assets/icons/%s.png" % f.icon), "%s has a picture" % f.id)
	for set_of in Feats.DICE:
		check(int(set_of[2]) < Feats.all.size(), "%s dice can be earned" % set_of[1])


func _test_relics() -> void:
	var run := _party()
	var d := _arena(run)
	var barbarian := _hero(d, &"barbarian")
	var foe := _foe(d, &"orc", Vector2i(6, 6), 3)
	var near := _foe(d, &"orc", Vector2i(7, 6), 3)
	await d.settle()
	var base := d.attack_dice(barbarian, foe)
	run.add_relic(&"party_hat")
	run.add_relic(&"own_dice")
	check(d.attack_dice(barbarian, foe) == base + 3, "dice relics add up")
	run.add_relic(&"dominoes")
	await d.damage(foe, 3, &"attack", barbarian)
	check(near.hp == 2, "dominoes fall")
	run.add_relic(&"insurance")
	await d.damage(barbarian, 99, &"slam")
	check(barbarian.alive and barbarian.hp == 3, "insurance pays once")
	await d.damage(barbarian, 99, &"slam")
	check(not barbarian.alive, "and once only")
	run.add_relic(&"spare_dice")
	check(run.fate == 5 and run.fate_limit() == 8, "spare fate raises the limit")
	check(run.relic_options(_rng(1), 99).size() == Relics.all.size() - run.relics.size() - Relics.SIGNED.size(), "owned relics are not offered again")
	var full := run.price(100)
	run.add_relic(&"coupons")
	check(run.price(100) == full * 3 / 4, "coupons work")


func _test_new_monsters() -> void:
	var d := _arena(_party())
	var barbarian := _hero(d, &"barbarian")
	_put(d, barbarian, Vector2i(6, 6))
	var bomber := _foe(d, &"bomber", Vector2i(6, 4), 1)
	await d.settle()
	await Minds.act(d, bomber)
	check(d.telegraphs.size() == 1 and bomber.pos in d.danger(), "the bomber lights its fuse")
	await d._land_telegraphs()
	check(not bomber.alive and d.telegraphs.is_empty(), "and goes off a turn later")
	var spider := _foe(d, &"spider", Vector2i(10, 6))
	await Minds.act(d, spider)
	check(barbarian.has_status(&"rooted") and barbarian.move_points() == 0, "webs pin heroes down")
	var medic := _foe(d, &"shaman", Vector2i(10, 2), 4)
	var healed: Array[bool] = []
	for i in 4:
		medic.hp = 1
		await Minds.act(d, medic)
		healed.append(medic.hp > 1)
		d._tick(medic)
	check(healed == [true, false, true, false], "a shaman looks after herself every other turn")
	await d.damage(medic, 9, &"attack", barbarian)
	var dead := _foe(d, &"skeleton", Vector2i(3, 3), 4)
	await d.damage(dead, 9, &"attack", barbarian)
	var boss := _foe(d, &"necromancer", Vector2i(5, 3))
	await Minds.act(d, boss)
	check(dead.alive and dead.hp == 2, "necromancers raise the dead")
	d.board.set_tile(Vector2i(9, 9), Board.Tile.WALL)
	var ghost := _foe(d, &"ghost", Vector2i(9, 10))
	check(Vector2i(9, 8) in d.reach(ghost, 2) and not d.can_stop(ghost, Vector2i(9, 9)), "ghosts pass through walls but don't stop in them")
	var dragon := _foe(d, &"dragon", Vector2i(6, 2))
	d.round_number = 1
	await Minds.act(d, dragon)
	check(barbarian.pos in d.danger(), "Brenda aims her breath at the nearest hero")
	dragon.hp = 26
	await d.damage(dragon, 2, &"attack", barbarian)
	check(dragon.used.has(&"half") and not d.board.fires.is_empty(), "and burns the room at half health")


func _test_goals() -> void:
	for job: StringName in [&"seals", &"heist"]:
		var found := false
		for s in 60:
			var run := _party([&"barbarian", &"dwarf", &"elf", &"wizard"], s)
			run.depth = 4
			var d := Dungeon.new(run, Bot.Mind.new(run))
			if d.objective != job:
				continue
			found = true
			for h in run.heroes:
				h.base_hp = 500
				h.hp = 500
				h.base_atk = 12
			await Bot.play_floor(d)
			check(d.result == Dungeon.Result.CLEARED, "the bot can finish a %s floor (seed %d)" % [job, s])
			if job == &"heist":
				check(run.tally.get(&"heists", 0) == 1, "with the idol")
		check(found, "%s floors come up" % job)


func _test_events() -> void:
	for id: StringName in Events.all:
		for choice in Events.all[id].choices.size():
			var run := _party()
			run.gold = 100
			var d := _arena(run)
			var u := run.heroes[0]
			u.boons[&"sharp"] = 1
			u.gear[&"weapon"] = &"stick"
			check(Events.block(id, choice, run, u) == "", "%s %d can be chosen" % [id, choice])
			var used := await Events.resolve(d, u, id, choice)
			check(used == (choice < Events.all[id].choices.size() - 1), "%s %d is used up" % [id, choice])
			check(run.gold >= 0 and u.hp > 0, "%s %d leaves the hero standing" % [id, choice])
	var broke := _party()
	broke.gold = 0
	check(Events.block(&"vending", 0, broke, broke.heroes[0]) != "", "no gold, no potion")


func _test_routes() -> void:
	for depth in range(1, 14):
		var routes := Places.routes(depth, _rng(depth))
		check(routes.size() == (1 if depth == 1 or depth % 3 == 0 else 3), "floor %d offers the right doors" % depth)
		for r in routes:
			check(r.title() != "" and Places.rewards.has(r.reward), "route has a name and a reward")
	check(Places.boss_of(3) == &"ogre" and Places.boss_of(6) == &"dragon" and Places.boss_of(9) == &"zargon", "three bosses, in order")
	for s in 20:
		var cast := Places.cast_for(_rng(s))
		check(Places.boss_of(3, cast) in Defs.CAST[0] and Places.boss_of(6, cast) in Defs.CAST[1] and Places.boss_of(9, cast) == &"zargon", "every act gets a boss that fits")
		check(Places.boss_of(12, cast) in Defs.CAST[0] and Places.boss_of(12, cast) != Places.boss_of(3, cast), "the other one turns up later")
	var a := Run.start_daily("2026-12-24")
	var b := Run.start_daily("2026-12-24")
	check(a.letters() == b.letters() and a.seed_value == b.seed_value and a.mutators == b.mutators, "everybody gets the same daily dungeon")
	for topic: StringName in Lore.LINES:
		check(not (Lore.line(topic) as String).is_empty(), "%s has a line" % topic)
	for id: StringName in Lore.CHEATS:
		check(Lore.LINES.has(StringName("cheat_" + id)), "Zargon has an excuse for %s" % id)
	for id: StringName in Places.twists:
		check(Lore.LINES.has(StringName("twist_" + id)), "Zargon mentions %s" % id)


func _test_profile() -> void:
	var held := FileAccess.get_file_as_bytes(Profile.PATH) if FileAccess.file_exists(Profile.PATH) else PackedByteArray()
	if not held.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.PATH))
	Profile.forget()
	check(not Profile.unlocked(&"rogue") and Profile.unlocked(&"elf"), "the rogue starts locked")
	var run := _party()
	run.kills[&"ogre"] = 1
	run.kills[&"goblin"] = 3
	var news := Profile.learn(run)
	check(news.any(func(n: Dictionary) -> bool: return n["id"] == &"gary") and Profile.unlocked(&"rogue"), "beating Gary unlocks the rogue and an achievement")
	run.kills[&"slime_queen"] = 1
	run.heroes[0].kills = Defs.KIT_KILLS
	check(Profile.learn(run).size() == 3 and Profile.has_kit(run.heroes[0].kind), "enough kills earn a second kit")
	run.kills[&"goblin"] = 5
	check(Profile.learn(run).is_empty() and Profile.killed(&"goblin") == 5, "kills are only counted once")
	run.won = true
	run.grudge = 2
	check(Profile.grudge_limit() == 0, "no Grudge before the first win")
	Profile.learn(run)
	Profile.learn(run)
	Profile.record(run)
	check(Profile.grudge_limit() == 3, "a win opens the next level of Grudge")
	Profile.forget()
	check(Profile.wins() == 1 and Profile.runs().size() == 1 and Profile.has_feat(&"gary"), "the profile survives a restart")
	Profile.forget()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.PATH))
	if not held.is_empty():
		FileAccess.open(Profile.PATH, FileAccess.WRITE).store_buffer(held)


class Objector extends Presenter:
	var asked := 0
	var always := false
	func ask(question: StringName, _data: Dictionary) -> bool:
		asked += 1
		return always or question == &"object"


func _test_objection() -> void:
	var run := _party()
	var d := _arena(run)
	var judge := Objector.new()
	d.view = judge
	_foe(d, &"orc", Vector2i(6, 2))
	await d.settle()
	var units := d.board.units.size()
	var health := run.heroes.map(func(h: Unit) -> int: return h.hp)
	for i in 3:
		await Cheats._cheat(d, true)
	check(run.fate == 0 and run.objections == 3, "each objection costs 1 Fate")
	check(d.board.units.size() == units and d.rule == &"" and health == run.heroes.map(func(h: Unit) -> int: return h.hp), "an objection cancels the cheat")
	await Cheats._cheat(d, true)
	check(judge.asked == 3, "no Fate, no objection")


func _test_save() -> void:
	var held := FileAccess.get_file_as_bytes(Run.SAVE_PATH) if Run.has_save() else PackedByteArray()
	var run := _party([&"elf", &"wizard"], 987654321987)
	run.depth = 5
	run.receive_gear(&"boots", run.heroes[0])
	run.take_boon(run.heroes[1], &"tough")
	run.heroes[0].hp = 2
	run.heroes[1].alive = false
	run.route = Places.routes(5, _rng(3))[1]
	run.add_relic(&"sock")
	run.count(&"kills", 4)
	run.kills[&"bat"] = 4
	run.potions = [&"mystery", &"rage"]
	run.save()
	var back := Run.load_saved()
	check(back.seed_value == run.seed_value and back.depth == 5 and back.potions == run.potions, "run survives a save")
	check(back.route.to_save() == run.route.to_save() and back.relics == run.relics and back.kills == run.kills and back.tally == run.tally, "route, relics and tallies survive a save")
	check(back.heroes[0].move_points() == run.heroes[0].move_points() and back.heroes[0].hp == 2, "gear survives a save")
	check(back.heroes[1].max_hp() == run.heroes[1].max_hp() and not back.heroes[1].alive, "boons and death survive a save")
	Run.clear_save()
	check(not Run.has_save(), "the save can be cleared")
	if not held.is_empty():
		FileAccess.open(Run.SAVE_PATH, FileAccess.WRITE).store_buffer(held)


func _test_bot_runs(difficulty: int) -> void:
	var runs := int(_arg("runs", "24"))
	var parties: Array[Array] = [
		[&"barbarian", &"dwarf", &"elf", &"wizard"], [&"barbarian", &"dwarf", &"wizard"],
		[&"rogue", &"bard", &"kevin", &"barbarian"], [&"elf", &"dwarf"], [&"barbarian"],
	]
	var only := int(_arg("party", "-1"))
	for index in parties.size():
		if only >= 0 and index != only:
			continue
		var p := parties[index]
		var kinds: Array[StringName] = []
		kinds.assign(p)
		var none: Array[StringName] = []
		var wins := 0
		var turns := 0
		var ends := PackedInt32Array()
		ends.resize(Defs.LAST_FLOOR + 1)
		for s in runs:
			# Every other run plays the second kits, so both get walked through every floor.
			var second := s % 2 == 1 if _arg("kits", "") == "" else _arg("kits", "") == "2"
			var run := Run.start(kinds, difficulty, s * 7919 + 13, [], int(_arg("grudge", "0")), kinds if second else none)
			if s % 3 == 0:
				run.take_gift(run.gift_options()[s % 9 / 3].id)
			while true:
				var d := Dungeon.new(run, Bot.Mind.new(run))
				await Bot.play_floor(d)
				check(d.result != Dungeon.Result.PLAYING, "bot finishes floor %d (seed %d, difficulty %d, party %d, objective %s)" % [run.depth, run.seed_value, difficulty, p.size(), d.objective])
				_check_board(d)
				if d.result != Dungeon.Result.CLEARED:
					ends[run.depth] += 1
					break
				if run.depth == Defs.LAST_FLOOR:
					wins += 1
					break
				Bot.camp(run)
			turns += run.turns
		print("%-11s party of %d: %3d%% wins, %3d rounds, lost on floors 1-9: %s" % [
			Defs.DIFFICULTY_NAMES[difficulty], p.size(), wins * 100 / runs, turns / runs, ends.slice(1)])


func _check_board(d: Dungeon) -> void:
	for c: Vector2i in d.board.units:
		var u := d.board.units[c]
		check(u.pos == c and u.alive and d.board.walkable(c), "%s stands where the board says" % u.title)
	for u: Unit in d.heroes() + d.monsters:
		if u.alive:
			check(d.board.units.get(u.pos) == u, "%s is on the board" % u.title)
