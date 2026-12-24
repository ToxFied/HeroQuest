class_name Defs
## Static game data: heroes, monsters, abilities, gear, potions and boons.

enum Face { SKULL, WHITE, BLACK }
enum Shape { ORTHOGONAL, KING, ROOK, ROOK_THROUGH, QUEEN }
enum Target { NONE, ENEMY, CELL, ALLY, UNIT }

class HeroDef:
	var id: StringName
	var title: String
	var letter: String
	var hp: int
	var atk: int
	var def: int
	var move: int
	var shape: Shape
	var abilities: Array[StringName]
	var color: Color
	var reach_text: String
	var trait_text: String

	func _init(p_id: StringName, p_title: String, p_letter: String, p_stats: Array[int], p_shape: Shape,
			p_abilities: Array[StringName], p_color: Color, p_reach: String, p_trait: String) -> void:
		id = p_id
		title = p_title
		letter = p_letter
		trait_text = p_trait
		hp = p_stats[0]
		atk = p_stats[1]
		def = p_stats[2]
		move = p_stats[3]
		shape = p_shape
		abilities = p_abilities
		color = p_color
		reach_text = p_reach

class MonsterDef:
	var id: StringName
	var title: String
	var hp: int
	var atk: int
	var def: int
	var move: int
	var shape: Shape
	var cost: float
	var min_floor: int
	var gold: int
	var note: String

	func _init(p_id: StringName, p_title: String, p_stats: Array[int], p_shape: Shape,
			p_cost: float, p_min_floor: int, p_gold: int, p_note: String) -> void:
		id = p_id
		title = p_title
		hp = p_stats[0]
		atk = p_stats[1]
		def = p_stats[2]
		move = p_stats[3]
		shape = p_shape
		cost = p_cost
		min_floor = p_min_floor
		gold = p_gold
		note = p_note

class AbilityDef:
	var id: StringName
	var title: String
	var text: String
	var target: Target
	var reach: int
	var cooldown: int

	func _init(p_id: StringName, p_title: String, p_target: Target, p_reach: int,
			p_cooldown: int, p_text: String) -> void:
		id = p_id
		title = p_title
		target = p_target
		reach = p_reach
		cooldown = p_cooldown
		text = p_text

class GearDef:
	var id: StringName
	var title: String
	var slot: StringName
	var price: int
	var tier: int
	var atk: int
	var def: int
	var move: int
	var hp: int
	var flag: StringName
	var text: String
	var joke: String

	func _init(p_id: StringName, p_title: String, p_slot: StringName, p_tier: int, p_price: int,
			p_stats: Array[int], p_flag: StringName, p_text: String, p_joke: String) -> void:
		id = p_id
		title = p_title
		slot = p_slot
		tier = p_tier
		price = p_price
		atk = p_stats[0]
		def = p_stats[1]
		move = p_stats[2]
		hp = p_stats[3]
		flag = p_flag
		text = p_text
		joke = p_joke

	func summary() -> String:
		var parts: PackedStringArray = []
		if atk != 0: parts.append("%+d attack" % atk)
		if def != 0: parts.append("%+d defence" % def)
		if move != 0: parts.append("%+d move" % move)
		if hp != 0: parts.append("%+d health" % hp)
		if text != "": parts.append(text)
		var line := ", ".join(parts)
		return line[0].to_upper() + line.substr(1) + ("" if line.ends_with(".") else ".")

class PotionDef:
	var id: StringName
	var title: String
	var price: int
	var text: String

	func _init(p_id: StringName, p_title: String, p_price: int, p_text: String) -> void:
		id = p_id
		title = p_title
		price = p_price
		text = p_text

class BoonDef:
	var id: StringName
	var hero: StringName  ## Empty for boons any hero can take.
	var title: String
	var text: String
	var stacks: int

	func _init(p_id: StringName, p_hero: StringName, p_title: String, p_text: String, p_stacks: int = 1) -> void:
		id = p_id
		hero = p_hero
		title = p_title
		text = p_text
		stacks = p_stacks

