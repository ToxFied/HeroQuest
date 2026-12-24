class_name Run
extends RefCounted
## One attempt at the dungeon: the party, its loot and progress between floors.

const SAVE_PATH := "user://run.json"
const VERSION := 3
const OLDEST := 2  ## Saves from here on still open.
const TOP_GRUDGE := 10

## Optional ways to make things worse, and what each adds to the score.
class MutatorDef:
	var id: StringName
	var title: String
	var text: String
	var bonus: float

	func _init(p_id: StringName, p_title: String, p_text: String, p_bonus: float) -> void:
		id = p_id
		title = p_title
		text = p_text
		bonus = p_bonus

static var mutator_defs: Dictionary[StringName, MutatorDef] = _index([
	MutatorDef.new(&"crowd", "Sold out", "A third more monsters.", 0.3),
	MutatorDef.new(&"cheater", "Shameless", "Zargon cheats twice as often.", 0.3),
	MutatorDef.new(&"fragile", "Paper heroes", "Every hero has 2 less max health.", 0.3),
	MutatorDef.new(&"no_fate", "Fate is cancelled", "No Fate. Not now, not later.", 0.4),
	MutatorDef.new(&"no_rest", "No beds", "Nobody heals between floors.", 0.25),
	MutatorDef.new(&"one_life", "One life", "Fallen heroes stay fallen.", 0.2),
	MutatorDef.new(&"glass_table", "Glass table", "Everybody rolls 1 more attack die.", 0.2),
	MutatorDef.new(&"dry", "Dry dungeon", "No potions anywhere.", 0.3),
	MutatorDef.new(&"shot_clock", "Shot clock", "From round 6, each round costs every hero 1 health.", 0.3),
	MutatorDef.new(&"expensive", "Airport prices", "The shop costs half as much again.", 0.15),
])

## Zargon keeps score. Each level adds a rule on top of the ones before it.
const GRUDGES: Array[Array] = [
	["He remembers you", "One more elite on every floor."],
	["Thin blankets", "Resting at camp heals 1 less."],
	["Bring a friend", "15% more monsters."],
	["Bosses had breakfast", "Bosses have 25% more health."],
	["Inflation", "Everything costs 20% more."],
	["Gym membership", "Monsters have 1 more health."],
	["Empty pockets", "Start with no Fate."],
	["He read your diary", "Every floor has a twist."],
	["He practised", "Zargon cheats more often."],
	["Personal", "Monsters roll 1 more attack die in the first round of a fight."],
]

## Something to start with. Pick one of three on the way in.
class GiftDef:
	var id: StringName
	var title: String
	var text: String
	var icon: StringName

	func _init(p_id: StringName, p_title: String, p_text: String, p_icon: StringName) -> void:
		id = p_id
		title = p_title
		text = p_text
		icon = p_icon

static var gifts: Array[GiftDef] = [
	GiftDef.new(&"wallet", "Somebody's wallet", "70 gold.", &"gold"),
	GiftDef.new(&"samples", "Box of samples", "Two pieces of gear.", &"gear"),
	GiftDef.new(&"antique", "Something he won't miss", "A random relic. You start with no Fate.", &"relic"),
	GiftDef.new(&"minibar", "Minibar", "Three random potions.", &"tonic"),
	GiftDef.new(&"classes", "Night classes", "Two random upgrades.", &"boon"),
	GiftDef.new(&"breakfast", "Full breakfast", "Everyone gets 2 more max health. You start with no gold.", &"lunchbox"),
	GiftDef.new(&"horseshoe", "Horseshoe", "2 more Fate and a healing potion.", &"fate"),
	GiftDef.new(&"dare", "A dare", "Two random relics, and a random house rule that still counts for score.", &"skull"),
]

var seed_value: int
var difficulty: int
var depth := 1
var route: Places.Route
var heroes: Array[Unit] = []
var gold := 30
var fate := 3
var potions: Array[StringName] = [&"healing"]
var stash: Array[StringName] = []
var relics: Array[StringName] = []
var mutators: Array[StringName] = []
var events_seen: Array[StringName] = []
var kills: Dictionary[StringName, int] = {}  ## Monster kind to how many died.
var tally: Dictionary[StringName, int] = {}  ## Everything achievements care about.
var grudge := 0
var cast: Array[StringName] = Places.CLASSIC.duplicate()  ## The three bosses.
var gift: StringName = &""
var dared: StringName = &""  ## The house rule that came with a dare.
var target := 0  ## The score to beat, when a friend sent this run.
var daily := ""  ## The date, when this is a daily dungeon.
var killer := ""  ## What finished off the last hero to fall.
var turns := 0
var cheats_seen := 0
var objections := 0
var rerolls := 0
var at_camp := false  ## Saved between floors, before the reward.
var won := false

