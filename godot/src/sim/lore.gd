class_name Lore
## Every joke lives here. HeroQuest and Zargon are Hasbro names, so rename them
## in this file before publishing the game anywhere.

const GAME_TITLE := "HeroQuest"
const VILLAIN := "Zargon"

const NAMES: Array[String] = [
	"Kevin", "Brenda", "Steve", "Doug", "Linda", "Gerald", "Susan", "Nigel", "Tina", "Barry",
	"Carol", "Keith", "Debbie", "Clive", "Pam", "Trevor", "Sheila", "Norman", "Janet", "Colin",
	"Maureen", "Stavros", "Takis", "Voula", "Mitsos", "Soula", "Babis", "Toula", "Ron", "Agnes",
]

const BIOS: Array[String] = [
	"Two days from retirement.",
	"Just covering a shift.",
	"Has a mortgage.",
	"Employee of the month, October.",
	"Told the family it's an office job.",
	"Was promised snacks.",
	"Doing this for the exposure.",
	"Thinks you are the monster.",
	"Has a podcast.",
	"Failed the hero exam twice.",
	"On probation.",
	"Lists 'lurking' as a hobby.",
	"Would rather be gardening.",
	"Never read the contract.",
	"Allergic to swords.",
	"Third generation dungeon staff.",
	"Working from dungeon three days a week.",
	"Believes in the mission statement.",
	"Has been standing in this room since Tuesday.",
	"Loves board games. Hates this one.",
	"In a band. You haven't heard of it.",
	"Still owes the orcs 20 gold.",
	"Brought a packed lunch. It's still in there.",
	"Applied for the library. Got this.",
	"Has asked twice about the ventilation.",
	"Is only here for the pension.",
	"Named the sword. Won't say what.",
	"Moved here for the schools.",
	"Union member since the last party.",
	"Practised that growl in a mirror.",
	"Has a birthday on Thursday.",
	"Keeps a plant in the guard room.",
	"Swapped shifts with someone who is now dead.",
	"Thinks the dungeon was better before the refurb.",
	"Is saving up for a smaller dungeon.",
]

## Real commit messages from the original terminal game. They age well.
const EPITAPHS: Array[String] = [
	"The reset was kinda worth it...",
	"I dont even know anymore",
	"fixed some errors and logic but not all",
	"final commit.",
	";(",
	"Almost completely merged onto main",
	"Simplified some shit. Remove unused variables.",
	"Nikolhs came in clutch for the pathfinding.",
]

## Who made the first one, and what they wrote while making it.
const AUTHORS: Array[String] = ["Anestis Archontopoulos", "Nikolas Potaris"]
const HISTORY: Array[Array] = [
	["8 April 2025, 23:50", "\"Initial commit\""],
	["9 April, 00:50", "\"i hate\""],
	["9 April, 00:59", "\"ngingingigngi\""],
	["9 April, 01:08", "\"Pathfinding needs redo\""],
	["1 May, 17:03", "\"The great Remake of 1st of May\""],
	["5 May", "\"I dont even know anymore\""],
	["6 May", "\"The reset was kinda worth it...\""],
	["7 May", "\"Nikolhs came in clutch for the pathfinding.\""],
	["11 May, 22:55", "\";(\""],
	["11 May, 23:09", "\"final commit.\""],
]

const CHEATS: Dictionary[StringName, String] = {
	&"spawn": "Reinforcements",
	&"undie": "Only resting",
	&"loaded": "Loaded dice",
	&"trapdoor": "Surprise trap",
	&"shuffle": "Creative seating",
	&"rule": "House rule",
	&"lava": "The floor is lava",
	&"promote": "Promotion",
	&"tax": "Dungeon tax",
	&"snack": "Snack break",
}

const RULES: Dictionary[StringName, String] = {
	&"no_diagonals": "Diagonals are cancelled",
	&"sticky": "Sticky floor: heroes move half as far",
	&"no_magic": "No special moves this round",
	&"soft_shields": "Heroes roll 1 fewer defence die",
	&"friday": "Casual Friday: monsters roll 1 extra die",
	&"chairs": "Musical chairs: heroes who end the turn where they started take 1 damage",
	&"dry": "Dry January: no potions this round",
}

