class_name Feats
## Every achievement. Each one measures something and is done once that reaches its goal.
## Some look at the run in progress, the rest at everything the profile remembers.

class Feat:
	var id: StringName
	var title: String
	var text: String
	var icon: StringName
	var goal: int
	var measure: Callable  ## Takes the Run, returns how far along it is.
	var secret: bool

	func _init(p_id: StringName, p_title: String, p_text: String, p_icon: StringName, p_measure: Callable, p_goal: int = 1, p_secret: bool = false) -> void:
		id = p_id
		title = p_title
		text = p_text
		icon = p_icon
		measure = p_measure
		goal = p_goal
		secret = p_secret

## Cosmetic dice, and how many achievements each set takes. -1 means all of them.
const DICE: Array[Array] = [
	[&"bone", "Bone", 0], [&"cherry", "Cherry", 5], [&"jade", "Jade", 12], [&"ink", "Ink", 20],
	[&"brass", "Brass", 30], [&"lava", "Lava", 42], [&"his", "His own", -1],
]

static var all: Array[Feat] = [
	# The table
	Feat.new(&"gary", "Performance review", "Beat Gary.", &"boss", _killed(&"ogre")),
	Feat.new(&"doris", "Kitchen's closed", "Beat Doris.", &"boss", _killed(&"slime_queen")),
	Feat.new(&"brenda", "Books balanced", "Beat Brenda.", &"boss", _killed(&"dragon")),
	Feat.new(&"nigel", "Ticket closed", "Beat Nigel.", &"boss", _killed(&"lich")),
	Feat.new(&"win", "Table flipped", "Beat Zargon.", &"zargon_angry", func(r: Run) -> int: return int(r.won)),
	Feat.new(&"hard", "Read the whole rulebook", "Beat Zargon on Impossible.", &"rulebook", func(r: Run) -> int: return int(r.won and r.difficulty == 3)),
	Feat.new(&"wins", "Regular game night", "Beat Zargon 5 times.", &"crown", func(_r: Run) -> int: return Profile.wins(), 5),
	Feat.new(&"small", "Party of two", "Beat Zargon with two heroes or fewer.", &"party_hat", func(r: Run) -> int: return int(r.won and r.heroes.size() <= 2)),
	Feat.new(&"alone", "Table for one", "Beat Zargon with a single hero.", &"lunchbox", func(r: Run) -> int: return int(r.won and r.heroes.size() == 1)),
	Feat.new(&"together", "Nobody left behind", "Beat Zargon with a party of four, all standing.", &"heart", func(r: Run) -> int: return int(r.won and r.living().size() == 4)),
	Feat.new(&"overtime", "Unpaid overtime", "Reach floor 12.", &"stairs", func(r: Run) -> int: return r.depth, 12),
	Feat.new(&"deep", "Below the basement", "Reach floor 18.", &"stairs", func(r: Run) -> int: return r.depth, 18),

	# Asking for it
	Feat.new(&"cursed", "Asked for it", "Beat Zargon with three house rules on.", &"warning", func(r: Run) -> int: return r.mutators.size() if r.won else 0, 3),
	Feat.new(&"grudge", "It's personal", "Beat Zargon at Grudge 1.", &"zargon_neutral", func(r: Run) -> int: return int(r.won and r.grudge >= 1)),
	Feat.new(&"grudge5", "Held against you", "Beat Zargon at Grudge 5.", &"zargon_smug", func(_r: Run) -> int: return Profile.grudge_beaten(), 5),
	Feat.new(&"grudge10", "Let it go", "Beat Zargon at Grudge 10.", &"zargon_laugh", func(_r: Run) -> int: return Profile.grudge_beaten(), 10),
	Feat.new(&"daily", "Regular customer", "Finish a daily dungeon.", &"daily", func(r: Run) -> int: return int(r.daily != "" and r.won)),
	Feat.new(&"week", "Season ticket", "Play seven daily dungeons.", &"daily", func(_r: Run) -> int: return Profile.dailies(), 7),
	Feat.new(&"rival", "Friendly rivalry", "Beat the score in a friend's challenge.", &"trophy", func(r: Run) -> int: return int(r.target > 0 and r.score() > r.target)),
	Feat.new(&"polite", "Took it like an adult", "Beat Zargon without a single objection.", &"gavel", func(r: Run) -> int: return int(r.won and r.objections == 0)),

	# The people
	Feat.new(&"roster", "Full roster", "Unlock every hero.", &"boon", func(_r: Run) -> int: return Defs.HERO_ORDER.filter(Profile.unlocked).size(), 7),
	Feat.new(&"kit", "Second job", "Earn a hero's second kit.", &"gear", func(_r: Run) -> int: return Defs.HERO_ORDER.filter(Profile.has_kit).size()),
	Feat.new(&"kits", "Career change", "Earn all seven second kits.", &"gear", func(_r: Run) -> int: return Defs.HERO_ORDER.filter(Profile.has_kit).size(), 7),
	Feat.new(&"cast", "Everyone gets a turn", "Beat Zargon with each of the seven heroes.", &"encore", func(_r: Run) -> int: return Profile.won_with(), 7),
	Feat.new(&"kevin", "Freelancer", "Let Kevin out of his cage.", &"key", _total(&"freed_kevin")),
	Feat.new(&"friendly", "Teamwork", "Kill one hero with another.", &"mocked", _total(&"friendly_kills"), 1, true),
	Feat.new(&"last_one", "Somebody has to", "Beat a boss with one hero left out of three or more.", &"grave_feat", _total(&"last_one")),

	# Fighting
	Feat.new(&"clean", "Not a scratch", "Clear a floor without taking damage.", &"defence", _total(&"clean_floors")),
	Feat.new(&"clean_boss", "Dry-cleaned", "Beat a boss without taking damage on that floor.", &"plate_mail", _total(&"clean_bosses")),
	Feat.new(&"quick", "Short meeting", "Beat a boss within three rounds.", &"egg_timer", _total(&"quick_bosses")),
	Feat.new(&"multi", "Efficient", "Defeat three monsters with one ability.", &"cleave", _best(&"multi"), 3),
	Feat.new(&"multi5", "Very efficient", "Defeat five monsters with one ability.", &"fireball", _best(&"multi"), 5),
	Feat.new(&"big_hit", "That die was cocked", "Hit for 7 or more.", &"attack", _best(&"big_hit"), 7),
	Feat.new(&"big_hit2", "Put the dice down", "Hit for 12 or more.", &"rage", _best(&"big_hit"), 12),
	Feat.new(&"overkill", "That was unnecessary", "Beat a monster by 5 more than it needed.", &"doom_blade", _total(&"overkill")),
	Feat.new(&"far", "Wrong postcode", "Defeat a monster from 7 or more squares away.", &"volley", _total(&"long_shots")),
	Feat.new(&"brink", "It's only a flesh wound", "Defeat a monster with a hero on 1 health.", &"plaster", _total(&"last_stands")),
	Feat.new(&"holes", "Mind the gap", "Shove 5 monsters into holes in one run.", &"shove", _best(&"holes"), 5),
	Feat.new(&"kegs", "Keg party", "Blow up 40 kegs.", &"paraffin", _total(&"kegs"), 40),
	Feat.new(&"elites", "Middle management", "Defeat 8 elite monsters in one run.", &"skull", _best(&"elites"), 8),
	Feat.new(&"kills", "Staffing problem", "Defeat 250 monsters.", &"skull", _total(&"kills"), 250),
	Feat.new(&"kills2", "Extinction event", "Defeat 1500 monsters.", &"skull", _total(&"kills"), 1500),
	Feat.new(&"zoo", "Seen them all", "Defeat every kind of monster.", &"search", func(_r: Run) -> int: return Defs.monsters.keys().filter(func(k: StringName) -> bool: return Profile.killed(k) > 0).size(), Defs.monsters.size()),
	Feat.new(&"meetings", "Could have been an email", "Send 10 monsters to meetings.", &"meeting", _total(&"meetings"), 10),
	Feat.new(&"unplug", "Did you try unplugging it", "Unplug all three of Nigel's servers in one fight.", &"plunger", _best(&"unplugged"), 3),

	# Rules
	Feat.new(&"objection", "Rules lawyer", "Overrule Zargon 10 times in one run.", &"gavel", func(r: Run) -> int: return r.objections, 10),
	Feat.new(&"court", "Court is in session", "Overrule Zargon 100 times.", &"gavel", _total(&"objections"), 100),
	Feat.new(&"fate", "Roll until you like it", "Spend 12 Fate in one run.", &"fate", _best(&"fate_spent"), 12),
	Feat.new(&"command", "Admin password", "Type a command that belongs to Zargon.", &"lock", _total(&"my_command"), 1, true),

	# Stuff
	Feat.new(&"rich", "Loot goblin", "Hold 400 gold.", &"gold", _best(&"richest"), 400),
	Feat.new(&"relics", "Hoarder", "Own 8 relics at once.", &"relic", func(r: Run) -> int: return r.relics.size(), 8),
	Feat.new(&"catalogue", "Catalogue", "Find 30 different relics.", &"relic", func(_r: Run) -> int: return Profile.found("relics"), 30),
	Feat.new(&"wardrobe", "Wardrobe department", "Find every piece of gear.", &"tuxedo", func(_r: Run) -> int: return Profile.found("gear"), Defs.gear.size()),
	Feat.new(&"secrets", "Loose brick", "Find 3 hidden rooms in one run.", &"blueprints", _best(&"secrets"), 3),
	Feat.new(&"mimic", "Trust issues", "Meet a mimic.", &"chest_feat", _total(&"mimics")),
	Feat.new(&"mimics", "Never learns", "Open 12 mimics.", &"chest_feat", _total(&"mimics"), 12),
	Feat.new(&"heist", "Wasn't nailed down", "Escape with a golden idol.", &"idol", _total(&"heists")),
	Feat.new(&"sold", "Car boot sale", "Sell 25 pieces of gear.", &"coupons", _total(&"sold"), 25),
	Feat.new(&"potions", "Stay hydrated", "Drink 60 potions.", &"healing", _total(&"potions"), 60),
	Feat.new(&"talker", "Good listener", "Talk to 25 strangers.", &"mystery", _total(&"events"), 25),

	# Where it came from
	Feat.new(&"authors", "Met the makers", "Find the two authors in the dungeon.", &"laptop", _total(&"authors")),
	Feat.new(&"signed", "Signed by both", "Carry both authors' relics in one run.", &"pathfinding", func(r: Run) -> int: return Relics.SIGNED.filter(r.has).size(), 2),
	Feat.new(&"original", "Player one", "Clear a level of the original game.", &"original", _total(&"original_levels")),
	Feat.new(&"original5", "Make your move", "Clear level 5 of the original game in one go.", &"original", _total(&"original_deep"), 5),
	Feat.new(&"credits", "Stayed for the credits", "Read them to the end.", &"scarf", _total(&"credits"), 1, true),
	Feat.new(&"all", "Get some fresh air", "Earn every other achievement.", &"feat", func(_r: Run) -> int: return Profile.feat_count(), 0),
]


static func by_id(id: StringName) -> Feat:
	for f in all:
		if f.id == id:
			return f
	return null


## How many achievements a dice set needs.
static func dice_price(i: int) -> int:
	return DICE[i][2] if int(DICE[i][2]) >= 0 else all.size()


static func _killed(kind: StringName) -> Callable:
	return func(_r: Run) -> int: return Profile.killed(kind)


## Counted across every run.
static func _total(key: StringName) -> Callable:
	return func(_r: Run) -> int: return Profile.total(key)


## Counted in this run only.
static func _best(key: StringName) -> Callable:
	return func(r: Run) -> int: return r.tally.get(key, 0)