const LAST_FLOOR := 9
const BOSS_EVERY := 3
const MAX_PARTY := 4
const MAX_FATE := 5
const MAX_POTIONS := 6
const SIGHT := 8
const BOSSES: Array[StringName] = [&"ogre", &"slime_queen", &"dragon", &"lich", &"zargon"]
## Who can turn up at the end of each act. The seed decides.
const CAST: Array[Array] = [[&"ogre", &"slime_queen"], [&"dragon", &"lich"], [&"zargon"]]
const HERO_ORDER: Array[StringName] = [&"barbarian", &"dwarf", &"elf", &"wizard", &"rogue", &"bard", &"kevin"]

const DIFFICULTY_NAMES: Array[String] = ["", "Easy", "Medium", "Impossible"]
const DIFFICULTY_NOTES: Array[String] = ["",
	"Zargon had a nice lunch.",
	"Zargon read the rulebook.",
	"Zargon wrote the rulebook."]

static var heroes: Dictionary[StringName, HeroDef] = _index_heroes([
	HeroDef.new(&"barbarian", "Barbarian", "B", [8, 3, 2, 7], Shape.ORTHOGONAL,
		[&"cleave", &"charge"], Color("e0553d"),
		"Hits the four squares next to him.", "Shoves monsters 2 squares instead of 1."),
	HeroDef.new(&"dwarf", "Dwarf", "D", [7, 3, 3, 5], Shape.KING,
		[&"taunt", &"bomb"], Color("e6a23c"),
		"Hits all eight squares around him.", "Spots traps nearby and sells them for parts."),
	HeroDef.new(&"elf", "Elf", "E", [6, 3, 2, 8], Shape.ROOK,
		[&"volley", &"pin"], Color("63c74d"),
		"Shoots along rows and columns, never point blank.", "Walks through webs as if they were rude."),
	HeroDef.new(&"wizard", "Wizard", "W", [5, 2, 2, 6], Shape.ROOK_THROUGH,
		[&"fireball", &"mend", &"swap"], Color("5aa9ff"),
		"Zaps along rows and columns, through walls.", "Zapping a wet monster hurts every monster in that water."),
	HeroDef.new(&"rogue", "Rogue", "R", [5, 3, 2, 9], Shape.ORTHOGONAL,
		[&"shadowstep", &"vanish"], Color("b48cff"),
		"Hits the four squares next to her.", "2 extra dice when a friend stands next to the target."),
	HeroDef.new(&"bard", "Bard", "L", [6, 2, 2, 6], Shape.KING,
		[&"ballad", &"encore", &"heckle"], Color("ff8ac0"),
		"Swings a lute at all eight squares around him.", "The party heals 1 after every fight."),
	HeroDef.new(&"kevin", "Kevin", "K", [5, 2, 1, 8], Shape.ORTHOGONAL,
		[&"throw", &"clock_out"], Color("a6e04a"),
		"Stabs the four squares next to him.", "Knows where the traps are. Monsters attack him last."),
])

## A second way to play each hero, by the hero it belongs to. Earned with KIT_KILLS kills.
static var kits: Dictionary[StringName, HeroDef] = {
	&"barbarian": HeroDef.new(&"bouncer", "Bouncer", "B", [10, 2, 3, 5], Shape.ORTHOGONAL,
		[&"throw_out", &"taunt"], Color("e0553d"),
		"Hits the four squares next to him.", "Shoves monsters 2 squares instead of 1."),
	&"dwarf": HeroDef.new(&"sapper", "Sapper", "D", [6, 3, 2, 6], Shape.KING,
		[&"plant", &"bomb"], Color("e6a23c"),
		"Hits all eight squares around him.", "Spots traps nearby and sells them for parts."),
	&"elf": HeroDef.new(&"fencer", "Fencer", "E", [6, 3, 2, 8], Shape.ORTHOGONAL,
		[&"flurry", &"leap"], Color("63c74d"),
		"Stabs the four closest squares.", "Walks through webs as if they were rude."),
	&"wizard": HeroDef.new(&"intern", "Intern", "W", [6, 2, 2, 7], Shape.ROOK_THROUGH,
		[&"freeze", &"gust", &"swap"], Color("5aa9ff"),
		"Zaps along rows and columns, through walls.", "Zapping a wet monster hurts every monster in that water."),
	&"rogue": HeroDef.new(&"pickpocket", "Pickpocket", "R", [5, 3, 2, 9], Shape.ORTHOGONAL,
		[&"knives", &"rob", &"vanish"], Color("b48cff"),
		"Hits the four squares next to her.", "2 extra dice when a friend stands next to the target."),
	&"bard": HeroDef.new(&"drummer", "Drummer", "L", [7, 2, 3, 6], Shape.KING,
		[&"march", &"crescendo", &"encore"], Color("ff8ac0"),
		"Hits all eight squares around him, in time.", "The party heals 1 after every fight."),
	&"kevin": HeroDef.new(&"manager", "Kevin, manager", "K", [7, 3, 2, 7], Shape.ORTHOGONAL,
		[&"meeting", &"clock_out"], Color("a6e04a"),
		"Stabs the four squares next to him.", "Knows where the traps are. Monsters attack him last."),
}

