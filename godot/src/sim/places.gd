class_name Places
## Where a floor is, what is odd about it and what you get for finishing it.

class BiomeDef:
	var id: StringName
	var title: String
	var floors: Array[String]  ## Names to pick from for a floor here.
	var monsters: Array[StringName]
	var squads: Array[Array]  ## Groups that belong together.
	var ground: StringName  ## Terrain that '~' stands for in room templates.
	var furniture: Array[StringName]

	func _init(p_id: StringName, p_title: String, p_floors: Array[String], p_monsters: Array[StringName],
			p_squads: Array[Array], p_ground: StringName, p_furniture: Array[StringName]) -> void:
		id = p_id
		title = p_title
		floors = p_floors
		monsters = p_monsters
		squads = p_squads
		ground = p_ground
		furniture = p_furniture

class Entry:
	var id: StringName
	var title: String
	var text: String

	func _init(p_id: StringName, p_title: String, p_text: String) -> void:
		id = p_id
		title = p_title
		text = p_text

static var biomes: Dictionary[StringName, BiomeDef] = _index_biomes([
	BiomeDef.new(&"cellar", "The cellar",
		["The bit with the tutorial", "Storage, mostly regret", "Where the wine was", "Under the stairs"],
		[&"goblin", &"skeleton", &"bat", &"slime", &"bomber", &"orc", &"shaman", &"knight"],
		[[&"goblin", &"goblin", &"goblin"], [&"goblin", &"goblin", &"bomber"], [&"skeleton", &"skeleton"], [&"orc", &"goblin", &"goblin"], [&"orc", &"shaman"], [&"knight", &"shaman"]],
		&"pit", [&"barrel", &"crate", &"table", &"barrel", &"crate", &"rack"]),
	BiomeDef.new(&"sewer", "The sewers",
		["The wet part", "Smells like Tuesday", "Main drain, minor problems", "Below the plumbing"],
		[&"slime", &"bat", &"spider", &"goblin", &"bomber", &"shaman", &"golem"],
		[[&"slime", &"slime"], [&"bat", &"bat", &"bat"], [&"spider", &"bat", &"bat"], [&"slime", &"spider"], [&"shaman", &"slime", &"slime"], [&"golem", &"spider"]],
		&"water", [&"barrel", &"pipe", &"crate", &"mushroom", &"mushroom"]),
	BiomeDef.new(&"crypt", "The crypt",
		["Human resources", "The quiet carriage", "Long-term parking", "Nobody's birthday"],
		[&"skeleton", &"archer", &"bat", &"spider", &"ghost", &"necromancer", &"knight"],
		[[&"skeleton", &"skeleton", &"archer"], [&"archer", &"archer", &"skeleton"], [&"ghost", &"ghost"], [&"necromancer", &"skeleton", &"skeleton"], [&"ghost", &"spider"], [&"knight", &"archer", &"archer"]],
		&"pit", [&"tomb", &"tomb", &"statue", &"urn", &"urn", &"candles"]),
	BiomeDef.new(&"forge", "The forge",
		["The warm floor", "Central heating", "Casual lava", "The hot desk area"],
		[&"orc", &"imp", &"bomber", &"goblin", &"golem", &"knight", &"shaman"],
		[[&"orc", &"orc"], [&"imp", &"imp"], [&"orc", &"imp", &"bomber"], [&"golem", &"imp"], [&"knight", &"orc"], [&"orc", &"orc", &"shaman"]],
		&"lava", [&"anvil", &"rack", &"crate", &"barrel", &"anvil"]),
	BiomeDef.new(&"library", "The library",
		["Silence, please", "Overdue", "The fine print", "Restricted section"],
		[&"imp", &"ghost", &"archer", &"shaman", &"necromancer", &"knight", &"skeleton", &"goblin"],
		[[&"imp", &"ghost"], [&"shaman", &"goblin", &"goblin", &"goblin"], [&"necromancer", &"archer", &"skeleton"], [&"imp", &"imp", &"archer"], [&"knight", &"necromancer"], [&"ghost", &"ghost", &"imp"]],
		&"", [&"bookcase", &"table", &"globe", &"bookcase", &"candles", &"statue"]),
	BiomeDef.new(&"paper", "Zargon's side of the table",
		["Zargon's side of the table", "Copy of dungeon (2)", "Dungeon final v3 real", "Homebrew"],
		[&"goblin", &"orc", &"knight", &"imp", &"necromancer", &"ghost", &"golem", &"bomber"],
		[[&"knight", &"necromancer"], [&"golem", &"bomber", &"bomber"], [&"orc", &"orc", &"imp"], [&"ghost", &"ghost", &"knight"], [&"goblin", &"goblin", &"goblin", &"goblin", &"bomber"]],
		&"pit", [&"crate", &"table", &"mug", &"mug", &"statue"]),
])

