class_name Events
## Rooms where something wants to talk. Each choice says what it costs and what it might do.

class Option:
	var label: String
	var note: String

	func _init(p_label: String, p_note: String = "") -> void:
		label = p_label
		note = p_note

class EventDef:
	var id: StringName
	var title: String
	var text: String
	var choices: Array[Option]

	func _init(p_id: StringName, p_title: String, p_text: String, p_choices: Array[Option]) -> void:
		id = p_id
		title = p_title
		text = p_text
		choices = p_choices

const LEAVE := "Walk away"

static var all: Dictionary[StringName, EventDef] = _index([
	EventDef.new(&"gambler", "A game of skulls",
		"A skeleton in a visor shuffles two cups and a die. \"Friendly game? I'm only here because I lost my legs in one.\"",
		[Option.new("Bet 20 gold", "Roll 3 dice against his 3. Most skulls takes 50."), Option.new("Bet 1 health", "Same game. Win a piece of gear."), Option.new(LEAVE)]),
	EventDef.new(&"altar", "Altar of the Fine Print",
		"A stone altar with a slot for blood, a smaller slot for coins, and a laminated sign that says both are final.",
		[Option.new("Give 3 health", "Get a relic."), Option.new("Give 40 gold", "Everyone heals 3."), Option.new(LEAVE)]),
	EventDef.new(&"cage", "The new guy",
		"A goblin sits in a cage with a name badge. \"Hi. Kevin. I asked about holidays and they put me in here.\"",
		[Option.new("Let him out", "He says he knows the building."), Option.new("Take his badge", "10 to 30 gold. He'll remember this."), Option.new(LEAVE)]),
	EventDef.new(&"vending", "Vending machine",
		"It hums. Row C has three potions and a sandwich from an earlier edition.",
		[Option.new("Put in 15 gold", "Get a potion."), Option.new("Kick it", "Even odds: two potions, or it kicks back for 2 damage."), Option.new(LEAVE)]),
	EventDef.new(&"anvil", "Self-service blacksmith",
		"The smith is on a break. The forge is on. There is a note: PLEASE do not touch the forge.",
		[Option.new("Sharpen something, 35 gold", "This hero gets +1 attack die for good."), Option.new("Pad something, 35 gold", "This hero gets +1 defence die for good."), Option.new(LEAVE)]),
	EventDef.new(&"lost", "Lost and found",
		"A cardboard box behind a counter. The attendant has been dead for a century and still wants to see a receipt.",
		[Option.new("Describe an item you own", "Get a random piece of gear."), Option.new("Grab the whole box", "Two pieces of gear. A monster objects."), Option.new(LEAVE)]),
	EventDef.new(&"contract", "A contract",
		"It's from Zargon. Nine pages, very small letters, one large dotted line. The pen is already in your hand.",
		[Option.new("Sign it", "Get a relic. Zargon gets very annoyed and cheats more on this floor."), Option.new("Read it first", "Gain 1 Fate."), Option.new(LEAVE)]),
	EventDef.new(&"stew", "The kitchen",
		"A cauldron, a ladle, and a goblin in a paper hat who won't say what's in it. \"It's stew,\" he says, twice.",
		[Option.new("Eat the stew", "Usually +2 max health for this hero. Sometimes 2 damage."), Option.new("Pack it for later", "Two healing potions, 25 gold."), Option.new(LEAVE)]),
	EventDef.new(&"mirror", "Changing room",
		"A tall mirror. Your reflection is better dressed than you and looks like it knows.",
		[Option.new("Swap places", "This hero loses their last upgrade and gets two new ones."), Option.new("Pull a face", "Gain 1 Fate. Your reflection takes it badly: 1 damage."), Option.new(LEAVE)]),
	EventDef.new(&"complaints", "Complaints department",
		"One window, one chair, one ghost with a stamp. The queue has been moving since before the dungeon.",
		[Option.new("File a complaint", "Zargon can't cheat on this floor."), Option.new("Ask for a refund", "30 gold, or nothing."), Option.new(LEAVE)]),
	EventDef.new(&"authors", "The authors",
		"Two students share one laptop and one chair. A deadline glows on the wall. \"It compiles,\" says one. \"It did a minute ago,\" says the other.",
		[Option.new("Ask Nikolas about the pathfinding", "Relic: everyone walks through monsters and moves 1 further."), Option.new("Ask Anestis to reset it", "Relic: once per floor, a hero in trouble resets everyone's abilities."),
			Option.new("Tell them it still runs in 2026", "Everyone heals 2. Gain 2 Fate."), Option.new(LEAVE)]),
	EventDef.new(&"tutorial", "The tutorial",
		"A cheerful knight blocks the hall. \"To walk, use your legs! To open doors, use doors! Shall I go on?\" You are on floor %d.",
		[Option.new("Listen to all of it", "This hero gets a random upgrade and takes 1 damage from boredom."), Option.new("Skip", "Gain 1 Fate."), Option.new(LEAVE)]),
	EventDef.new(&"sister", "His little sister",
		"A small girl with a juice box sits on the floor, moving your miniatures around. \"He never lets me play.\"",
		[Option.new("Let her roll for you", "1 to 6. High is very good. Low is a slime."), Option.new("Trade her a potion", "She tells you where everything is and gives you his lunch money."), Option.new(LEAVE)]),
	EventDef.new(&"copier", "Photocopier",
		"The only machine down here that works. A sign says STAFF ONLY and somebody has crossed out STAFF.",
		[Option.new("Copy your weapon, 20 gold", "The copy goes in the bag."), Option.new("Copy yourself", "Even odds: one of your upgrades doubles, or 2 damage from the lid."), Option.new(LEAVE)]),
	EventDef.new(&"well", "Wishing well",
		"Coins glitter at the bottom. So does something with eyes.",
		[Option.new("Throw in 15 gold", "One in three: a relic. Otherwise 1 Fate."), Option.new("Climb in", "Take 2 damage. Bring back 35 gold and a piece of gear."), Option.new(LEAVE)]),
])