static var monsters: Dictionary[StringName, MonsterDef] = _index_monsters([
	MonsterDef.new(&"goblin", "Goblin", [1, 2, 1, 7], Shape.ORTHOGONAL, 1.0, 1, 4, "Fast and underpaid."),
	MonsterDef.new(&"skeleton", "Skeleton", [2, 2, 2, 4], Shape.ORTHOGONAL, 1.4, 1, 5, "No guts. Literally."),
	MonsterDef.new(&"bat", "Bat", [1, 1, 2, 9], Shape.ORTHOGONAL, 0.9, 1, 3, "Bites, then flaps off."),
	MonsterDef.new(&"slime", "Slime", [3, 2, 1, 3], Shape.ORTHOGONAL, 1.8, 2, 6, "Splits in two when it dies."),
	MonsterDef.new(&"slimelet", "Slimelet", [1, 1, 0, 4], Shape.ORTHOGONAL, 0.6, 99, 1, "Half the slime, twice the attitude."),
	MonsterDef.new(&"spider", "Spider", [2, 2, 1, 6], Shape.ORTHOGONAL, 1.6, 2, 6, "Spits webs that pin heroes in place."),
	MonsterDef.new(&"bomber", "Bomber", [1, 1, 1, 6], Shape.ORTHOGONAL, 1.6, 2, 7, "Runs up, lights the fuse, waits a turn. Also explodes if you kill it."),
	MonsterDef.new(&"archer", "Bone archer", [1, 2, 1, 4], Shape.ROOK, 1.7, 2, 6, "Shoots along rows and columns."),
	MonsterDef.new(&"orc", "Orc", [3, 3, 2, 5], Shape.ORTHOGONAL, 2.3, 3, 8, "Hits hard. Reads slowly."),
	MonsterDef.new(&"shaman", "Shaman", [2, 2, 2, 4], Shape.ROOK, 2.3, 4, 10, "Heals monsters and hexes heroes."),
	MonsterDef.new(&"ghost", "Ghost", [2, 2, 3, 5], Shape.ORTHOGONAL, 2.2, 4, 9, "Floats through walls, furniture and small talk."),
	MonsterDef.new(&"imp", "Imp", [2, 2, 2, 6], Shape.QUEEN, 2.4, 4, 9, "Throws fire along rows, columns and diagonals."),
	MonsterDef.new(&"necromancer", "Necromancer", [3, 2, 2, 4], Shape.ROOK, 3.0, 5, 14, "Gets dead monsters back on their feet."),
	MonsterDef.new(&"knight", "Dread knight", [4, 4, 4, 4], Shape.KING, 3.8, 5, 14, "Heavy armour, reaches diagonals."),
	MonsterDef.new(&"golem", "Golem", [6, 4, 3, 3], Shape.ORTHOGONAL, 4.4, 7, 18, "Can't be shoved. Shoves you."),
	MonsterDef.new(&"mimic", "Mimic", [4, 4, 2, 4], Shape.ORTHOGONAL, 3.0, 99, 25, "Was a chest a second ago."),
	MonsterDef.new(&"ogre", "Gary the Ogre", [16, 4, 3, 4], Shape.KING, 9.0, 99, 60, "Winds up a slam. Move out of the red."),
	MonsterDef.new(&"slime_queen", "Doris the Slime Queen", [18, 3, 2, 4], Shape.KING, 9.0, 99, 60, "Runs the canteen. Every good hit knocks a piece of her loose."),
	MonsterDef.new(&"dragon", "Brenda the Dragon", [22, 4, 3, 5], Shape.KING, 12.0, 99, 120, "Head of accounting. Breathes fire over a whole lane."),
	MonsterDef.new(&"lich", "Nigel the Lich", [18, 3, 3, 4], Shape.ROOK, 12.0, 99, 120, "IT support. Restarts himself while a server is still running."),
	MonsterDef.new(&"zargon", "Zargon", [24, 4, 3, 5], Shape.ROOK_THROUGH, 14.0, 99, 200, "Cheats every other turn."),
])