const LINES: Dictionary[StringName, Array] = {
	&"title": [
		"Oh good. Customers.",
		"I prepared this dungeon for weeks. You'll ruin it in minutes.",
		"Four chairs. Four snacks. No chance.",
		"Rules question? The answer is no.",
		"Sit. Not there. That's Gary's chair.",
		"Shoes off. This table is older than you.",
		"I've read the whole rulebook. It's mostly me.",
		"You may touch the dice. You may not lick the dice. Again.",
	],
	&"title_loser": [
		"Back for more? I kept your seat warm. And your loot.",
		"I told the skeletons about last time. They laughed for an hour.",
		"I framed your character sheet. The red stains really make it.",
		"Same plan as last time? Great plan. Loved it.",
	],
	&"title_winner": [
		"You won ONCE. I've rebalanced since.",
		"Ah. The champion. I moved all the traps.",
		"I've been practising. Alone. In the dark. For you.",
	],
	&"title_kevin": [
		"Is that Kevin? Kevin, your shift started at nine.",
	],
	&"continue": [
		"Back again? I remember everything. I took notes.",
		"I left it exactly as it was. Except the parts I changed.",
		"You left mid-dungeon. Gary has been holding that pose for hours.",
	],
	&"new_run": [
		"New party, new graves. Let's begin.",
		"Pick up your dice. Put down your hopes.",
		"Interesting line-up. Is it a joke? It's fine if it's a joke.",
	],
	&"daily": [
		"Everyone gets the same dungeon today. Everyone gets the same regrets.",
	],
	&"biome_cellar": [
		"The cellar. Damp, cheap, and it keeps the goblins fresh.",
		"I started you off easy. The barrels hardly ever explode.",
		"Mind the holes in the floor. Or don't. They're free.",
	],
	&"biome_sewer": [
		"The sewers. Yes, that is what you think it is.",
		"Wet socks for the rest of the evening. You're welcome.",
		"Everything down here is slippery and nothing down here is soap.",
	],
	&"biome_crypt": [
		"Welcome to the crypt. Please keep your voices down, some of them are only light sleepers.",
		"Everyone here was a hero once. Read the plaques.",
		"I love what they've done with the dead.",
	],
	&"biome_forge": [
		"The forge. If something glows, don't sit on it.",
		"Lava. Real lava. I spent the whole budget on this one.",
		"It's a dry heat.",
	],
	&"biome_library": [
		"The library. Silence, please, except for the screaming.",
		"Every book here is about how you lose. Some have pictures.",
		"The imps do the filing. That's why everything is on fire.",
	],
	&"biome_paper": [
		"This is graph paper. I drew this one in the car.",
		"Ignore the pencil marks. Those are secret. STOP reading the pencil marks.",
	],
	&"twist_crowded": ["I double-booked this floor. Everybody squeeze in."],
	&"twist_dark": ["The bulb went. I'm not getting the ladder."],
	&"twist_kegs": ["I'm storing some barrels for a friend. No open flames. Wizard, I'm looking at you."],
	&"twist_elites": ["It's the management retreat. Trust falls, name badges, murder."],
	&"twist_traps": ["Health and safety came by. I trapped the whole floor out of spite."],
	&"twist_mimics": ["Chests! Loads of chests! All completely normal. Go on."],
	&"twist_flood": ["A pipe burst. Technically it's a water feature now."],
	&"twist_rush": ["I've got somewhere to be at nine, so everybody runs."],
	&"twist_mopped": ["Careful, I just mopped. That's not a kindness, that's a hazard."],
	&"twist_payday": ["It's payday, so nobody's carrying cash. It's all in the chests. The LOCKED chests."],
	&"twist_skeleton_crew": ["We're short-staffed today. The ones who came in are very keen."],
	&"twist_calm": ["Do this one without me, I'm on the phone. Hi, Mum. No, Mum. They're losing."],
	&"twist_watching": ["I'm going to stand right behind you for this one."],
	&"floor_deep": [
		"This floor isn't in the box. I'm making it up as you walk.",
		"You were supposed to go home after the last one.",
	],
	&"boss_ogre": [
		"This is Gary. Gary is having a bad week. Say hi, Gary.",
		"Gary's office. He doesn't take meetings. He ends them.",
	],
	&"boss_slime_queen": [
		"Doris runs the canteen. Doris IS the canteen.",
		"Gary's on leave, so you get Doris. Bring a towel.",
	],
	&"boss_lich": [
		"This is Nigel, from IT. Please describe your problem slowly, while he kills you.",
		"Brenda's in a meeting. Nigel will see you now. Don't touch his servers.",
	],
	&"boss_dragon": [
		"Brenda runs accounting. She has seen your expenses.",
		"You wanted a dragon. Everyone wants a dragon. Nobody ever budgets for the dragon.",
	],
	&"boss_zargon": [
		"Fine. FINE. I'll play him myself.",
		"You weren't supposed to get this far. I haven't painted this side of the board.",
	],
	&"ogre_half": ["The tie is off. You did this."],
	&"slime_queen_half": ["Now look. There's Doris all over the ceiling."],
	&"lich_half": ["He's resetting your passwords. It needs a capital letter, a number and your soul."],
	&"reboot": ["He turned himself off and on again. It always works!", "HA. He keeps backups."],
	&"unplug": ["That was the good server! That had my SAVES on it!", "You can't just unplug things!"],
	&"meeting": ["{name}? In a meeting? NOW?", "I didn't approve that meeting."],
	&"authors": [
		"Those two? They built this place in a month. It shows.",
		"They wrote me, you know. In C. I was one letter.",
		"Ask them about pointers. Go on. Watch them cry.",
	],
	&"gift": [
		"Take something. It won't help. It's just polite.",
		"One each. No, one between you.",
	],
	&"grudge": [
		"Oh, it's you. I kept notes.",
		"This time it's personal. It was personal last time, but now it's in writing.",
	],
	&"challenge": [
		"A friend sent you? You have one of those?",
		"Somebody thinks you can't beat their score. I agree with them.",
	],
	&"dragon_half": ["She's switched to the red pen. Oh no."],
	&"zargon_half": ["No. No no no. New table. NEW TABLE!"],
	&"reveal": [
		"Roll initiative. Actually don't, I decided already.",
		"Behind this door: consequences.",
		"They were on their lunch break, you animals.",
		"Ah, you found the ones with teeth.",
		"Everybody look alive! Skeletons, do your best.",
		"You knocked. That was your mistake.",
		"I named all of these. Remember that when you start swinging.",
		"Did nobody teach you to listen at the door first?",
		"Surprise! To them, mostly. But they'll recover.",
		"Places, everyone! You, growl. You, growl louder.",
		"This room took me a whole weekend.",
	],
	&"reveal_elite": [
		"That one has a title. Mind your manners.",
		"Careful with that one. I used the good paint.",
		"Employee of the month, right there. Every month.",
	],
	&"reveal_empty": [
		"Nothing in here. I ran out of miniatures.",
		"An empty room. Very atmospheric. You're welcome.",
		"This room is about loss. Mostly mine. I lost the box.",
	],
	&"hero_miss": [
		"Was that an attack or were you waving?",
		"You hit the air. The air is fine.",
		"Write that one in your diary.",
		"So close. To embarrassing.",
		"The dice love me. We had dinner.",
		"I've seen furniture with better aim.",
		"Swing and a miss! I never get tired of saying it.",
		"Technically that was a dance.",
		"Bold strategy, missing.",
		"Do you want a smaller sword? A larger monster?",
		"I'm not laughing. This is how I breathe.",
		"The wall felt that. Emotionally.",
		"Did you mean to do that? Say yes. It's sadder.",
		"Somewhere, a trainer is crying.",
	],
	&"hero_big": [
		"Let me see that die.",
		"That die was cocked. Roll again. No? Fine.",
		"Beginner's luck. Every floor. For hours.",
		"Did you bring your own dice?",
		"I was going to let you have that one.",
		"Ow. I felt that, and I'm behind a screen.",
		"Nobody rolls like that. NOBODY rolls like that.",
	],
	&"kill": [
		"{name} had a family. I was going to write one.",
		"Do you know how long it takes to paint a {kind}?",
		"{name}! Not {name}! Who was {name} again?",
		"I'll have to update the rota.",
		"That's coming out of your loot.",
		"Rest in pieces, {name}.",
		"Fine. {name} was overpowered anyway.",
		"{name} was going to have an arc.",
		"{name} had a holiday booked.",
		"That was my second favourite {kind}.",
		"Somebody tell {name}'s plant.",
		"You're the reason I can't keep staff.",
	],
	&"multi_kill": [
		"That is not what that ability is for!",
		"I need a minute. And more miniatures.",
		"Okay, that one was cool. I hate it.",
		"ONE at a time! They were QUEUEING!",
	],
	&"fall": [
		"{name}! I hadn't finished the bottom of that hole!",
		"You can't just PUSH people. Is that in the rules? Oh. It is in the rules.",
		"I'm going to hear {name} falling all evening.",
		"There goes {name}. And the paint job. And the base.",
	],
	&"clock_out": [
		"{name}? Where are you going? Sit DOWN, {name}.",
		"They can't just leave! Can they just leave?",
		"{name} has never once been on time and NOW watches the clock.",
	],
	&"heckle": [
		"Don't talk to my staff like that.",
		"That was uncalled for. Funny, but uncalled for.",
		"I wrote that joke. I want royalties.",
	],
	&"hero_hurt": [
		"That looked like it hurt. Good.",
		"Put some leaves on it.",
		"Tick, tick. That's your health bar.",
		"Ooh. Right in the backstory.",
		"Your armour is decorative, I take it?",
		"Would you like to file a complaint? I have a pit for those.",
		"Walk it off. While you can walk.",
		"That's one for the monsters. I'm keeping score. In pen.",
	],
	&"hero_block": [
		"Shields. How original.",
		"Oh, NOW you can roll.",
		"I'll allow it.",
		"You blocked? With THAT?",
	],
	&"hero_down": [
		"And that's why you read the rules.",
		"The {name} has left the group.",
		"Somebody clear that miniature off my table.",
		"Don't cry on the board. It's cardboard.",
		"One down. I'd say take your time, but, well.",
	],
	&"trap": [
		"Page 14 clearly mentions spikes.",
		"Trap! I put it there myself. By hand. For you.",
		"The floor has concerns about you.",
		"I heard that click from up here.",
	],
	&"trap_found": [
		"Hey! Those were expensive.",
		"Dwarves. No sense of wonder.",
	],
	&"secret": [
		"That wall was load-bearing! And secret!",
		"You weren't meant to find that room. I haven't tidied it.",
		"How did you... who told you about that?",
	],
	&"search_nothing": [
		"You found dust. It's vintage.",
		"Nothing. But you looked very thorough.",
		"You found a coupon. It expired.",
		"One button, two crumbs, no treasure.",
	],
	&"mimic": [
		"HA! It was a mimic! I've been waiting for this ALL DAY.",
		"Did you really think I'd leave a chest there for free?",
		"It's not a chest. It has never been a chest. Look at its little teeth!",
	],
	&"friendly_fire": [
		"You're doing my job for me.",
		"Friendly fire! My favourite kind.",
		"With friends like that, I can take the evening off.",
		"I'm not even playing right now. That was all you.",
	],
	&"keg": [
		"WHO puts explosives next to the... oh. Me.",
		"I was saving that barrel for a special occasion.",
		"That's why we can't have nice barrels.",
	],
	&"seal": [
		"That seal was holding something shut! I forget what!",
		"Those were hand-carved. By someone else, but still.",
	],
	&"heist": [
		"PUT THAT DOWN. That's a prize for being ME.",
		"Thief! THIEF! Everyone wake up, they've got the idol!",
	],
	&"cheat_spawn": [
		"Look who's back from the bathroom!",
		"Oh, did I not mention there was another one?",
		"I miscounted. There was one more. There's always one more.",
	],
	&"cheat_undie": [
		"{name} was only resting.",
		"Actually, {name} had one more health. I checked.",
		"Get up, {name}. You're not paid to lie there.",
	],
	&"cheat_loaded": [
		"I'm switching to my special dice. No reason.",
		"These dice? They were a gift. From me.",
	],
	&"cheat_trapdoor": [
		"There was always a trap there. Always. Look at my map. Don't look at my map.",
		"You didn't see the trap? It was behind the other trap.",
	],
	&"cheat_shuffle": [
		"You were actually standing over there. I remember it clearly.",
		"Oops, I nudged the table. Everyone's somewhere else now.",
	],
	&"cheat_rule": [
		"New house rule! Just made it up. It's very old.",
		"Per the errata, which I have here, and which you can't see:",
		"Section 9, paragraph me:",
	],
	&"cheat_lava": [
		"The floor is lava! I called it! You all heard me call it!",
	],
	&"cheat_promote": [
		"{name} has just been promoted. Congratulations, {name}. Kill them.",
		"I'm giving {name} a hat and a pay rise. Mostly the hat.",
	],
	&"cheat_tax": [
		"Dungeon tax. It's new. It's also overdue.",
		"There's a cover charge. Didn't you see the sign? I'll make a sign.",
	],
	&"cheat_snack": [
		"Snack break! Not for you.",
	],
	&"objected": [
		"Ugh. FINE. Put the rulebook down.",
		"You weren't supposed to notice that.",
		"It was a joke. I was joking. Ha.",
		"Snitch.",
		"Nobody likes a rules lawyer.",
		"I'm writing your name down.",
	],
	&"objected_often": [
		"Do you do this at restaurants too?",
		"That's {count} objections. I'm counting. In pen.",
	],
	&"reroll": [
		"Oh sure, just roll until you like it.",
		"Fate? In MY dungeon?",
		"We're doing rerolls now? Interesting. Noted.",
	],
	&"stairs": [
		"The stairs are open. Leave before I lock them again.",
		"Alright, that's the floor. Don't let the portcullis hit you.",
		"Go on. The next one's worse.",
	],
	&"idle": [
		"Take your time. I'm immortal.",
		"It's your turn. It has been your turn.",
		"Should I put the kettle on?",
		"The skeletons are getting bored, and they have no brains.",
		"I can see you hovering.",
		"Is this a tactic? Is the tactic boredom?",
	],
	&"locked": [
		"Locked. Finish your chores first.",
	],
	&"my_command": [
		"That's MY command. Hands off.",
		"M is for Me. Put it back.",
		"Who gave you the admin password?",
	],
	&"end_early": [
		"Skipping the turn? I respect the confidence.",
	],
	&"win": [
		"I wasn't even trying. I let you win. It was a story decision.",
		"Best of three?",
	],
	&"lose": [
		"Good game! For me. Same time next week?",
		"And the dungeon wins. The dungeon being me.",
		"Pack up your dice. Leave the snacks.",
		"Don't feel bad. Feel worse. Then come back.",
	],
	&"shop": [
		"No refunds. No exchanges. No eye contact.",
		"Everything here was dropped by the last party.",
		"Healing costs extra. It's called a business model.",
		"You break it, it was already broken.",
		"The coffee is free. The cup is nine gold.",
	],
	&"shop_poor": [
		"You can look. Looking is two gold.",
	],
	&"shop_rich": [
		"Ooh, listen to that purse. Come in, come in, my favourite customers.",
	],
	&"route": [
		"Three doors. I'd pick the other one.",
		"Choose carefully. I've already prepared for whichever.",
	],
	&"revive": [
		"Resurrection fee. I don't make the rules. I do, actually.",
	],
}