## Which events can turn up for this run on this floor.
static func pick(run: Run, rng: RandomNumberGenerator) -> StringName:
	var fresh: Array[StringName] = []
	# They built the place. Sooner or later you run into them.
	if &"authors" not in run.events_seen and run.depth >= 2 and rng.randf() < 0.22:
		return &"authors"
	for id: StringName in all:
		if id not in run.events_seen and not (id == &"cage" and run.heroes.any(func(h: Unit) -> bool: return h.kind == &"kevin")):
			fresh.append(id)
	if fresh.is_empty():
		fresh.assign(all.keys())
	return fresh[rng.randi_range(0, fresh.size() - 1)]


## Why a choice can't be made, or an empty string when it can.
static func block(id: StringName, choice: int, run: Run, u: Unit) -> String:
	var cost := 0
	var blood := 0
	match "%s%d" % [id, choice]:
		"authors0", "authors1":
			if run.has(Relics.SIGNED[choice]):
				return "You already have it"
		"sister1":
			if run.potions.is_empty():
				return "No potions to trade"
		"copier0":
			cost = 20
			if not u.gear.has(&"weapon"):
				return "No weapon to copy"
		"copier1":
			if u.boons.is_empty():
				return "Nothing worth copying"
			blood = 1
		"well0": cost = 15
		"well1": blood = 2
		"tutorial0": blood = 1
		"gambler0": cost = 20
		"gambler1": blood = 1
		"altar0": blood = 3
		"altar1": cost = 40
		"vending0": cost = 15
		"anvil0", "anvil1": cost = 35
		"stew1":
			cost = 25
			if run.mutator(&"dry"):
				return "House rule: no potions"
		"mirror0":
			if u.boons.is_empty():
				return "No upgrades to lose"
	if run.gold < cost:
		return "Not enough gold"
	if u.hp <= blood:
		return "Not enough health"
	return ""