static var abilities: Dictionary[StringName, AbilityDef] = _index_abilities([
	AbilityDef.new(&"cleave", "Cleave", Target.NONE, 1, 3, "Attack every monster in the eight squares around you."),
	AbilityDef.new(&"charge", "Charge", Target.ENEMY, 6, 3, "Rush a monster in your row or column and attack with 2 extra dice."),
	AbilityDef.new(&"taunt", "Stand fast", Target.NONE, 5, 3, "Gain 2 defence dice. Monsters nearby must attack you."),
	AbilityDef.new(&"bomb", "Bomb", Target.CELL, 5, 4, "3 dice to everything in a 3x3 square. Friends count as everything."),
	AbilityDef.new(&"volley", "Volley", Target.NONE, SIGHT, 4, "Shoot every monster you can reach right now."),
	AbilityDef.new(&"pin", "Pinning shot", Target.ENEMY, SIGHT, 3, "A normal shot with 1 extra die. The target can't move next turn."),
	AbilityDef.new(&"fireball", "Fireball", Target.CELL, 6, 3, "3 dice to everything in a 3x3 square. Yes, friends too."),
	AbilityDef.new(&"mend", "Mend", Target.ALLY, 6, 4, "Restore 3 health to a hero you can see."),
	AbilityDef.new(&"swap", "Swap", Target.UNIT, 7, 3, "Trade places with anyone you can see. Free action."),
	AbilityDef.new(&"shadowstep", "Shadowstep", Target.ENEMY, 7, 3, "Appear next to a monster you can see and attack it with 1 extra die."),
	AbilityDef.new(&"vanish", "Vanish", Target.NONE, 0, 4, "Monsters can't see you next turn. Your next attack rolls 2 extra dice. Free action."),
	AbilityDef.new(&"ballad", "Power ballad", Target.NONE, 5, 3, "Every hero nearby rolls 1 extra die on their next attack. Free action."),
	AbilityDef.new(&"encore", "Encore", Target.ALLY, 6, 4, "A friend who already acted gets to act again."),
	AbilityDef.new(&"heckle", "Heckle", Target.ENEMY, 6, 3, "The monster must go after you and rolls 2 fewer dice."),
	AbilityDef.new(&"throw", "Throw furniture", Target.ENEMY, 5, 2, "Pick up furniture next to you and throw it for 4 dice. Kegs do what kegs do."),
	AbilityDef.new(&"clock_out", "Clock out", Target.ENEMY, 5, 4, "Tell a monster with 3 health or less that its shift is over. It goes home."),
	AbilityDef.new(&"throw_out", "Throw out", Target.ENEMY, 1, 3, "Throw a monster next to you 3 squares. Whatever stops it does 2 damage."),
	AbilityDef.new(&"plant", "Plant a keg", Target.CELL, 2, 3, "Put an explosive barrel on a free square. Free action. Goes off when hit, or by itself after two rounds."),
	AbilityDef.new(&"flurry", "Flurry", Target.ENEMY, 1, 3, "Attack a monster next to you three times, each with 1 fewer die."),
	AbilityDef.new(&"leap", "Leap", Target.CELL, 4, 3, "Jump to a free square you can see, over whatever is in the way. Free action."),
	AbilityDef.new(&"freeze", "Air conditioning", Target.CELL, 6, 3, "2 dice to every monster in a 3x3 square. Survivors can't move next turn."),
	AbilityDef.new(&"gust", "Gust", Target.NONE, 2, 3, "Push every monster within 2 squares 2 squares away. Free action."),
	AbilityDef.new(&"knives", "Knife fan", Target.NONE, 2, 3, "Attack every monster within 2 squares with 1 fewer die."),
	AbilityDef.new(&"rob", "Pick pocket", Target.ENEMY, 1, 2, "Take 8 gold from a monster next to you, and the key if it has one. It rolls 1 fewer die next turn. Free action."),
	AbilityDef.new(&"march", "March", Target.NONE, 6, 3, "Every hero nearby can move 3 more squares this turn. Free action."),
	AbilityDef.new(&"crescendo", "Crescendo", Target.NONE, SIGHT, 4, "1 damage to every monster you can see."),
	AbilityDef.new(&"meeting", "Quick meeting", Target.ENEMY, 6, 3, "The monster spends its next turn in a meeting."),
	AbilityDef.new(&"shove", "Shove", Target.ENEMY, 1, 0, "Push a monster next to you away. Into a wall it takes 1 damage. Into lava or a pit it leaves the game."),
])