var biome: StringName:
	get: return route.biome
var twist: StringName:
	get: return route.twist


static func start(kinds: Array[StringName], p_difficulty: int, p_seed: int, p_mutators: Array[StringName] = [],
		p_grudge: int = 0, seconds: Array[StringName] = []) -> Run:
	var r := Run.new()
	r.grudge = p_grudge
	r.difficulty = p_difficulty
	r.seed_value = absi(p_seed)
	r.mutators = p_mutators.duplicate()
	for kind in Defs.HERO_ORDER:
		if kind in kinds and r.heroes.size() < Defs.MAX_PARTY:
			r.heroes.append(Unit.hero(kind, r.heroes.size(), kind in seconds))
	r._weaken()
	if p_difficulty == 1:
		r.potions.append(&"healing")
	if r.mutator(&"dry"):
		r.potions.clear()
	r.fate = 0 if p_grudge >= 7 else mini(r.fate, r.fate_limit())
	r.cast = Places.cast_for(r.rng_for("cast"))
	r.route = r.doors(1)[0]
	return r


## The same dungeon for everybody on the same day, with a party nobody asked for.
static func start_daily(date: String) -> Run:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("daily/" + date)
	var pool := Defs.HERO_ORDER.duplicate()
	var party: Array[StringName] = []
	while party.size() < 3:
		party.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	var curses: Array[StringName] = []
	curses.assign(mutator_defs.keys())
	curses = [curses[rng.randi_range(0, curses.size() - 1)]]
	var r := Run.start(party, 2, absi(hash(date)) % 1000000, curses, 0, party.filter(func(_k: StringName) -> bool: return rng.randf() < 0.35))
	r.daily = date
	return r


## The same people and rules in a new dungeon.
func again() -> Run:
	var kinds: Array[StringName] = []
	var seconds: Array[StringName] = []
	for h in heroes:
		kinds.append(h.kind)
		if h.second:
			seconds.append(h.kind)
	return Run.start(kinds, difficulty, randi() % 1000000, mutators.filter(func(m: StringName) -> bool: return m != dared), grudge, seconds)


func _weaken() -> void:
	if mutator(&"fragile"):
		for h in heroes:
			h.base_hp -= 2
			h.hp = mini(h.hp, h.max_hp())