## Carries out a choice. Returns true when the event is used up.
static func resolve(d: Dungeon, u: Unit, id: StringName, choice: int) -> bool:
	var run := d.run
	if all[id].choices[choice].label == LEAVE:
		return false
	run.count(&"events")
	match "%s%d" % [id, choice]:
		"authors0", "authors1":
			run.count(&"authors")
			run.add_relic(Relics.SIGNED[choice])
			await d.view.play(&"relic", {"unit": u, "id": Relics.SIGNED[choice]})
			await d.say(&"authors")
		"authors2":
			run.count(&"authors")
			run.gain_fate(2)
			await d.view.play(&"fate", {})
			await d.note("They high-five. One of them commits it straight to main.")
			for h in d.heroes():
				await d.heal(h, 2)
			await d.say(&"authors")
		"tutorial0":
			await d.damage(u, 1, &"bored")
			var lessons := run.boon_options(u)
			if not lessons.is_empty():
				var lesson := lessons[d.rng.randi_range(0, lessons.size() - 1)]
				run.take_boon(u, lesson)
				await d.view.play(&"loot", {"unit": u, "text": Defs.boons[lesson].title, "icon": &"boon"})
		"tutorial1":
			run.gain_fate(1)
			await d.view.play(&"fate", {})
			await d.note("+1 Fate.")
		"sister0":
			var n := d.rng.randi_range(1, 6)
			await d.note("She rolls a %d." % n)
			if n == 6:
				await d.find_relic(u)
			elif n >= 4:
				await d.find_gear(u)
				await d.find_gold(u, 20)
			elif n >= 2:
				await d.find_gold(u, 15)
			else:
				await d.spawn(&"slime", d.spot_near(u.pos, 1))
		"sister1":
			run.potions.pop_back()
			await d.show_map()
			await d.find_gold(u, 35)
		"copier0":
			run.gold -= 20
			run.stash.append(u.gear[&"weapon"])
			await d.view.play(&"loot", {"unit": u, "text": Defs.gear[u.gear[&"weapon"]].title, "icon": u.gear[&"weapon"]})
		"copier1":
			if d.rng.randf() < 0.5:
				var owned: Array[StringName] = u.boons.keys()
				var twin := owned[d.rng.randi_range(0, owned.size() - 1)]
				# Upgrades that only count once turn into plain muscle.
				if Defs.boons[twin].stacks == 1:
					twin = &"sharp"
				run.take_boon(u, twin)
				await d.view.play(&"loot", {"unit": u, "text": Defs.boons[twin].title, "icon": &"boon"})
			else:
				await d.note("The lid comes down on the %s." % u.title)
				await d.damage(u, mini(2, u.hp - 1), &"event")
		"well0":
			run.gold -= 15
			if d.rng.randf() < 0.34:
				await d.find_relic(u)
			else:
				run.gain_fate(1)
				await d.view.play(&"fate", {})
				await d.note("The well says thanks. +1 Fate.")
		"well1":
			await d.damage(u, 2, &"event")
			await d.find_gold(u, 35)
			await d.find_gear(u)
		"gambler0", "gambler1":
			if choice == 0:
				run.gold -= 20
			else:
				await d.damage(u, 1, &"event")
			var mine := d.roll(3)
			var his := d.roll(3)
			var won := mine.count(Defs.Face.SKULL) >= his.count(Defs.Face.SKULL)
			await d.view.play(&"gamble", {"unit": u, "faces": mine, "guards": his, "won": won})
			if not won:
				await d.note("The skeleton pockets it. \"House rules.\"")
			elif choice == 0:
				await d.find_gold(u, 50)
			else:
				await d.find_gear(u)
			run.count(&"gambles", 1 if won else 0)
		"altar0":
			await d.damage(u, 3, &"event")
			await d.find_relic(u)
		"altar1":
			run.gold -= 40
			for h in d.heroes():
				await d.heal(h, 3)
		"cage0":
			run.count(&"freed_kevin")
			await d.note("Kevin draws you a map on the back of his contract.")
			await d.show_map()
			await d.find_gold(u, 15)
		"cage1":
			await d.find_gold(u, d.rng.randi_range(10, 30))
			d.spite += 2
		"vending0":
			run.gold -= 15
			await d.find_potion(u)
		"vending1":
			if d.rng.randf() < 0.5:
				await d.find_potion(u)
				await d.find_potion(u)
			else:
				await d.note("The machine kicks back.")
				await d.damage(u, mini(2, u.hp - 1), &"event")
		"anvil0", "anvil1":
			run.gold -= 35
			var gift: StringName = &"sharp" if choice == 0 else &"guarded"
			u.boons[gift] = u.boon(gift) + 1
			await d.view.play(&"loot", {"unit": u, "text": "+1 attack" if choice == 0 else "+1 defence", "icon": &"attack" if choice == 0 else &"defence"})
		"lost0":
			await d.find_gear(u)
		"lost1":
			await d.find_gear(u)
			await d.find_gear(u)
			await d.spawn(d.common_monster(), d.spot_near(u.pos, 2))
		"contract0":
			d.spite += 6
			d.watched = true
			await d.find_relic(u)
		"contract1", "mirror1":
			run.gain_fate(1)
			await d.view.play(&"fate", {})
			await d.note("+1 Fate.")
			if id == &"mirror":
				await d.damage(u, mini(1, u.hp - 1), &"event")
		"stew0":
			if d.rng.randf() < 0.7:
				u.boons[&"tough"] = u.boon(&"tough") + 1
				await d.note("It's good stew. +2 max health.")
				await d.heal(u, 2)
			else:
				await d.note("It was not stew.")
				await d.damage(u, mini(2, u.hp - 1), &"brew")
		"stew1":
			run.gold -= 25
			for i in 2:
				run.add_potion(&"healing")
			await d.view.play(&"loot", {"unit": u, "text": "2 healing potions", "icon": &"healing"})
		"mirror0":
			var last: StringName = u.boons.keys()[-1]
			u.boons[last] -= 1
			if u.boons[last] <= 0:
				u.boons.erase(last)
			for i in 2:
				var options := run.boon_options(u)
				if not options.is_empty():
					var gained := options[d.rng.randi_range(0, options.size() - 1)]
					run.take_boon(u, gained)
					await d.view.play(&"loot", {"unit": u, "text": Defs.boons[gained].title, "icon": &"boon"})
			u.hp = clampi(u.hp, 1, u.max_hp())
		"complaints0":
			d.calm = true
			await d.note("Form stamped. Zargon can't cheat on this floor.")
		"complaints1":
			if d.rng.randf() < 0.5:
				await d.find_gold(u, 30)
			else:
				await d.note("Your complaint is important to them. It has been filed under 'no'.")
	return true


static func _index(list: Array[EventDef]) -> Dictionary[StringName, EventDef]:
	var out: Dictionary[StringName, EventDef] = {}
	for d in list: out[d.id] = d
	return out