## Things heroes say. Shown over their heads, never by all of them at once.
const BARKS: Dictionary[StringName, Dictionary] = {
	&"kill": {
		&"barbarian": ["NEXT!", "It was him or me. It was him.", "I didn't even use the loud voice."],
		&"dwarf": ["Timber.", "Shorter than me now.", "Put it on my tab."],
		&"elf": ["Obviously.", "I was aiming for the other eye.", "Do keep up."],
		&"wizard": ["Science!", "I read about this!", "Oh, it works on people too."],
		&"rogue": ["You didn't see me.", "Checked the pockets too.", "Nothing personal. Something financial."],
		&"bard": ["That one's going in the chorus.", "Thank you, you've been a lovely crowd.", "Big finish!"],
		&"kevin": ["Sorry, Doug!", "I sat next to that guy.", "Does this count as notice?"],
	},
	&"hurt": {
		&"barbarian": ["Tickles.", "My good arm!", "Again. Harder."],
		&"dwarf": ["Mind the beard!", "I've had worse from my aunt.", "That's coming off your tip."],
		&"elf": ["The HAIR.", "How dare it.", "This tunic was new."],
		&"wizard": ["That's my writing hand!", "I bruise like a peach!", "Ow. Ow. Noted. Ow."],
		&"rogue": ["Rude.", "Who was watching my back?", "I need that kidney."],
		&"bard": ["Not the face!", "Everyone's a critic.", "Mind the lute!"],
		&"kevin": ["I work here!", "I'm telling HR.", "Not in the badge!"],
	},
	&"low": {
		&"barbarian": ["Is it... supposed to be on the outside?"],
		&"dwarf": ["Tell the ale I loved it."],
		&"elf": ["If I die, I die elegantly."],
		&"wizard": ["Someone else have a plan. Please."],
		&"rogue": ["I'd like to leave now."],
		&"bard": ["This might be the slow one."],
		&"kevin": ["I don't even get sick pay."],
	},
	&"miss": {
		&"barbarian": ["It moved!"],
		&"dwarf": ["Warm-up swing."],
		&"elf": ["There was wind."],
		&"wizard": ["Wrong page."],
		&"rogue": ["Meant to do that."],
		&"bard": ["That was the rehearsal."],
		&"kevin": ["In my defence, I'm in accounts."],
	},
	&"loot": {
		&"barbarian": ["Shiny."],
		&"dwarf": ["Mine. I mean ours. I mean mine."],
		&"elf": ["Tasteful. For a dungeon."],
		&"wizard": ["Ooh, is it cursed?"],
		&"rogue": ["Finders."],
		&"bard": ["I'd like to thank the academy."],
		&"kevin": ["That's from lost property."],
	},
	&"friendly": {
		&"barbarian": ["That was ME!"],
		&"dwarf": ["Oi!"],
		&"elf": ["We've talked about this."],
		&"wizard": ["I said duck. I thought I said duck."],
		&"rogue": ["Same team!"],
		&"bard": ["Watch the solo!"],
		&"kevin": ["I JUST joined you people!"],
	},
	&"kevin_kill": {
		&"kevin": ["I'll water your plant!", "I never liked that one, actually.", "We had the same lunch hour!"],
	},
}