func rng_for(purpose: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/%s" % [seed_value, depth, purpose])
	return rng


func living() -> Array[Unit]:
	return heroes.filter(func(h: Unit) -> bool: return h.alive)


func has(relic: StringName) -> bool:
	return relic in relics


func mutator(id: StringName) -> bool:
	return id in mutators


func count(key: StringName, n: int = 1) -> void:
	tally[key] = tally.get(key, 0) + n


## Remembers the highest value seen.
func best(key: StringName, value: int) -> void:
	tally[key] = maxi(value, tally.get(key, 0))


## What this floor should be.
func plan(rng: RandomNumberGenerator) -> Generator.Plan:
	var p := Generator.Plan.make(depth, difficulty, living().size(), route.biome)
	p.twist = route.twist
	if p.objective != &"boss" and depth > 1:
		var jobs: Array[StringName] = [&"purge", &"purge", &"key", &"key", &"seals", &"heist"]
		p.objective = jobs[rng.randi_range(0, jobs.size() - 1)]
	if route.twist == &"crowded": p.crowd *= 1.45
	if mutator(&"crowd"): p.crowd *= 1.33
	if route.twist == &"skeleton_crew":
		p.crowd *= 0.5
		p.elites = 99
	if route.twist == &"elites": p.elites = 3
	if grudge >= 1 and p.objective != &"boss": p.elites += 1
	if grudge >= 3: p.crowd *= 1.15
	p.grudge = grudge
	p.boss = Places.boss_of(depth, cast)
	if p.objective != &"boss" and rng.randf() < 0.65:
		p.events.append(Events.pick(self, rng))
	return p


## The doors out of this camp.
func next_routes() -> Array[Places.Route]:
	return doors(depth + 1)


func doors(to: int) -> Array[Places.Route]:
	return Places.routes(to, rng_for("routes"), cast, grudge >= 8)


func travel(to: Places.Route) -> void:
	depth += 1
	route = to
	at_camp = false
	gain_fate(1)


func floor_title() -> String:
	return route.title()


# --- Money, Fate and loot ------------------------------------------------------

func earn(amount: int) -> int:
	var scale := 1.0
	for h in living():
		if h.boon(&"prospector") > 0: scale *= 1.5
		if h.boon(&"merch") > 0: scale *= 1.3
	if has(&"magnet"): scale *= 1.3
	amount = ceili(amount * scale)
	gold += amount
	best(&"richest", gold)
	return amount


func fate_limit() -> int:
	if mutator(&"no_fate"):
		return 0
	return Defs.MAX_FATE + (3 if has(&"spare_dice") else 0)


func gain_fate(amount: int) -> void:
	fate = mini(fate_limit(), fate + amount)


func add_potion(id: StringName) -> bool:
	if potions.size() >= Defs.MAX_POTIONS or mutator(&"dry"):
		return false
	potions.append(id)
	return true


func add_relic(id: StringName) -> void:
	relics.append(id)
	best(&"relics", relics.size())
	if id == &"spare_dice":
		gain_fate(2)


## Up to `amount` relics the party doesn't have yet.
func relic_options(rng: RandomNumberGenerator, amount: int) -> Array[StringName]:
	var pool: Array[StringName] = []
	for id: StringName in Relics.all:
		if not has(id) and id not in Relics.SIGNED and not (id in [&"spare_dice", &"mulligan"] and mutator(&"no_fate")):
			pool.append(id)
	var out: Array[StringName] = []
	while out.size() < amount and not pool.is_empty():
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out


## Puts stash item `index` on `hero`. Whatever was in the slot goes back to the stash.
func equip(hero: Unit, index: int) -> void:
	var id := stash[index]
	stash.remove_at(index)
	_wear(hero, id)


func unequip(hero: Unit, slot: StringName) -> void:
	if hero.gear.has(slot):
		stash.append(hero.gear[slot])
		hero.gear.erase(slot)
		hero.hp = clampi(hero.hp, 0, hero.max_hp())


func _wear(hero: Unit, id: StringName) -> void:
	var slot := Defs.gear[id].slot
	var before := hero.max_hp()
	if hero.gear.has(slot):
		stash.append(hero.gear[slot])
	hero.gear[slot] = id
	var gained := hero.max_hp() - before
	if hero.alive:
		hero.hp = clampi(hero.hp + maxi(0, gained), 1, hero.max_hp())


## New gear goes to the finder if the slot is empty, then to anyone with a gap, then the stash.
func receive_gear(id: StringName, finder: Unit) -> Unit:
	var slot := Defs.gear[id].slot
	var order: Array[Unit] = []
	if finder and finder.alive:
		order.append(finder)
	order.append_array(living())
	for h in order:
		if not h.gear.has(slot):
			_wear(h, id)
			return h
	stash.append(id)
	return null


func sell_price(id: StringName) -> int:
	return maxi(5, Defs.gear[id].price / 3) * (2 if has(&"receipt") else 1)


func sell(index: int) -> void:
	gold += sell_price(stash[index])
	stash.remove_at(index)
	count(&"sold")


func random_gear(rng: RandomNumberGenerator) -> StringName:
	return gear_options(rng, 1)[0]


func gear_options(rng: RandomNumberGenerator, amount: int) -> Array[StringName]:
	var top := 1 if depth <= 2 else (2 if depth <= 5 else 3)
	var pool: Array[StringName] = []
	for g: Defs.GearDef in Defs.gear.values():
		if g.tier <= top and (g.tier >= top - 1) and g.id not in stash and not _worn(g.id):
			pool.append(g.id)
	var out: Array[StringName] = []
	while out.size() < amount and not pool.is_empty():
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	if out.is_empty():
		out.append(&"cardboard")
	return out


func _worn(id: StringName) -> bool:
	return heroes.any(func(h: Unit) -> bool: return id in h.gear.values())


# --- Upgrades and the camp --------------------------------------------------------

## Upgrades this hero could still take.
func boon_options(h: Unit) -> Array[StringName]:
	var out: Array[StringName] = []
	for b: Defs.BoonDef in Defs.boons.values():
		if (b.hero == &"" or b.hero == h.kind) and h.boon(b.id) < b.stacks and (not Defs.BOON_NEEDS.has(b.id) or Defs.BOON_NEEDS[b.id] in h.abilities()):
			if not (b.id == &"glass" and h.max_hp() <= 2):
				out.append(b.id)
	return out


## Different upgrade cards for living heroes.
func boon_choices(rng: RandomNumberGenerator, amount: int = 0) -> Array[Dictionary]:
	if amount == 0:
		amount = 4 if has(&"trophy") else 3
	var options: Array[Dictionary] = []
	for h in living():
		for id in boon_options(h):
			# Class boons are more interesting, so they come up more often.
			for i in (3 if Defs.boons[id].hero != &"" else 1):
				options.append({"hero": h, "boon": id})
	var out: Array[Dictionary] = []
	while out.size() < amount and not options.is_empty():
		var pick := options[rng.randi_range(0, options.size() - 1)]
		out.append(pick)
		var crowded := out.filter(func(o: Dictionary) -> bool: return o["hero"] == pick["hero"]).size() >= 2
		options = options.filter(func(o: Dictionary) -> bool:
			return o["hero"] != pick["hero"] or (o["boon"] != pick["boon"] and not (crowded and living().size() > 1)))
	return out


func take_boon(hero: Unit, id: StringName) -> void:
	hero.boons[id] = hero.boon(id) + 1
	if id == &"tough":
		hero.hp += 2
	hero.hp = clampi(hero.hp, 1, hero.max_hp())


func price(base: int) -> int:
	var scale := 1.0
	if has(&"coupons"): scale *= 0.75
	if living().any(func(h: Unit) -> bool: return h.boon(&"ninja") > 0): scale *= 0.8
	if mutator(&"expensive"): scale *= 1.5
	if grudge >= 5: scale *= 1.2
	return maxi(1, roundi(base * scale))


func shop_stock(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in relic_options(rng, 1):
		out.append({"type": &"relic", "id": id, "price": price(Relics.PRICE)})
	for id in gear_options(rng, 3):
		out.append({"type": &"gear", "id": id, "price": price(Defs.gear[id].price)})
	if mutator(&"dry"):
		return out
	out.append({"type": &"potion", "id": &"healing", "price": price(Defs.potions[&"healing"].price)})
	var kinds: Array[StringName] = [&"rage", &"stone", &"speed", &"smoke", &"tonic", &"mystery"]
	for i in 2:
		var id: StringName = kinds.pop_at(rng.randi_range(0, kinds.size() - 1))
		out.append({"type": &"potion", "id": id, "price": price(Defs.potions[id].price)})
	return out


func rest_price() -> int:
	return price(20 + depth * 3)


func revive_price() -> int:
	return price(25 + depth * 5)


func can_revive(h: Unit) -> bool:
	return not h.alive and not mutator(&"one_life")


## Everyone catches their breath between floors, and the pig pays out.
func camp_rest() -> void:
	if has(&"piggy"):
		gold += mini(30, roundi(gold * 0.15))
	if mutator(&"no_rest"):
		return
	for h in living():
		h.hp = mini(h.max_hp(), h.hp + (3 if difficulty == 1 else 2) - int(grudge >= 2))


## Three gifts to pick from before the first floor.
func gift_options() -> Array[GiftDef]:
	var rng := rng_for("gifts")
	var pool := gifts.filter(func(g: GiftDef) -> bool:
		return not (g.id == &"minibar" and mutator(&"dry")) and not (g.id == &"horseshoe" and mutator(&"no_fate")))
	var out: Array[GiftDef] = []
	while out.size() < 3:
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out


## Takes a gift and says what was in it.
func take_gift(id: StringName) -> String:
	gift = id
	var rng := rng_for("gift")
	var got: PackedStringArray = []
	match id:
		&"wallet":
			gold += 70
		&"samples":
			for g in gear_options(rng, 2):
				receive_gear(g, null)
				got.append(Defs.gear[g].title)
		&"antique":
			fate = 0
			got.append(_surprise(rng))
		&"minibar":
			for i in 3:
				var p: StringName = Defs.potions.keys()[rng.randi_range(0, Defs.potions.size() - 1)]
				add_potion(p)
				got.append(Defs.potions[p].title)
		&"classes":
			for i in 2:
				var card := boon_choices(rng, 1)[0]
				var h: Unit = card["hero"]
				take_boon(h, card["boon"])
				got.append("%s for the %s" % [Defs.boons[card["boon"]].title, h.title])
		&"breakfast":
			gold = 0
			for h in heroes:
				take_boon(h, &"tough")
		&"horseshoe":
			gain_fate(2)
			add_potion(&"healing")
		&"dare":
			for i in 2:
				got.append(_surprise(rng))
			var rules: Array[StringName] = []
			for m: StringName in mutator_defs:
				if not mutator(m) and m not in [&"fragile", &"no_fate", &"dry"]:
					rules.append(m)
			if not rules.is_empty():
				dared = rules[rng.randi_range(0, rules.size() - 1)]
				mutators.append(dared)
				got.append("House rule: %s" % mutator_defs[dared].title)
	return ". ".join(got)


func _surprise(rng: RandomNumberGenerator) -> String:
	var id := relic_options(rng, 1)[0]
	add_relic(id)
	return Relics.all[id].title


func reward_gold() -> int:
	return 60 + depth * 15


## Hands out the rewards that don't need a choice. Returns false when the player has to pick.
func claim_reward() -> bool:
	match route.reward:
		&"gold":
			earn(reward_gold())
		&"rest":
			for h in living():
				h.hp = h.max_hp()
		&"fate":
			gain_fate(2)
			add_potion(&"healing")
		_:
			return false
	return true


func bonus() -> float:
	var total := 1.0 + grudge * 0.1
	for id in mutators:
		total += mutator_defs[id].bonus
	return total


func score() -> int:
	var total := depth * 100 + gold + relics.size() * 25 + (1000 if won else 0)
	for h in heroes:
		total += h.kills * 10
	return roundi(total * difficulty * bonus())


func letters() -> String:
	return "".join(heroes.map(func(h: Unit) -> String: return Defs.heroes[h.kind].letter.to_lower() if h.second else Defs.heroes[h.kind].letter))


# --- Saving ----------------------------------------------------------------------

func save() -> void:
	write_json(SAVE_PATH, {
		"version": VERSION, "seed": str(seed_value), "difficulty": difficulty, "depth": depth,
		"gold": gold, "fate": fate, "turns": turns, "cheats": cheats_seen, "objections": objections,
		"rerolls": rerolls, "camp": at_camp, "won": won, "daily": daily, "route": route.to_save(),
		"potions": potions, "stash": stash, "relics": relics, "mutators": mutators, "events": events_seen,
		"kills": kills, "tally": tally, "grudge": grudge, "cast": cast, "gift": String(gift), "dared": String(dared), "target": target,
		"heroes": heroes.map(func(h: Unit) -> Dictionary: return h.to_save()),
	})


static func load_saved() -> Run:
	var data := read_json(SAVE_PATH)
	if int(data.get("version", 0)) < OLDEST:
		return null
	var r := Run.new()
	r.seed_value = int(str(data["seed"]))
	r.difficulty = int(data["difficulty"])
	r.depth = int(data["depth"])
	r.gold = int(data["gold"])
	r.fate = int(data["fate"])
	r.turns = int(data["turns"])
	r.cheats_seen = int(data["cheats"])
	r.objections = int(data["objections"])
	r.rerolls = int(data["rerolls"])
	r.at_camp = bool(data["camp"])
	r.won = bool(data["won"])
	r.daily = str(data["daily"])
	r.route = Places.Route.from_save(data["route"])
	r.potions = names(data["potions"])
	r.stash = names(data["stash"])
	r.relics = names(data["relics"])
	r.mutators = names(data["mutators"])
	r.events_seen = names(data["events"])
	r.grudge = int(data.get("grudge", 0))
	r.cast = names(data.get("cast", Places.CLASSIC.map(func(k: StringName) -> String: return String(k))))
	r.gift = StringName(str(data.get("gift", "none")))
	r.dared = StringName(str(data.get("dared", "")))
	r.target = int(data.get("target", 0))
	r.kills = counts(data["kills"])
	r.tally = counts(data["tally"])
	for h: Dictionary in data["heroes"]:
		r.heroes.append(Unit.from_save(h, r.heroes.size()))
	r._weaken()
	return r


## Only true for saves this version can open.
static func has_save() -> bool:
	return int(read_json(SAVE_PATH).get("version", 0)) >= OLDEST


static func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


static func names(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for text: String in list:
		out.append(StringName(text))
	return out


static func counts(d: Dictionary) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for key: String in d:
		out[StringName(key)] = int(d[key])
	return out


static func write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func _index(list: Array[MutatorDef]) -> Dictionary[StringName, MutatorDef]:
	var out: Dictionary[StringName, MutatorDef] = {}
	for d in list: out[d.id] = d
	return out
