class_name Cheats
## Zargon's side of the rules. He gets more annoyed with every kill, and then he cheats.
## Every cheat is announced first, so the party can object.


static func consider(d: Dungeon) -> void:
	if d.calm:
		return
	var eager := 2.0 if d.watched or d.run.mutator(&"cheater") else 1.0
	if d.run.grudge >= 9:
		eager += 0.5
	d.spite += roundi((1 if d.run.difficulty < 3 else 2) * eager)
	var chief := d.boss()
	if chief and chief.awake and chief.kind == &"zargon" and d.round_number % 2 == 0:
		await _cheat(d, true)
	elif d.round_number >= 2 and d.spite >= 4 and d.rng.randf() < (0.3 + d.spite * 0.06) * eager:
		await _cheat(d, false)


static func _cheat(d: Dungeon, free_of_charge: bool) -> void:
	var rng := d.rng
	var heroes := d.heroes()
	var victim := heroes[rng.randi_range(0, heroes.size() - 1)]
	var fallen: Unit = null
	for u in d.slain:
		if Minds.can_return(d, u):
			fallen = u
	var plain := d.awake_monsters().filter(func(m: Unit) -> bool: return m.affix == &"" and not m.is_boss() and m.kind != &"slimelet")
	var hurt := d.awake_monsters().any(func(m: Unit) -> bool: return m.hp < m.max_hp())

	var options: Array[StringName] = [&"loaded", &"rule", &"rule", &"trapdoor"]
	if d.awake_monsters().size() < 7: options.append_array([&"spawn", &"spawn"])
	if fallen: options.append(&"undie")
	if heroes.size() > 1: options.append(&"shuffle")
	if not d.board.is_wet(victim.pos): options.append(&"lava")
	if not plain.is_empty() and d.run.depth >= 2: options.append(&"promote")
	if d.run.gold >= 10: options.append(&"tax")
	if hurt: options.append(&"snack")
	var id := options[rng.randi_range(0, options.size() - 1)]
	if not free_of_charge:
		d.spite = maxi(0, d.spite - 4)
	d.run.cheats_seen += 1

	# Work out the details first so the question can say exactly what he is doing.
	var spot := d.spot_near(victim.pos, 2)
	var kind := d.common_monster()
	var rule: StringName = Lore.RULES.keys()[rng.randi_range(0, Lore.RULES.size() - 1)]
	var affix: StringName = Unit.AFFIXES.keys()[rng.randi_range(0, Unit.AFFIXES.size() - 1)]
	var chosen: Unit = plain[rng.randi_range(0, plain.size() - 1)] if not plain.is_empty() else null
	var tax := mini(d.run.gold, 10 + d.run.depth * 2)
	var words := {}
	var detail := ""
	match id:
		&"spawn": detail = "A new %s appears near the %s" % [Defs.monsters[kind].title.to_lower(), victim.title]
		&"loaded": detail = "The next monster attack rolls 2 extra dice"
		&"trapdoor": detail = "The %s takes 1 damage from a trap that wasn't there" % victim.title
		&"shuffle": detail = "The heroes swap places at random"
		&"rule": detail = Lore.RULES[rule]
		&"lava": detail = "The floor around the %s catches fire" % victim.title
		&"tax": detail = "You pay %d gold" % tax
		&"snack": detail = "Every monster heals 1"
		&"undie":
			words = {"name": fallen.title.get_slice(" ", 0)}
			detail = "%s gets back up with 1 health" % fallen.title
		&"promote":
			words = {"name": chosen.title.get_slice(" ", 0)}
			detail = "%s is now %s. %s" % [chosen.title, Unit.AFFIXES[affix][0].to_lower(), Unit.AFFIXES[affix][1]]
	await d.say(StringName("cheat_" + id), words)
	await d.view.play(&"cheat", {"id": id, "title": Lore.CHEATS[id], "detail": detail})
	if d.run.fate > 0 and await d.view.ask(&"object", {"title": Lore.CHEATS[id], "detail": detail}):
		await _overruled(d)
		return
	match id:
		&"spawn": await d.spawn(kind, spot)
		&"undie": await Minds.get_up(d, fallen, 1)
		&"loaded": d.loaded = true
		&"trapdoor":
			await d.view.play(&"trap", {"cell": victim.pos, "unit": victim})
			await d.damage(victim, 1, &"trap")
		&"shuffle":
			var order := d.heroes()
			for i in order.size() - 1:
				var j := rng.randi_range(i, order.size() - 1)
				if i != j and order[i].alive and order[j].alive:
					await d.swap(order[i], order[j])
		&"rule":
			d.rule = rule
			await d.view.play(&"rule", {"id": rule})
		&"lava":
			for c: Vector2i in [victim.pos] + Board.DIRS.map(func(dir: Vector2i) -> Vector2i: return victim.pos + dir):
				await d.ignite(c, 2)
			await d._burn(victim)
		&"tax":
			d.run.gold -= tax
			await d.view.play(&"tax", {"amount": tax})
		&"snack":
			for m in d.awake_monsters():
				await d.heal(m, 1)
		&"promote":
			var lost := chosen.max_hp() - chosen.hp
			chosen.promote(affix)
			chosen.hp = maxi(1, chosen.max_hp() - lost)
			await d.view.play(&"promote", {"unit": chosen})


static func _overruled(d: Dungeon) -> void:
	var free := d.run.has(&"rulebook") and d.rng.randf() < 0.5
	if not free:
		d.run.fate -= 1
		d.run.count(&"fate_spent")
	d.run.objections += 1
	await d.view.play(&"objection", {})
	if free:
		await d.note("It's right there on page 12. No Fate spent.")
	await d.say(&"objected")
	if d.run.has(&"gavel"):
		for m in d.awake_monsters():
			if m.alive:
				await d.damage(m, 1, &"attack", d.heroes()[0])