const NO_FLAG := &""

static var gear: Dictionary[StringName, GearDef] = _index_gear([
	GearDef.new(&"hand_axe", "Hand axe", &"weapon", 1, 40, [1, 0, 0, 0], NO_FLAG, "", "For hands."),
	GearDef.new(&"stick", "Pointy stick", &"weapon", 1, 25, [1, -1, 1, 0], NO_FLAG, "", "Technically a spear. Legally a twig."),
	GearDef.new(&"broadsword", "Broadsword", &"weapon", 2, 85, [2, 0, -1, 0], NO_FLAG, "", "Twice the sword, half the subtlety."),
	GearDef.new(&"vampire_fork", "Vampiric fork", &"weapon", 2, 90, [1, 0, 0, 0], &"lifesteal", "heal 1 on a kill", "Stolen from a very goth buffet."),
	GearDef.new(&"frying_pan", "Frying pan", &"weapon", 1, 45, [1, 1, 0, 0], NO_FLAG, "", "Cast iron. Blocks arrows, makes eggs."),
	GearDef.new(&"tax_axe", "Taxe", &"weapon", 2, 70, [1, 0, 0, 0], &"greed", "+4 gold per kill", "It always collects."),
	GearDef.new(&"doom_blade", "Blade of mild doom", &"weapon", 3, 150, [3, 0, 0, -2], NO_FLAG, "", "Whispers. Mostly about itself."),
	GearDef.new(&"plunger", "Plunger", &"weapon", 1, 45, [1, 0, 0, 0], &"sticky", "monsters you hit can't move next turn", "Do not ask where it has been."),
	GearDef.new(&"trombone", "Trombone", &"weapon", 2, 75, [1, 0, 0, 0], &"shover", "your shoves deal 1 more damage", "Forty percent weapon, sixty percent noise."),
	GearDef.new(&"torch_club", "Torch on a stick", &"weapon", 2, 85, [1, 0, 0, 0], &"igniter", "a kill sets the square on fire", "Health and safety would like a word."),
	GearDef.new(&"big_sword", "Compensator", &"weapon", 3, 145, [2, 1, -1, 0], NO_FLAG, "", "It's a normal size. For a door."),
	GearDef.new(&"umbrella", "Umbrella", &"weapon", 1, 40, [0, 1, 1, 0], NO_FLAG, "", "Bad luck indoors. Everything here is indoors."),
	GearDef.new(&"keyboard", "Mechanical keyboard", &"weapon", 2, 80, [2, 0, 0, -1], NO_FLAG, "", "They can hear you coming three floors away."),
	GearDef.new(&"cardboard", "Cardboard armour", &"armor", 1, 20, [0, 1, 0, 0], NO_FLAG, "", "Do not get wet."),
	GearDef.new(&"chain_mail", "Chain mail", &"armor", 2, 70, [0, 2, -1, 0], NO_FLAG, "", "Forward to ten friends or be cursed."),
	GearDef.new(&"plate_mail", "Plate mail", &"armor", 3, 130, [0, 3, -2, 1], NO_FLAG, "", "Dishwasher safe."),
	GearDef.new(&"leather", "Leather jacket", &"armor", 1, 50, [0, 1, 1, 0], NO_FLAG, "", "Cool enough to raise your movement."),
	GearDef.new(&"hedgehog", "Hedgehog vest", &"armor", 2, 75, [0, 1, 0, 0], &"thorns", "a blocked melee hit deals 1 back", "The hedgehogs volunteered."),
	GearDef.new(&"bathrobe", "Wizard's bathrobe", &"armor", 2, 80, [0, 1, 0, 0], &"haste", "abilities recharge 1 turn sooner", "Nobody asks what is under it."),
	GearDef.new(&"tuxedo", "Tuxedo", &"armor", 2, 85, [1, 1, 0, 0], NO_FLAG, "", "Dressed to be killed."),
	GearDef.new(&"oven_mitts", "Fireproof apron", &"armor", 1, 50, [0, 1, 0, 0], &"fireproof", "fire and explosions can't hurt you", "Says 'kiss the cook'. Nobody has."),
	GearDef.new(&"pyjamas", "Flannel pyjamas", &"armor", 1, 45, [0, 0, 0, 3], NO_FLAG, "", "It was supposed to be a quiet night."),
	GearDef.new(&"mascot", "Mascot suit", &"armor", 3, 135, [0, 2, 0, 2], NO_FLAG, "", "Go Badgers."),
	GearDef.new(&"boots", "Boots of leaving", &"trinket", 1, 45, [0, 0, 2, 0], NO_FLAG, "", "Great for exits."),
	GearDef.new(&"lunchbox", "Packed lunch", &"trinket", 1, 40, [0, 0, 0, 2], NO_FLAG, "", "Mum cut the crusts off."),
	GearDef.new(&"helmet", "Bucket", &"trinket", 1, 40, [0, 1, 0, 0], NO_FLAG, "", "Visibility: none. Safety: some."),
	GearDef.new(&"rabbit_foot", "Rabbit's foot", &"trinket", 2, 85, [0, 0, 0, 0], &"lucky", "turn one missed die per attack into a skull", "The rabbit was less lucky."),
	GearDef.new(&"glasses", "Reading glasses", &"trinket", 1, 35, [0, 0, 0, 0], &"trapsense", "see traps within 3 squares", "The traps were labelled the whole time."),
	GearDef.new(&"rubber_duck", "Rubber duck", &"trinket", 2, 65, [0, 1, 0, 1], NO_FLAG, "", "Listens to all your problems."),
	GearDef.new(&"whistle", "Referee whistle", &"trinket", 2, 70, [0, 0, 0, 0], &"haste", "abilities recharge 1 turn sooner", "Technically everything here is a foul."),
	GearDef.new(&"scarf", "Very long scarf", &"trinket", 2, 75, [1, 0, 1, 0], NO_FLAG, "", "Flaps dramatically, even indoors."),
	GearDef.new(&"skates", "Roller skates", &"trinket", 2, 65, [0, -1, 4, 0], NO_FLAG, "", "Stopping is a separate skill."),
	GearDef.new(&"laptop", "Student laptop", &"trinket", 3, 105, [0, 1, 0, 0], &"haste", "abilities recharge 1 turn sooner", "Runs hot. Compiles eventually."),
	GearDef.new(&"stapler", "Red stapler", &"trinket", 3, 110, [1, 0, 0, 0], &"lucky", "turn one missed die per attack into a skull", "Somebody in accounting is looking for this."),
	GearDef.new(&"crown", "Paper crown", &"trinket", 3, 120, [1, 1, 0, 1], NO_FLAG, "", "Fell out of a cracker. Still counts."),
])