static var twists: Dictionary[StringName, Entry] = _index_entries([
	Entry.new(&"crowded", "Overbooked", "More monsters. Twice the gold from each."),
	Entry.new(&"dark", "Lights out", "Nobody sees or shoots further than 4 squares."),
	Entry.new(&"kegs", "Fireworks storage", "Explosive barrels everywhere."),
	Entry.new(&"elites", "Management retreat", "Three extra elite monsters. Each one drops gear."),
	Entry.new(&"traps", "Health and safety", "Many more traps, two more chests."),
	Entry.new(&"mimics", "Furniture sale", "Four more chests. Half of them bite."),
	Entry.new(&"flood", "Burst pipe", "Puddles all over. Everyone in water defends with 1 fewer die."),
	Entry.new(&"rush", "Fast forward", "Everyone moves 2 squares further. Everyone."),
	Entry.new(&"calm", "He's on the phone", "Zargon doesn't cheat on this floor."),
	Entry.new(&"mopped", "Freshly mopped", "Anyone shoved slides 2 squares further."),
	Entry.new(&"payday", "Payday", "Monsters carry no gold. Two more chests, and every chest holds three times as much."),
	Entry.new(&"skeleton_crew", "Skeleton crew", "Half the monsters. Every one of them is elite."),
	Entry.new(&"watching", "He's watching", "Zargon cheats twice as often. You start with 2 more Fate."),
])

static var rewards: Dictionary[StringName, Entry] = _index_entries([
	Entry.new(&"relic", "Relic", "Pick one of three relics."),
	Entry.new(&"boon", "Training", "One extra upgrade."),
	Entry.new(&"gear", "Gear", "Pick one of three pieces of gear."),
	Entry.new(&"gold", "Gold", "A bag of gold."),
	Entry.new(&"rest", "Beds", "Everyone back to full health."),
	Entry.new(&"fate", "Fate", "2 Fate and a potion."),
	Entry.new(&"boss", "Boss", "A relic, and the way down."),
])

## Which biomes can follow in each act.
const ACTS: Array[Array] = [
	[&"cellar", &"sewer", &"crypt"],
	[&"sewer", &"crypt", &"library", &"forge"],
	[&"crypt", &"library", &"forge", &"cellar"],
]
const BOSS_BIOMES: Dictionary[StringName, StringName] = {&"ogre": &"cellar", &"slime_queen": &"sewer", &"dragon": &"forge", &"lich": &"library", &"zargon": &"paper"}
const CLASSIC: Array[StringName] = [&"ogre", &"dragon", &"zargon"]


class Route:
	var biome: StringName
	var twist: StringName = &""
	var reward: StringName = &"gold"
	var name_index := 0
	var boss: StringName = &""

	func title() -> String:
		var names := Places.biomes[biome].floors
		return names[name_index % names.size()]

	func to_save() -> Dictionary:
		return {"biome": String(biome), "twist": String(twist), "reward": String(reward), "name": name_index, "boss": String(boss)}

	static func from_save(d: Dictionary) -> Route:
		var r := Route.new()
		r.biome = StringName(str(d["biome"]))
		r.twist = StringName(str(d["twist"]))
		r.reward = StringName(str(d["reward"]))
		r.name_index = int(d["name"])
		r.boss = StringName(str(d.get("boss", "")))
		return r


## Who waits on floor `depth`, given this run's three bosses. Past the last floor the others get a turn.
static func boss_of(depth: int, cast: Array[StringName] = CLASSIC) -> StringName:
	if depth % Defs.BOSS_EVERY != 0:
		return &""
	var act := depth / Defs.BOSS_EVERY - 1
	var who := cast[act % cast.size()]
	if (act / cast.size()) % 2 == 1:
		for team: Array in Defs.CAST:
			if who in team:
				return team[(team.find(who) + 1) % team.size()]
	return who


## This run's three bosses.
static func cast_for(rng: RandomNumberGenerator) -> Array[StringName]:
	var out: Array[StringName] = []
	for team: Array in Defs.CAST:
		out.append(team[rng.randi_range(0, team.size() - 1)])
	return out


## The doors to choose from on the way to floor `depth`.
static func routes(depth: int, rng: RandomNumberGenerator, cast: Array[StringName] = CLASSIC, all_odd: bool = false) -> Array[Route]:
	var out: Array[Route] = []
	if depth == 1:
		var first := Route.new()
		first.biome = &"cellar"
		out.append(first)
		return out
	var chief := boss_of(depth, cast)
	if chief != &"":
		var gate := Route.new()
		gate.boss = chief
		gate.biome = BOSS_BIOMES[chief]
		gate.reward = &"boss"
		gate.name_index = 0 if gate.biome == &"paper" else 1 + rng.randi_range(0, 2)
		out.append(gate)
		return out
	var act := ((depth - 1) / Defs.BOSS_EVERY) % ACTS.size()
	var places: Array = ACTS[act].duplicate()
	var prizes: Array[StringName] = [&"relic", &"boon", &"gear", &"gold", &"rest", &"fate"]
	var odd: Array[StringName] = []
	odd.assign(twists.keys())
	for i in 3:
		var r := Route.new()
		r.biome = places.pop_at(rng.randi_range(0, places.size() - 1))
		r.reward = prizes.pop_at(rng.randi_range(0, prizes.size() - 1))
		r.name_index = rng.randi_range(1 if r.biome == &"cellar" else 0, 3)
		# The best rewards always come with a catch.
		if r.reward == &"relic" or r.reward == &"boon" or rng.randf() < 0.45 or all_odd:
			r.twist = odd.pop_at(rng.randi_range(0, odd.size() - 1))
		out.append(r)
	return out


static func _index_biomes(list: Array[BiomeDef]) -> Dictionary[StringName, BiomeDef]:
	var out: Dictionary[StringName, BiomeDef] = {}
	for d in list: out[d.id] = d
	return out


static func _index_entries(list: Array[Entry]) -> Dictionary[StringName, Entry]:
	var out: Dictionary[StringName, Entry] = {}
	for d in list: out[d.id] = d
	return out
