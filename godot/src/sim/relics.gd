class_name Relics
## Things the whole party shares. Each one bends a rule somewhere in Dungeon or Run.

class RelicDef:
	var id: StringName
	var title: String
	var text: String
	var joke: String

	func _init(p_id: StringName, p_title: String, p_text: String, p_joke: String) -> void:
		id = p_id
		title = p_title
		text = p_text
		joke = p_joke

const PRICE := 110
## Only the authors hand these out.
const SIGNED: Array[StringName] = [&"pathfinding", &"reset"]

static var all: Dictionary[StringName, RelicDef] = _index([
	RelicDef.new(&"snacks", "Snack bowl", "Everyone heals 1 when a fight ends.", "Mostly crumbs. Still counts."),
	RelicDef.new(&"own_dice", "Your own dice", "The first attack each fight rolls 2 extra dice.", "They live in a velvet bag."),
	RelicDef.new(&"rulebook", "Stolen rulebook", "Half your objections cost no Fate.", "Heavily annotated. Mostly 'NO'."),
	RelicDef.new(&"egg_timer", "Egg timer", "Everyone gets 3 extra move in the first round of a fight.", "Tick tick tick tick tick."),
	RelicDef.new(&"magnet", "Fridge magnet", "Find 30% more gold.", "Also collects three spoons."),
	RelicDef.new(&"insurance", "Insurance policy", "Once per floor, a fallen hero gets back up with 3 health.", "Does not cover dragons. Except it does."),
	RelicDef.new(&"wellies", "Rubber boots", "Water and webs don't bother the party.", "Squeak with every step."),
	RelicDef.new(&"oven_gloves", "Oven gloves", "Fire and explosions do 1 less damage to heroes.", "Shaped like crocodiles."),
	RelicDef.new(&"tally", "Tally marks", "Every 7th kill gives 1 Fate.", "Scratched into the table. He was furious."),
	RelicDef.new(&"megaphone", "Megaphone", "Shoves push 1 square further.", "Personal space, amplified."),
	RelicDef.new(&"paraffin", "Can of paraffin", "Your explosions and kegs roll 2 extra dice.", "Keep away from candles. Or don't."),
	RelicDef.new(&"party_hat", "Party hat", "Heroes at full health roll 1 extra attack die.", "Morale is a real number."),
	RelicDef.new(&"plaster", "Big plaster", "Heroes at half health or less roll 1 extra defence die.", "With cartoon dinosaurs."),
	RelicDef.new(&"coffee", "Office coffee", "Everyone gets +1 move.", "Tastes like the pot it came from."),
	RelicDef.new(&"whetstone", "Whetstone", "Heroes holding a weapon roll 1 extra attack die.", "It's a rock. It's a good rock."),
	RelicDef.new(&"coupons", "Coupon book", "The shop is 25% cheaper.", "Expired in the third age. He never checks."),
	RelicDef.new(&"spare_dice", "Spare fate", "Hold up to 3 more Fate, and gain 2 now.", "Found between the sofa cushions."),
	RelicDef.new(&"doorbell", "Doorbell", "Monsters roll 1 fewer defence die in the first round of a fight.", "They all look at the wrong door."),
	RelicDef.new(&"blueprints", "Blueprints", "See every trap, mimic and hidden door.", "Signed by the architect. In crayon."),
	RelicDef.new(&"cactus", "Desk cactus", "The first melee hit on a hero each round hurts the attacker for 1.", "Called Philip."),
	RelicDef.new(&"piggy", "Piggy bank", "Earn 15% interest on your gold at every camp, up to 30.", "Oinks when the market is up."),
	RelicDef.new(&"ham", "Emergency ham", "Healing potions restore 2 more, and drinking one heals the others for 1.", "Break glass. Eat ham."),
	RelicDef.new(&"trophy", "Participation trophy", "Pick from 4 upgrades instead of 3.", "Everyone's a winner. Except them."),
	RelicDef.new(&"dominoes", "Dominoes", "A kill deals 1 damage to a monster next to the body.", "Set up properly, this is the whole game."),
	RelicDef.new(&"gavel", "Tiny gavel", "Every objection also deals 1 damage to every monster you see.", "Order. ORDER."),
	RelicDef.new(&"whiteboard", "Whiteboard", "Every ability recharges 1 turn sooner.", "Says DO NOT ERASE. Nobody knows who wrote it."),
	RelicDef.new(&"loaded_die", "Loaded die", "Your first attack each round turns one missed die into a skull.", "It's fair. It's fair every time."),
	RelicDef.new(&"bubble_wrap", "Bubble wrap", "The first hit on each hero does nothing, once per floor.", "Pop. Pop pop pop."),
	RelicDef.new(&"energy", "Energy drink sponsor", "Drinking a potion adds 2 dice to that hero's next attack.", "Contains one full lightning."),
	RelicDef.new(&"receipt", "Very long receipt", "Sell gear for twice as much.", "There is a survey at the bottom. There is always a survey."),
	RelicDef.new(&"bowling", "Bowling ball", "Monsters you shove into other monsters hurt them for 2 more.", "Wobbles menacingly."),
	RelicDef.new(&"matches", "Box of matches", "Fire hurts monsters for 1 more.", "Three left. There are always three left."),
	RelicDef.new(&"doormat", "Welcome mat", "Monsters can't move on the first turn after you open the door on them.", "WIPE YOUR FEET, it says. They do."),
	RelicDef.new(&"first_aid", "First aid course", "Everyone heals 3 when an elite or a boss dies.", "Two hours, one certificate, no practical."),
	RelicDef.new(&"calculator", "Pocket calculator", "Every 6th hit you land does double damage.", "Solar powered. In a dungeon."),
	RelicDef.new(&"mulligan", "Mulligan", "The first re-roll on each floor costs no Fate.", "It slipped. It clearly slipped."),
	RelicDef.new(&"sock", "Lucky sock", "Black shields block for heroes too.", "Unwashed since the winning streak began."),
	RelicDef.new(&"pathfinding", "Nikolas's pathfinding", "Everyone walks through monsters and gets +1 move.", "\"Nikolhs came in clutch for the pathfinding.\""),
	RelicDef.new(&"reset", "Anestis's great reset", "Once per floor, when a hero drops to 2 health or less, everyone heals 2 and every ability is ready.", "\"The reset was kinda worth it...\""),
])


static func _index(list: Array[RelicDef]) -> Dictionary[StringName, RelicDef]:
	var out: Dictionary[StringName, RelicDef] = {}
	for d in list: out[d.id] = d
	return out