static var potions: Dictionary[StringName, PotionDef] = _index_potions([
	PotionDef.new(&"healing", "Healing potion", 25, "Restore 4 health."),
	PotionDef.new(&"rage", "Hot sauce", 25, "3 extra dice on your next attack."),
	PotionDef.new(&"stone", "Liquid courage", 25, "2 extra defence dice for 2 turns."),
	PotionDef.new(&"speed", "Triple espresso", 20, "Move again, 4 squares further."),
	PotionDef.new(&"smoke", "Smoke in a jar", 25, "Monsters can't see you next turn."),
	PotionDef.new(&"tonic", "Second wind", 30, "Act again this turn."),
	PotionDef.new(&"mystery", "Suspicious brew", 12, "Does something. Probably."),
])

static var boons: Dictionary[StringName, BoonDef] = _index_boons([
	BoonDef.new(&"tough", &"", "Second breakfast", "+2 max health, healed on the spot.", 3),
	BoonDef.new(&"quick", &"", "Cardio", "+1 move.", 2),
	BoonDef.new(&"sharp", &"", "Read the manual", "+1 attack die.", 2),
	BoonDef.new(&"guarded", &"", "Trust issues", "+1 defence die.", 2),
	BoonDef.new(&"bully", &"", "Personal space", "Your shoves deal 1 more damage.", 2),
	BoonDef.new(&"asbestos", &"", "Fire drill", "Fire and explosions can't hurt you."),
	BoonDef.new(&"closer", &"", "Closing argument", "+1 attack die against monsters that are already hurt."),
	BoonDef.new(&"long_arms", &"barbarian", "Long arms", "Attack diagonals too."),
	BoonDef.new(&"bloodlust", &"barbarian", "Bloodlust", "The first kill each turn gives your action back."),
	BoonDef.new(&"stubborn", &"barbarian", "Too angry to die", "Once per floor, survive a killing blow with 1 health."),
	BoonDef.new(&"big_cleave", &"barbarian", "Helicopter", "Cleave rolls 1 more die and recharges a turn sooner."),
	BoonDef.new(&"underdog", &"barbarian", "Sore loser", "+2 attack dice while at half health or less."),
	BoonDef.new(&"spikes", &"dwarf", "Spiky personality", "When you block a melee hit completely, the attacker takes 1."),
	BoonDef.new(&"polearm", &"dwarf", "Broom handle", "Also hit two squares away in a straight line."),
	BoonDef.new(&"big_bomb", &"dwarf", "Family size bomb", "Bomb rolls 2 more dice and spares friends."),
	BoonDef.new(&"nap", &"dwarf", "Combat nap", "Stand fast also heals 1."),
	BoonDef.new(&"prospector", &"dwarf", "Nose for gold", "The party finds 50% more gold."),
	BoonDef.new(&"queen", &"elf", "Trick shot", "Shoot along diagonals too."),
	BoonDef.new(&"point_blank", &"elf", "Point blank", "Shoot monsters right next to you."),
	BoonDef.new(&"double", &"elf", "Double nock", "Attack twice per turn. The second shot rolls 1 fewer die."),
	BoonDef.new(&"pierce", &"elf", "Kebab", "Arrows pass through monsters and hit everything behind."),
	BoonDef.new(&"slippery", &"elf", "Slippery", "Move through monsters."),
	BoonDef.new(&"chain", &"wizard", "Static shock", "Your zaps jump to one more monster next to the target."),
	BoonDef.new(&"frost", &"wizard", "Cold hands", "Monsters you damage can't move next turn."),
	BoonDef.new(&"big_fire", &"wizard", "No safety training", "Fireball rolls 2 more dice."),
	BoonDef.new(&"aimed_fire", &"wizard", "Some safety training", "Fireball spares friends."),
	BoonDef.new(&"medic", &"wizard", "Medical degree", "Mend heals 2 more and recharges a turn sooner."),
	BoonDef.new(&"glass", &"wizard", "Glass cannon", "+2 attack dice, -1 max health."),
	BoonDef.new(&"big_step", &"rogue", "Long shadow", "Shadowstep rolls 2 more dice."),
	BoonDef.new(&"assassin", &"rogue", "Clean getaway", "A kill recharges Shadowstep."),
	BoonDef.new(&"pockets", &"rogue", "Deep pockets", "Every hit steals 3 gold."),
	BoonDef.new(&"smoke_bomb", &"rogue", "Group discount", "Vanish hides the friends next to you too."),
	BoonDef.new(&"dodge", &"rogue", "Wasn't there", "The first hit you take each fight misses."),
	BoonDef.new(&"loud", &"bard", "Turned up to eleven", "Power ballad gives 2 extra dice."),
	BoonDef.new(&"solo", &"bard", "Lute solo", "Power ballad also deals 1 to monsters next to you."),
	BoonDef.new(&"lullaby", &"bard", "Lullaby", "Heckled monsters can't move either."),
	BoonDef.new(&"tour", &"bard", "World tour", "Encore recharges 2 turns sooner."),
	BoonDef.new(&"merch", &"bard", "Merch table", "The party finds 30% more gold."),
	BoonDef.new(&"heavy", &"kevin", "Lift with the knees", "Thrown furniture rolls 2 more dice."),
	BoonDef.new(&"union", &"kevin", "Union rep", "Clock out works on monsters with 5 health or less."),
	BoonDef.new(&"ninja", &"kevin", "Employee discount", "The shop is 20% cheaper."),
	BoonDef.new(&"keys", &"kevin", "Knows a shortcut", "+2 move, and you walk through monsters."),
	BoonDef.new(&"long_throw", &"barbarian", "Door policy", "Throw out does 2 more damage."),
	BoonDef.new(&"bulk_order", &"dwarf", "Bulk order", "Plant a keg recharges 2 turns sooner."),
	BoonDef.new(&"fourth_cut", &"elf", "One for luck", "Flurry attacks a fourth time."),
	BoonDef.new(&"deep_freeze", &"wizard", "Broken thermostat", "Air conditioning rolls 2 more dice."),
	BoonDef.new(&"good_knives", &"rogue", "The good knives", "Knife fan rolls all your dice."),
	BoonDef.new(&"gong", &"bard", "Gong", "Crescendo does 2 damage."),
	BoonDef.new(&"long_meeting", &"kevin", "Any other business", "Meetings take 2 turns."),
	BoonDef.new(&"backup", &"kevin", "Nobody notices Kevin", "+2 defence dice when a friend stands next to you."),
])