const REASONS: Dictionary[StringName, String] = {
	&"attack": "Hit by {who}",
	&"trap": "Stepped on the obvious spikes",
	&"blast": "Stood too close to an explosion",
	&"slam": "Did not move out of the red",
	&"friendly": "Killed by teamwork",
	&"brew": "Drank the suspicious brew",
	&"fire": "Stood in a fire",
	&"shove": "Met a wall at speed",
	&"fell": "Fell in the hole",
	&"event": "Said yes to the wrong thing",
	&"prickly": "Hugged a prickly monster",
	&"chairs": "Lost at musical chairs",
	&"shock": "Zapped in the bath",
	&"bored": "Bored to death, literally",
	&"clock": "Ran out of time",
}

static var _recent: Array[String] = []


## A line on this topic that hasn't come up lately.
static func line(topic: StringName, run: Run = null) -> String:
	if run:
		if topic == &"objected" and run.objections >= 4 and randf() < 0.4:
			topic = &"objected_often"
		elif topic.begins_with("biome_") and run.depth > Defs.LAST_FLOOR:
			topic = &"floor_deep"
	var lines: Array = LINES[topic]
	var fresh := lines.filter(func(l: String) -> bool: return l not in _recent)
	var text: String = (fresh if not fresh.is_empty() else lines).pick_random()
	_recent.append(text)
	if _recent.size() > 60:
		_recent.pop_front()
	return text.replace("{count}", str(run.objections)) if run else text


## The opening line on the title screen, depending on how it went before.
static func greeting() -> String:
	var last := Profile.runs()
	if Profile.unlocked(&"kevin") and randf() < 0.2:
		return line(&"title_kevin")
	if Profile.wins() > 0 and randf() < 0.6:
		return line(&"title_winner")
	if not last.is_empty() and randf() < 0.6:
		return line(&"title_loser")
	return line(&"title")


static func bark(topic: StringName, hero: StringName) -> String:
	var lines: Array = BARKS[topic].get(hero, [])
	return lines.pick_random() if not lines.is_empty() else ""
