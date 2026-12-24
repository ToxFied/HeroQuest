extends Node
## Drives the real screens with mouse and keyboard events. Runs headless.
## Pick a part with --part=resume, win, typed, menus, moves or extras.

var main: Node
var failures := 0
var checks := 0
var _deadline := 0


func _ready() -> void:
	var part := "resume"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	Engine.time_scale = 10.0
	get_window().size = Vector2i(1600, 900)
	_deadline = Time.get_ticks_msec() + 45000
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await settled()
	match part:
		"resume": await quit_and_resume()
		"win": await win_and_keep_going()
		"typed": await typed_commands()
		"menus": await menus()
		"moves": await moves()
		"extras": await extras()
	print("ui %s: %d checks, %d failures" % [part, checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() > _deadline:
		print("FAILED: timed out")
		get_tree().quit(1)


func quit_and_resume() -> void:
	await press("New game")
	await settled()
	await press("Medium")
	await press("Enter")
	await settled()
	check(main._screen is CampScreen and find(PickCard).size() == 3, "three gifts before the first floor")
	main.title()
	await settled()
	await press("Continue")
	await settled()
	check(main._screen is CampScreen, "a run without its gift comes back to the gifts")
	await take_gift()
	var s: DungeonScreen = main._screen
	await idle(s)
	var start := places(s)
	var door := s.dungeon.board.rooms.filter(func(r: Board.Room) -> bool: return r.revealed)[0].doors[0] as Vector2i
	await click_cell(s, door)
	await idle(s)
	check(s.dungeon.board.tile(door) == Board.Tile.OPEN_DOOR, "clicking a door opens it")
	await key(KEY_ESCAPE)
	check(find(PauseMenu).size() == 1, "Esc opens the menu")
	await key(KEY_ESCAPE)
	check(find(PauseMenu).is_empty(), "Esc closes the menu")
	# Leave while something is still animating.
	s.end_turn()
	await key(KEY_ESCAPE)
	await press("Quit to title")
	await settled()
	await get_tree().create_timer(3.0).timeout
	check(main._screen is TitleScreen, "back at the title")
	var before: int = main.run.seed_value
	await press("Continue")
	await settled()
	check(main._screen is DungeonScreen and main.run.seed_value == before, "Continue resumes the run")
	check(places(main._screen) == start, "the floor is laid out the same")
	await key(KEY_ESCAPE)
	await press("Give up")
	await press("Give up for real")
	await settled()
	check(main._screen is EndScreen and not Run.has_save(), "giving up ends the run")


func win_and_keep_going() -> void:
	main.run = Run.start(Defs.HERO_ORDER.slice(0, 4), 1, 5)
	main.run.depth = Defs.LAST_FLOOR
	main.run.route = Places.routes(Defs.LAST_FLOOR, main.run.rng_for("routes"))[0]
	main.floor_start()
	await settled()
	await idle(main._screen)
	main._screen._over = true
	main._screen.finished.emit(Dungeon.Result.CLEARED)
	await settled()
	check(main._screen is EndScreen and main.run.won, "beating the last floor wins")
	check(Profile.wins() == 1, "the win is remembered")
	await press("Keep going down")
	await settled()
	await take_cards()
	check(main.run.relics.size() == 1, "a boss leaves a relic")
	check(find(ShopRow).size() >= 6 and find(PickCard).is_empty(), "cards first, then the shop")
	var gold: int = main.run.gold
	for r: ShopRow in find(ShopRow):
		if r.affordable:
			await click(r.get_global_rect().get_center())
			break
	check(main.run.gold < gold, "buying costs gold")
	main.title()
	await settled()
	await press("Continue")
	await settled()
	check(main._screen is CampScreen and main.run.depth == Defs.LAST_FLOOR, "a save at camp comes back to camp")
	await take_cards()
	await press("Leave the shop")
	check(find(RouteCard).size() == 3, "three doors to pick from")
	var card := find(RouteCard)[1] as RouteCard
	var place := card.route.biome
	await key(KEY_2)
	await get_tree().create_timer(0.5).timeout
	await settled()
	check(main._screen is DungeonScreen and main.run.depth == Defs.LAST_FLOOR + 1, "the dungeon continues past the last floor")
	check(main.run.biome == place, "the door leads where it said")
	main._end("Test")
	await settled()
	check(Profile.runs().filter(func(r: Dictionary) -> bool: return r["seed"] == "5" and r["won"]).size() == 1, "one run takes one line in the table")
	await press("Same party again")
	await settled()
	await take_gift()
	check(main._screen is DungeonScreen and main.run.depth == 1 and main.run.heroes.size() == 4, "the same party goes again")


## Every panel opens, every tab fills, every setting survives a restart.
func menus() -> void:
	await press("Settings")
	for tab in SettingsPanel.TABS:
		await press(tab)
	await press("Controls")
	await press("R")
	await key(KEY_T)
	check(Settings.key(&"shove") == KEY_T, "a key can be changed")
	await press("T")
	await key(KEY_Q)
	check(Settings.key(&"shove") == KEY_Q and Settings.key(&"ability_1") == KEY_T, "two actions swap keys instead of sharing one")
	await press("Reset this tab")
	check(Settings.key(&"shove") == KEY_R and Settings.key(&"ability_1") == KEY_Q, "keys go back to normal")
	await press("Accessibility")
	await press("Huge")
	await press("Done")
	var file := ConfigFile.new()
	file.load(Settings.PATH)
	check(file.get_value("access", "text_size") == 3, "settings are saved")
	Settings.reset("access")
	await press("Collection")
	for tab in Collection.TABS:
		await press(tab)
	await press("Done")
	await press("How to play")
	await key(KEY_ESCAPE)
	check(find(Overlay).is_empty(), "every panel closes")
	await press("Daily dungeon")
	await settled()
	await take_gift()
	check(main._screen is DungeonScreen and main.run.daily != "", "the daily dungeon starts")
	main.title()
	await settled()
	await press("New game")
	check(find(ConfirmBox).size() == 1, "a new game asks before dropping a saved run")
	await press("Keep it")
	check(Run.has_save() and find(ConfirmBox).is_empty(), "keeping it keeps it")


## Second kits, a friend's code, the 2025 game and the credits.
func extras() -> void:
	var earned: Dictionary = Profile._load()["hero_kills"]
	await press("New game")
	await settled()
	check(find(Button).all(func(b: Button) -> bool: return b.text != "Bouncer"), "a kit stays shut until it is earned")
	earned["barbarian"] = Defs.KIT_KILLS
	Profile.mark_seen("wins")
	main.title()
	await settled()
	await press("New game")
	await settled()
	await press("Bouncer")
	await press("+")
	await press("Impossible")
	await press("Enter")
	await settled()
	var run: Run = main.run
	check(run.heroes[0].second and run.heroes[0].title == "Bouncer", "the kit goes into the dungeon")
	check(run.grudge == 1 and run.difficulty == 3, "so does the Grudge")
	run.gold = 777
	var code := Challenge.of(run)
	main.title()
	await settled()
	await press("New game")
	await press("Start over")
	await settled()
	var party: PartyScreen = main._screen
	party._read_code("can you beat this? " + code)
	await get_tree().process_frame
	check(find(ChallengeBox).size() == 1, "a pasted code opens the challenge")
	await press("Accept")
	await settled()
	check(main.run != run and main.run.target == run.score() and main.run.seed_value == run.seed_value, "the challenge has the same dungeon and a score to beat")
	check(main.run.heroes[0].second and main.run.grudge == 1, "and the same party")
	await take_gift()
	await get_tree().process_frame
	main._end("Test")
	await settled()
	check(find(Label).any(func(l: Label) -> bool: return "short of the score you were sent" in l.text), "losing to a friend is pointed out")
	await press("Title")
	await settled()

	await press("The original")
	var old: OldGame = find(OldGame)[0]
	for line: String in ["1", "nope", "1", "BX", "all"]:
		await answer(old, line)
	var board := func() -> String: return "\n".join(old._lines.map(func(l: Array) -> String: return "".join(l.map(func(p: Array) -> String: return p[0]))))
	await answer(old, "h")
	check("HEROQUEST COMMANDS" in board.call(), "H shows the commands")
	await answer(old, "")
	await answer(old, "x")
	check("Zargon played: " in board.call() and "Run: 1 turn(s)" in board.call(), "X hands the turn to Zargon")
	for y in 9:
		for x in 15:
			if "Level 1 " in board.call() and "Monsters: 0" not in board.call():
				var row: Array = old._lines.filter(func(l: Array) -> bool: return str(l[0][0]).begins_with("%d |" % (y + 1)))[0]
				if str(row[x + 1][0]).strip_edges().is_valid_int():
					await answer(old, "m>%s%d" % [Original.column(x), y + 1])
	check("Welcome to dungeon level 2" in board.call(), "clearing the board goes down a level")
	check(Profile.total(&"original_levels") == 0, "wishing monsters away earns nothing")
	await key(KEY_ESCAPE)
	check(find(OldGame).is_empty(), "Esc leaves the original")
	await press("From the 2025 original")
	var roll: Credits = find(Credits)[0]
	await get_tree().process_frame
	roll._move(99999)
	check(Profile.has_feat(&"credits"), "reading the credits to the end is noticed")
	await press("Done")
	check(find(Overlay).is_empty() and not get_viewport().disable_3d, "the table is back")


## Undo, shove and a talking piece of furniture, all through the real screen.
func moves() -> void:
	main.run = Run.start([&"barbarian", &"elf"] as Array[StringName], 1, 3)
	main.floor_start()
	await settled()
	var s: DungeonScreen = main._screen
	await idle(s)
	var b := s.selected
	var board := s.dungeon.board
	var room: Board.Room = board.rooms.filter(func(r: Board.Room) -> bool: return r.revealed)[0]
	var spot := Vector2i(-1, -1)
	for y in range(room.rect.position.y, room.rect.end.y):
		for x in range(room.rect.position.x + 1, room.rect.end.x - 2):
			var c := Vector2i(x, y)
			if board.is_free(c) and board.is_free(c + Vector2i.LEFT) and board.is_free(c + Vector2i.RIGHT) and board.is_free(c + Vector2i.RIGHT * 2):
				spot = c
	await s.dungeon.teleport(b, spot + Vector2i.LEFT)
	await type(s, "M>" + Board.label(spot))
	var monster: Unit = board.units[spot]
	await key(KEY_R)
	check(s.armed == &"shove", "the shove key aims a shove")
	await click_cell(s, spot)
	await idle(s)
	check(not monster.alive or monster.pos == spot + Vector2i.RIGHT * 2, "the barbarian shoves two squares")
	check(b.acted, "a shove uses the action")
	if s.dungeon.in_combat and b.move_left > 0:
		var from := b.pos
		await s.dungeon.move_hero(b, spot)
		await key(KEY_Z)
		await idle(s)
		check(b.pos == from, "a move can be taken back")
	for id: StringName in [&"vending", &"contract"]:
		var gold: int = main.run.gold
		main.run.gold = 100
		var got := [-1]
		var answer := func() -> void: got[0] = await s.choose(id, b)
		answer.call()
		await get_tree().process_frame
		check(find(EventBox).size() == 1, "an encounter opens")
		await key(KEY_3)
		await get_tree().process_frame
		check(got[0] == 2 and find(EventBox).is_empty(), "a number key answers it")
		main.run.gold = gold


func typed_commands() -> void:
	main.run = Run.start([&"barbarian"] as Array[StringName], 1, 3)
	main.floor_start()
	await settled()
	var s: DungeonScreen = main._screen
	await idle(s)
	var b := s.selected
	var letter := ""
	for k: String in Commands.STEPS:
		if s.dungeon.board.is_free(b.pos + Commands.STEPS[k]):
			letter = k
	var goal: Vector2i = b.pos + Commands.STEPS[letter]
	await type(s, "b>%s1" % letter.to_lower())
	check(b.pos == goal, "a typed move walks")
	for line: String in ["E>U1", "nonsense", "M>ZZ99"]:
		await type(s, line)
	check(b.pos == goal and s.dungeon.result == Dungeon.Result.PLAYING, "bad commands do nothing")
	var spot := Vector2i(-1, -1)
	for y in s.dungeon.board.size.y:
		for x in s.dungeon.board.size.x:
			var c := Vector2i(x, y)
			if s.dungeon.board.is_free(c) and s.dungeon.board.revealed(c) and Board.steps(c, b.pos) > 1:
				spot = c
	await type(s, "M>" + Board.label(spot))
	check(s.dungeon.board.units.has(spot) and s.dungeon.in_combat, "M> makes a monster")
	await type(s, "M>" + Board.label(spot))
	check(not s.dungeon.board.units.has(spot), "M> removes it again")


# --- Hands ---------------------------------------------------------------------------------

func check(good: bool, what: String) -> void:
	checks += 1
	if not good:
		failures += 1
		print("FAILED: ", what)


func settled() -> void:
	for i in 5:
		await get_tree().process_frame
	while main._changing or not is_instance_valid(main._screen):
		await get_tree().process_frame
	await get_tree().process_frame


func idle(s: DungeonScreen) -> void:
	while s.dungeon.busy:
		if s._question:
			await key(KEY_SPACE)
		await get_tree().process_frame


func places(s: DungeonScreen) -> Array:
	return s.dungeon.board.units.keys()


## Picks the first gift and waits for the dungeon.
func take_gift() -> void:
	await key(KEY_1)
	while not is_instance_valid(main._screen) or main._screen is CampScreen:
		await get_tree().process_frame
	await settled()


## Types a line into the old game and waits for it to ask for the next one.
func answer(old: OldGame, line: String) -> void:
	while not old._asking:
		await get_tree().process_frame
	old._typed = line
	await key(KEY_ENTER)
	while not old._asking:
		await get_tree().process_frame


## Takes the first card until the shop opens.
func take_cards() -> void:
	for i in 8:
		if not find(PickCard).is_empty():
			await key(KEY_1)
		await get_tree().create_timer(0.8).timeout
		if not find(ShopRow).is_empty():
			return


func type(s: DungeonScreen, line: String) -> void:
	s.hud.open_console()
	await get_tree().process_frame
	s.hud._console.text_submitted.emit(line)
	await get_tree().process_frame
	await idle(s)


func click(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	get_viewport().push_input(move, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		get_viewport().push_input(e, true)
	await get_tree().process_frame


func click_cell(s: DungeonScreen, c: Vector2i) -> void:
	s.world.rig.jump(World.spot(c))
	await get_tree().process_frame
	await click(s.world.on_screen(c))


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		get_viewport().push_input(e)
	for i in 2:
		await get_tree().process_frame


func find(kind: Variant) -> Array[Node]:
	var out: Array[Node] = []
	var todo: Array[Node] = [main]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if is_instance_of(n, kind):
			out.append(n)
		todo.append_array(n.get_children())
	return out


## Clicks the button with exactly this text, or else the first one that starts with it.
func press(text: String) -> void:
	var buttons := find(Button).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled and b.text.begins_with(text))
	if buttons.is_empty():
		check(false, "there is a button called " + text)
		return
	var exact := buttons.filter(func(b: Button) -> bool: return b.text == text)
	var b: Button = (buttons if exact.is_empty() else exact)[0]
	await click(b.get_global_rect().get_center())