## Upgrades that only make sense with a certain ability.
const BOON_NEEDS: Dictionary[StringName, StringName] = {
	&"big_cleave": &"cleave", &"big_bomb": &"bomb", &"nap": &"taunt", &"queen": &"volley", &"point_blank": &"volley", &"pierce": &"volley",
	&"big_fire": &"fireball", &"aimed_fire": &"fireball", &"medic": &"mend", &"big_step": &"shadowstep", &"assassin": &"shadowstep",
	&"smoke_bomb": &"vanish", &"loud": &"ballad", &"solo": &"ballad", &"lullaby": &"heckle", &"tour": &"encore", &"heavy": &"throw",
	&"union": &"clock_out", &"long_throw": &"throw_out", &"bulk_order": &"plant", &"fourth_cut": &"flurry", &"deep_freeze": &"freeze",
	&"good_knives": &"knives", &"gong": &"crescendo", &"long_meeting": &"meeting",
}
const KIT_KILLS := 15


static func _index_heroes(list: Array[HeroDef]) -> Dictionary[StringName, HeroDef]:
	var out: Dictionary[StringName, HeroDef] = {}
	for d in list: out[d.id] = d
	return out

static func _index_monsters(list: Array[MonsterDef]) -> Dictionary[StringName, MonsterDef]:
	var out: Dictionary[StringName, MonsterDef] = {}
	for d in list: out[d.id] = d
	return out

static func _index_abilities(list: Array[AbilityDef]) -> Dictionary[StringName, AbilityDef]:
	var out: Dictionary[StringName, AbilityDef] = {}
	for d in list: out[d.id] = d
	return out

static func _index_gear(list: Array[GearDef]) -> Dictionary[StringName, GearDef]:
	var out: Dictionary[StringName, GearDef] = {}
	for d in list: out[d.id] = d
	return out

static func _index_potions(list: Array[PotionDef]) -> Dictionary[StringName, PotionDef]:
	var out: Dictionary[StringName, PotionDef] = {}
	for d in list: out[d.id] = d
	return out

static func _index_boons(list: Array[BoonDef]) -> Dictionary[StringName, BoonDef]:
	var out: Dictionary[StringName, BoonDef] = {}
	for d in list: out[d.id] = d
	return out
