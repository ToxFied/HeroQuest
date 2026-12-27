class_name HelpPanel
extends Overlay

const RULES: Array[Array] = [
	[&"move", "Each turn every hero can move and take one action, in any order. Outside fights you walk freely."],
	[&"attack", "Roll attack dice. Each skull is a hit."],
	[&"defence", "Heroes block a hit with a white shield. Monsters need a black one, and there are fewer of those."],
	[&"shove", "Shove a monster one square. Into a wall it takes 1 damage. Into lava, a pit or a trap it takes a lot more."],
	[&"skull", "Red squares get hit on Zargon's next turn. Get off them, or shove someone else onto them."],
	[&"key", "Every floor has a goal, shown at the top left. Meet it and the stairs open."],
	[&"fate", "Fate re-rolls bad dice. It also stops Zargon cheating when you press Object. You get 1 a floor, and 1 for any roll of 3 skulls or more with no misses."],
	[&"search", "Search a cleared room for loot, traps and secret walls."],
	[&"relic", "Relics help the whole party until the run ends. The door you pick at camp decides your next reward."],
]
const FINGERS: Array[Array] = [
	["Tap", "Walk, open a door, pick a hero"],
	["Tap twice", "Attack, aim, open a chest, and any move in a fight. The first tap shows what will happen"],
	["Hold", "Look at something without touching it"],
	["Drag, pinch", "Move and zoom the camera"],
	["Tap a move", "Aim it. Tap it again to put it away, or to use one that needs no aiming"],
	["Danger", "Show what monsters can reach"],
	["Back", "The menu, or cancel"],
]
const KEYS: Array[Array] = [
	[[&"ability_1", &"ability_2", &"ability_3"], "Special moves"],
	[[&"shove"], "Shove"],
	[[&"search"], "Search"],
	[[&"undo"], "Take back a move"],
	[[&"danger"], "Hold to see what monsters can reach"],
	[[&"gear"], "Gear"],
	[[&"hero_1", &"hero_2", &"hero_3", &"hero_4", &"next_hero"], "Change hero"],
	[[&"end_turn"], "End turn, or hurry animations"],
	[[&"follow"], "Party follows on or off"],
	[[&"command"], "Type a command, like B>L3U2 or D>A*E2"],
]


func _ready() -> void:
	body.add_theme_constant_override("separation", 20)
	body.add_child(Ui.label("How to play", 86, Ui.WHITE, true))
	var page := Ui.row(70)
	body.add_child(page)
	var rules := Ui.column(12)
	page.add_child(rules)
	for r in RULES:
		var line := Ui.row(18)
		line.custom_minimum_size.y = 52
		var icon := Ui.picture(r[0], 2.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(icon)
		var words := Ui.wrapped(r[1], 720, 22)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(words)
		rules.add_child(line)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 14)
	page.add_child(grid)
	if Touch.on:
		for f in FINGERS:
			_row(grid, f[0], f[1])
		_finish()
		return
	_row(grid, "Left click", "Walk, attack, open, pick a hero")
	_row(grid, "Right click", "Cancel")
	for k in KEYS:
		var names: Array[String] = []
		for id: StringName in k[0]:
			names.append(Settings.key_name(id))
		_row(grid, " ".join(names), k[1])
	_row(grid, "Arrows, wheel", "Move and zoom the camera")
	_row(grid, "Esc", "Menu")
	_finish()


func _finish() -> void:
	var done := Ui.button("Done", close, 40)
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(Ui.flush(done))


func _row(grid: GridContainer, keys: String, what: String) -> void:
	grid.add_child(Ui.label(keys, 27, Ui.GOLD))
	var words := Ui.wrapped(what, 340, 22)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(words)
