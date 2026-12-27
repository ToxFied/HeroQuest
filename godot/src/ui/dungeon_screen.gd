class_name DungeonScreen
extends Node
## Plays one floor: turns mouse and keyboard into rules actions and rules events into animation.

signal finished(result: Dungeon.Result)
signal paused
signal help_wanted

class ScreenPresenter extends Presenter:
	var screen: DungeonScreen

	func play(event: StringName, data: Dictionary) -> void:
		if is_instance_valid(screen):
			await screen.show_event(event, data)

	func ask(question: StringName, data: Dictionary) -> bool:
		return await screen.ask(question, data)

	func choose(event: StringName, hero: Unit) -> int:
		return await screen.choose(event, hero)

## Tips, in the order they matter. Each one goes away once used or read.
const HINTS: Dictionary[StringName, String] = {
	&"walk": "Click a square to walk there. Click the door to open it.",
	&"danger": "Red squares get hit on Zargon's turn. Don't be there.",
	&"attack": "Click a monster to attack it. Your hero walks over if needed.",
	&"shove": "Press {shove} to shove that monster. The hole behind it does the rest.",
	&"keg": "Red barrels explode. Hit one when the right people are standing next to it.",
	&"undo": "Changed your mind? Press {undo} to take the move back.",
	&"next": "Pick another hero on the left or press {next_hero}. Everyone gets a move and an action.",
	&"end": "Press {end_turn} to end your turn. Then Zargon plays.",
	&"search": "Press {search} to search this room for loot and traps.",
}
## The same tips for fingers.
const FINGER_HINTS: Dictionary[StringName, String] = {
	&"walk": "Tap a square to walk there, or a door to open it. Drag to look around, pinch to zoom.",
	&"attack": "Tap a monster to see your chances. Tap it again to attack.",
	&"shove": "Shove that monster: tap Shove, then the monster twice. The hole behind it does the rest.",
	&"undo": "Changed your mind? Tap Take back.",
	&"next": "Tap another hero on the left. Everyone gets a move and an action.",
	&"end": "Tap End turn when you're done. Then Zargon plays.",
	&"search": "Tap the magnifying glass to search this room for loot and traps.",
}
const HINT_TIME := 14.0

var dungeon: Dungeon
var world := World.new()
var hud := Hud.new()
var overhead := Overhead.new()
var selected: Unit
var armed: StringName = &""  ## The ability waiting for a target.
var _layer := CanvasLayer.new()
var _hover := Vector2i(-1, -1)
var _hurry := false
var _marks := ""
var _idle := 0.0
var _hint: StringName = &""
var _hint_age := 0.0
var _show_danger := false
var _danger_on := false  ## The button on a phone, which stays down.
var _aimed := Vector2i(-1, -1)  ## The square tapped once. A second tap does it.
var _bark_rest := 0.0
var _dragging := false
var _question := false
var _over := false
var _leaping := false  ## The next teleport is a jump.
var _frozen_from := 0.0  ## The game speed before a hit froze it.


func start(run: Run) -> void:
	var presenter := ScreenPresenter.new()
	presenter.screen = self
	dungeon = Dungeon.new(run, presenter)
	add_child(world)
	world.build(dungeon)
	add_child(_layer)
	overhead.world = world
	_layer.add_child(overhead)
	_layer.add_child(hud)
	hud.setup(dungeon)
	hud.hero_picked.connect(func(h: Unit) -> void: select(h))
	hud.ability_picked.connect(arm)
	hud.potion_picked.connect(drink)
	hud.search_picked.connect(search)
	hud.end_picked.connect(func() -> void: end_turn())
	hud.bag_picked.connect(open_bag)
	hud.command_entered.connect(run_command)
	hud.undo_picked.connect(undo)
	hud.menu_picked.connect(func() -> void: paused.emit())
	hud.danger_picked.connect(func() -> void:
		_danger_on = not _danger_on
		hud.show_danger(_danger_on))
	if Touch.on and Touch.me:
		Touch.me.dragged.connect(func(by: Vector2) -> void:
			if not _over:
				world.rig.grab(by, get_viewport().get_visible_rect().size.y))
		Touch.me.pinched.connect(func(factor: float) -> void: world.rig.zoom = clampf(world.rig.zoom / factor, 8.0, 24.0))
		Touch.me.held.connect(func(at: Vector2) -> void:
			if not dungeon.busy and not _question:
				_aimed = _pick(at))
	select(dungeon.heroes()[0], false)
	world.rig.zoom = 14.0
	world.rig.lowered = 0.045
	world.rig.jump(World.spot(selected.pos))
	world.light_at(World.spot(selected.pos))
	Sound.music(world.look.tune())
	Sound.place(world.look.place)
	await _arrive()
	await dungeon.begin()
	_check_over()


## The whole table first, then down to the party.
func _arrive() -> void:
	if DisplayServer.get_name() == "headless":
		return
	dungeon.busy = true
	_layer.hide()
	var party := World.spot(selected.pos)
	await world.rig.sweep(Vector3(lerpf(dungeon.board.size.x / 2.0, party.x, 0.4), 2.2, 1.0), party, 27.0, 3.2)
	_layer.show()
	dungeon.busy = false


# --- Input -----------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _over or get_tree().paused:
		return
	var button := event as InputEventMouseButton
	if button:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			world.rig.zoom = clampf(world.rig.zoom - 1.0, 8.0, 24.0)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			world.rig.zoom = clampf(world.rig.zoom + 1.0, 8.0, 24.0)
		elif button.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = button.pressed
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			disarm()
		elif button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
			if dungeon.busy:
				_hurry = true
				world.rig.hurry()
			elif Touch.on:
				_idle = 0
				_tap(_pick(button.position))
			else:
				_idle = 0
				click(_pick(button.position))
		return
	var gesture := event as InputEventMagnifyGesture
	if gesture:
		world.rig.zoom = clampf(world.rig.zoom / gesture.factor, 8.0, 24.0)
	var swipe := event as InputEventPanGesture
	if swipe:
		world.rig.zoom = clampf(world.rig.zoom + swipe.delta.y * 0.4, 8.0, 24.0)
	var motion := event as InputEventMouseMotion
	if motion and _dragging:
		world.rig.pan(-motion.relative * world.rig.zoom * 0.0011)
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		_idle = 0
		_key(key)


## A finger can't hover, so anything worth a warning takes two taps: one to look, one to do it.
func _tap(c: Vector2i) -> void:
	hud.forget()
	if c == _aimed or not _careful(c):
		_aimed = Vector2i(-1, -1)
		click(c)
	else:
		_aimed = c
		Sound.play("click", 1.4)


func _careful(c: Vector2i) -> bool:
	if armed != &"":
		return Defs.abilities[armed].target != Defs.Target.NONE and c in dungeon.ability_cells(selected, armed)
	var b := dungeon.board
	if _question or not b.inside(c) or not b.revealed(c):
		return false
	var u: Unit = b.units.get(c)
	if u and (u.is_hero or u.awake):
		return not u.is_hero
	if dungeon.in_combat or dungeon.is_keg(c) or b.fires.has(c) or (b.traps.has(c) and b.traps[c].known):
		return true
	return dungeon.interactable(c) and b.tile(c) != Board.Tile.DOOR


func _pick(mouse: Vector2) -> Vector2i:
	if armed != &"":
		return world.cell_under(mouse, Defs.abilities[armed].target == Defs.Target.CELL)
	return world.cell_under(mouse, false, selected)


func _key(key: InputEventKey) -> void:
	if hud.console_open():
		if key.keycode == KEY_ESCAPE:
			hud.close_console()
		return
	if key.keycode == KEY_ESCAPE:
		if armed != &"":
			disarm()
		else:
			paused.emit()
		return
	if key.is_action(&"help") or key.keycode == KEY_F1:
		help_wanted.emit()
		return
	if _question:
		if key.keycode in [KEY_O, KEY_R, KEY_Y]:
			hud.answered.emit(true)
		elif key.keycode in [KEY_SPACE, KEY_ENTER, KEY_N]:
			hud.answered.emit(false)
		return
	if dungeon.busy:
		if key.is_action(&"end_turn"):
			_hurry = true
			world.rig.hurry()
		return
	if key.is_action(&"command") or key.unicode == "/".unicode_at(0):
		hud.open_console()
		get_viewport().set_input_as_handled()
		return
	for i in Defs.MAX_PARTY:
		if key.is_action("hero_%d" % (i + 1)) and i < dungeon.run.heroes.size() and dungeon.run.heroes[i].alive:
			select(dungeon.run.heroes[i])
	for i in selected.abilities().size():
		if key.is_action("ability_%d" % (i + 1)):
			arm(selected.abilities()[i])
	if key.is_action(&"shove"):
		arm(&"shove")
	elif key.is_action(&"next_hero"):
		next_hero()
	elif key.is_action(&"search"):
		search()
	elif key.is_action(&"gear"):
		open_bag()
	elif key.is_action(&"undo"):
		undo()
	elif key.is_action(&"follow"):
		dungeon.party_follows = not dungeon.party_follows
		hud.log_line("The party %s." % ("moves together" if dungeon.party_follows else "waits while one hero moves"))
	elif key.is_action(&"end_turn") or key.keycode == KEY_ENTER:
		end_turn()


func _process(delta: float) -> void:
	if dungeon == null or _over:
		return
	if not hud.console_open() and not get_tree().paused:
		var d := Input.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
		if d != Vector2.ZERO:
			world.rig.pan(d * delta * world.rig.zoom * 0.8)
	_bark_rest -= delta
	_show_danger = (_danger_on or Input.is_action_pressed(&"danger")) and not hud.console_open()
	hud.selected = selected
	hud.armed = armed
	hud.refresh()
	if Touch.on:
		world.rig.covered = hud.covered()
		if dungeon.busy:
			_aimed = Vector2i(-1, -1)
		_hover = _aimed
	else:
		_hover = _pick(get_viewport().get_mouse_position())
	_mark()
	_describe()
	if not dungeon.busy and dungeon.in_combat:
		_idle += delta
		if _idle > 40:
			_idle = -30
			hud.zargon.say(Lore.line(&"idle", dungeon.run), &"idle")
	_tip(delta)


# --- Tips ------------------------------------------------------------------------------------

func _tip(delta: float) -> void:
	var now: StringName = &""
	if not dungeon.busy and not _question and selected and selected.alive:
		for id: StringName in HINTS:
			if not Profile.seen("hint_" + id) and _hint_fits(id):
				now = id
				break
	if now != _hint:
		_hint = now
		_hint_age = 0.0
	hud.hint("" if now == &"" else _words(FINGER_HINTS.get(now, HINTS[now]) if Touch.on else HINTS[now]))
	if now != &"":
		_hint_age += delta
		if _hint_age > HINT_TIME:
			hint_done(now)


## Swaps {action} for the key it is bound to.
static func _words(text: String) -> String:
	for id: StringName in Settings.ACTIONS:
		text = text.replace("{%s}" % id, Settings.key_name(id))
	return text


func _hint_fits(id: StringName) -> bool:
	var b := dungeon.board
	match id:
		&"walk": return not dungeon.in_combat
		&"search": return not dungeon.in_combat and dungeon.search_block(selected) == "" and b.room_at(selected.pos).kind != &"start"
	if not dungeon.in_combat:
		return false
	match id:
		&"danger": return not dungeon.telegraphs.is_empty()
		&"attack": return not selected.acted
		&"shove": return dungeon.ability_block(selected, &"shove") == "" and dungeon.ability_cells(selected, &"shove").any(func(c: Vector2i) -> bool: return b.is_hole(c * 2 - selected.pos))
		&"keg": return b.props.keys().any(func(c: Vector2i) -> bool: return dungeon.is_keg(c))
		&"undo": return dungeon.undoable() != null
		&"next": return selected.acted and dungeon.heroes().size() > 1
		&"end": return dungeon.heroes().all(func(h: Unit) -> bool: return h.acted)
	return false


func hint_done(id: StringName) -> void:
	if not Profile.seen("hint_" + id):
		Profile.mark_seen("hint_" + id)


## Someone in the party has an opinion.
func _bark(topic: StringName, u: Unit, chance: float) -> void:
	if Settings.barks and u and u.is_hero and u.alive and _bark_rest <= 0 and randf() < chance:
		_bark_rest = 5.0
		overhead.bark(u, Lore.bark(topic, u.kind))


func select(h: Unit, noise: bool = true) -> void:
	if h == null or not h.alive:
		return
	if noise and armed != &"" and not dungeon.busy and h.pos in dungeon.ability_cells(selected, armed):
		click(h.pos)
		return
	var changed := h != selected
	selected = h
	armed = &""
	_aimed = Vector2i(-1, -1)
	for hero in dungeon.run.heroes:
		var v := world.view_of(hero)
		if v:
			v.outline(Color.WHITE if hero == h else Color.TRANSPARENT)
	if noise and changed:
		Sound.play("select", 1.0 + 0.06 * h.id)
		if dungeon.in_combat:
			hint_done(&"next")
	if not dungeon.busy:
		world.rig.look(World.spot(h.pos))
	world.light_at(World.spot(h.pos))


func next_hero() -> void:
	var list := dungeon.heroes()
	var at := list.find(selected)
	for i in range(1, list.size() + 1):
		var h := list[(at + i) % list.size()]
		if not dungeon.in_combat or not h.acted or h.move_left > 0:
			select(h)
			return


func disarm() -> void:
	if armed != &"":
		armed = &""
		Sound.play("click", 0.8)


func arm(id: StringName) -> void:
	if dungeon.busy or selected == null:
		return
	if armed == id:
		# Pressing it twice uses it right away when there is nothing to aim.
		if Defs.abilities[id].target == Defs.Target.NONE:
			_fire(dungeon.ability_cells(selected, id)[0])
		else:
			disarm()
		return
	var why := dungeon.ability_block(selected, id)
	if why != "":
		_deny(why)
		return
	Sound.play("click", 1.2)
	_aimed = Vector2i(-1, -1)
	armed = id


func _deny(why: String) -> void:
	Sound.play("deny")
	if why != "":
		overhead.say(World.spot(selected.pos) + Vector3(0, 1.3, 0), why, Color.WHITE, 24)


func click(c: Vector2i) -> void:
	if dungeon.busy or selected == null or _question:
		return
	if armed != &"":
		var cells := dungeon.ability_cells(selected, armed)
		if c in cells or (Defs.abilities[armed].target == Defs.Target.NONE and not cells.is_empty()):
			_fire(c if c in cells else cells[0])
		else:
			disarm()
		return
	if not dungeon.board.inside(c) or not dungeon.board.revealed(c):
		return
	var u: Unit = dungeon.board.units.get(c)
	if u and u.is_hero:
		select(u)
		return
	_hurry = false
	if (u and u.awake) or dungeon.is_keg(c):
		await _attack(c)
	elif dungeon.interactable(c):
		if not dungeon.in_combat and dungeon.approach(selected, c).x < 0:
			# A friend is standing in the way, so let them do it.
			for h in dungeon.heroes():
				if dungeon.approach(h, c).x >= 0:
					select(h, false)
					break
		var used := await dungeon.interact(selected, c)
		if not used:
			_deny("Can't reach that" if dungeon.approach(selected, c).x < 0 else "Already acted")
		else:
			hint_done(&"walk")
	elif dungeon.board.walkable(c):
		if not await dungeon.move_hero(selected, c):
			_deny("Too far" if dungeon.in_combat else "")
	_after()


func _attack(c: Vector2i) -> void:
	if selected.acted:
		_deny("Already acted")
		return
	var spot := dungeon.attack_spot(selected, c)
	if spot.x < 0:
		_deny("Out of reach")
		return
	if spot != selected.pos:
		var target: Unit = dungeon.board.units.get(c)
		await dungeon.move_hero(selected, spot)
		# A trap or a surprise may have changed things on the way.
		if not selected.alive or selected.pos != spot or dungeon.board.units.get(c) != target:
			return
	await dungeon.attack(selected, c)
	hint_done(&"attack")


func _fire(c: Vector2i) -> void:
	var id := armed
	armed = &""
	_hurry = false
	await dungeon.use_ability(selected, id, c)
	if id == &"shove":
		hint_done(&"shove")
	_after()


func undo() -> void:
	if dungeon.busy or dungeon.undoable() == null:
		_deny("")
		return
	var h := dungeon.undoable()
	await dungeon.undo_move()
	hint_done(&"undo")
	select(h, false)


func drink(index: int) -> void:
	if not dungeon.busy and selected:
		await dungeon.drink(selected, index)
		_after()


func search() -> void:
	if dungeon.busy:
		return
	var why := dungeon.search_block(selected)
	if why != "":
		_deny(why)
		return
	await dungeon.search(selected)
	hint_done(&"search")
	_after()


func _ask_end() -> void:
	var box := ConfirmBox.new()
	var left := dungeon.heroes().filter(func(h: Unit) -> bool: return not h.acted).size()
	box.ask("One hero can still act." if left == 1 else "%d heroes can still act." % left, "End the turn", "Go back")
	box.answered.connect(func(yes: bool) -> void:
		if yes:
			end_turn(true))
	_layer.add_child(box)


func end_turn(sure: bool = false) -> void:
	if dungeon.busy:
		return
	armed = &""
	_hurry = false
	if dungeon.in_combat:
		if Settings.confirm_end and not sure and dungeon.heroes().any(func(h: Unit) -> bool: return not h.acted):
			_ask_end()
			return
		hint_done(&"end")
	await dungeon.end_turn()
	_after()


## Runs after every action: finds a new hero if needed and notices the end of the floor.
func _after() -> void:
	if not is_instance_valid(dungeon) or dungeon.busy:
		return
	if _check_over():
		return
	if not selected.alive:
		select(dungeon.heroes()[0], false)
	if dungeon.in_combat:
		if dungeon.all_done():
			if Settings.auto_end:
				end_turn()
		elif selected.acted and selected.move_left <= 0:
			next_hero()


func _check_over() -> bool:
	if dungeon.result == Dungeon.Result.PLAYING or _over:
		return _over
	_over = true
	finished.emit(dungeon.result)
	return true


func open_bag() -> void:
	if dungeon.busy:
		return
	Sound.play("click")
	var bag := GearSheet.new()
	_layer.add_child(bag)
	bag.open(dungeon.run, dungeon.in_combat)


func run_command(text: String) -> void:
	var c := Commands.parse(text)
	match c.type:
		&"invalid":
			hud.log_line(c.error)
			Sound.play("deny")
		&"end":
			end_turn()
		&"help":
			help_wanted.emit()
		&"quit":
			paused.emit()
		&"monster":
			if not await dungeon.toggle_monster(c.cell):
				hud.log_line("Not there.")
			_after()
		_:
			var hero: Unit = null
			for h in dungeon.heroes():
				if h.kind == c.hero:
					hero = h
			if hero == null:
				hud.log_line("The %s is not available." % Defs.heroes[c.hero].title)
				return
			select(hero, false)
			if c.type == &"attack":
				if not await dungeon.attack(hero, c.cell):
					hud.log_line("The %s can't attack %s." % [hero.title, Board.label(c.cell)])
			else:
				var to := hero.pos
				for s in c.steps:
					to += s
				if not await dungeon.move_hero(hero, to):
					hud.log_line("The %s can't get to %s." % [hero.title, Board.label(to)])
			_after()


const PROPS: Dictionary[StringName, Array] = {
	&"chest": ["Chest", "Probably a chest.", "Empty."],
	&"fountain": ["Fountain", "Heals everyone for 3. One use.", "Dry."],
	&"seal": ["Wax seal", "Break it. Costs an action. He put it there for a reason, so do it anyway.", "Broken."],
	&"idol": ["Golden idol", "Take it and the whole floor wakes up.", "Gone."],
	&"server": ["Server", "Nigel comes back from these. Pull the plug. Costs an action.", ""],
	&"reliquary": ["Glass case", "There's a relic in there. Costs nothing but manners.", "Empty."],
}
const GROUND: Dictionary[StringName, Array] = {
	&"water": ["Water", "Lightning loves it. The Wizard's zaps hit everything standing in the same pool."],
	&"lava": ["Lava", "Nobody walks in. Anybody can be pushed in."],
	&"pit": ["Hole", "Nobody walks in. Anybody can be pushed in."],
	&"web": ["Web", "Costs you the rest of your move during a fight."],
}


# --- Marks on the floor and hover text ------------------------------------------------------

func _mark() -> void:
	var free := not dungeon.busy and selected != null and selected.alive
	var key := "%s|%s|%s|%s|%s|%s" % [free, selected.id if selected else -1, armed, _hover, dungeon.telegraphs.size(), selected.pos if selected else _hover]
	key += "%d%s%s%s" % [selected.move_left if selected else 0, selected.acted if selected else false, dungeon.in_combat, _show_danger]
	if key == _marks:
		return
	_marks = key
	var danger: Array[Vector2i] = []
	for t in dungeon.telegraphs:
		danger.append_array(t.cells)
	world.mark(&"danger", danger, Color("ff3322"), 0.22, 1.0)
	for layer: StringName in [&"move", &"aim", &"path", &"area", &"target", &"threat"]:
		world.unmark(layer)
	for u: Unit in dungeon.board.units.values():
		var v := world.view_of(u)
		if v and not u.is_hero:
			v.outline(Color.TRANSPARENT)
	if not free:
		return
	var seen: Unit = dungeon.board.units.get(_hover)
	if _show_danger:
		var all: Dictionary[Vector2i, bool] = {}
		for m in dungeon.awake_monsters():
			for c in dungeon.threat(m):
				all[c] = true
		world.mark(&"threat", all.keys() as Array[Vector2i], Color("ff3a5a"), 0.015, 0.0, 0.26, true)
		return
	if seen and not seen.is_hero and seen.awake and armed == &"":
		world.mark(&"threat", dungeon.threat(seen), Color("ff3a5a"), 0.0, 0.0, 0.13, true)
	if armed != &"":
		var a := Defs.abilities[armed]
		var cells := dungeon.ability_cells(selected, armed)
		world.mark(&"aim", cells, Color("ffb52e"), 0.03, 0.0, 0.0, true)
		if a.target == Defs.Target.CELL and _hover in cells and armed not in [&"plant", &"leap"]:
			var area: Array[Vector2i] = []
			area.assign(Dungeon.blast_cells(_hover).filter(func(c: Vector2i) -> bool: return not dungeon.board.opaque(c)))
			world.mark(&"area", area, Color("ff5530"), 0.3)
		elif _hover in cells:
			world.mark(&"area", [_hover] as Array[Vector2i], Color("ffb52e"), 0.4)
			if armed == &"shove":
				world.mark(&"path", [_hover * 2 - selected.pos] as Array[Vector2i], Color.WHITE, 0.2)
		return
	var tree := dungeon.reach(selected)
	var stops: Array[Vector2i] = []
	if dungeon.in_combat:
		for c in tree:
			if dungeon.can_stop(selected, c):
				stops.append(c)
		world.mark(&"move", stops, Color("6cb8ff"), 0.012, 0.0, 0.0, true)
	var red: Array[Vector2i] = []
	if not selected.acted:
		red = dungeon.targets(selected, selected.pos)
		world.mark(&"target", red, Color("ff4433"), 0.16)
	var foe: Unit = dungeon.board.units.get(_hover)
	var goal := Vector2i(-1, -1)
	if foe and not foe.is_hero and foe.awake:
		var v := world.view_of(foe)
		if v:
			v.outline(Color("ff4433"))
		if not selected.acted:
			goal = dungeon.attack_spot(selected, _hover)
	elif dungeon.interactable(_hover):
		goal = dungeon.approach(selected, _hover)
		world.mark(&"area", [_hover] as Array[Vector2i], Color("ffd060"), 0.14)
	elif tree.has(_hover) and dungeon.can_stop(selected, _hover):
		goal = _hover
	if goal.x >= 0 and goal != selected.pos and tree.has(goal):
		world.mark(&"path", Board.trace(tree, goal), Color.WHITE, 0.14)


func _describe() -> void:
	var c := _hover
	overhead.hovered = null
	if not dungeon.board.inside(c) or not dungeon.board.revealed(c) or hud.asking() or hud.telling():
		hud.hide_info()
		return
	var u: Unit = dungeon.board.units.get(c)
	if u and (u.is_hero or u.awake):
		overhead.hovered = u
		hud.describe(u, null if u.is_hero or selected == null else selected)
		return
	var prop: Board.Prop = dungeon.board.props.get(c)
	if c == dungeon.board.stairs:
		hud.describe_text("Stairs %s" % Board.label(c), "Open. Down you go." if dungeon.stairs_open else dungeon.objective_text() + " to unlock them.")
	elif dungeon.board.tile(c) == Board.Tile.DOOR:
		hud.describe_text("Door %s" % Board.label(c), "")
	elif prop and prop.kind == &"keg":
		hud.describe_text("Explosive barrel", "Goes off after two rounds, or when hit. Hurts a 3x3 square." if dungeon.planted.has(c) else "Hit it to blow up a 3x3 square.")
	elif prop and prop.kind == &"event":
		hud.describe_text(Events.all[prop.event].title, "Done here." if prop.used else "Someone wants a word.")
	elif prop and PROPS.has(prop.kind):
		var words: Array = PROPS[prop.kind]
		hud.describe_text(words[0], words[2] if prop.used else words[1])
	elif dungeon.board.traps.has(c) and dungeon.board.traps[c].known:
		hud.describe_text("Spike trap", "1 damage. The Dwarf and Kevin can walk over it and sell the parts.")
	elif dungeon.board.fires.has(c):
		hud.describe_text("Fire", "1 damage to anyone who stands in it. Spreads to wood.")
	elif GROUND.has(dungeon.board.ground.get(c, &"")):
		var words: Array = GROUND[dungeon.board.ground[c]]
		hud.describe_text(words[0], words[1])
	else:
		hud.hide_info()


# --- Rules events -----------------------------------------------------------------------------

func pace() -> float:
	return (0.35 if _hurry else 1.0) / Settings.SPEEDS[Settings.speed]


func wait(seconds: float) -> void:
	# Checks as it goes, so clicking to hurry works mid-wait.
	var left := seconds
	while left > 0 and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time() / pace()


func _at(u: Unit) -> Vector3:
	return World.spot(u.pos)


func ask(question: StringName, data: Dictionary) -> bool:
	_question = true
	_hurry = false
	match question:
		&"object":
			hud.show_prompt("Zargon cheats: %s" % data["title"], data["detail"], "Object!", "Let it go")
		&"reroll_attack":
			hud.show_prompt("No damage", "", "Roll again", "Accept", Color.WHITE, &"mulligan" if data["free"] else &"fate")
		&"reroll_defence":
			var u: Unit = data["defender"]
			hud.show_prompt("This will kill the %s" % u.title, "%d damage, %d health" % [data["damage"], u.hp], "Roll again", "Accept", Ui.RED, &"mulligan" if data["free"] else &"fate")
	var yes: bool = await hud.answered
	_question = false
	hud.hide_prompt()
	return yes


func choose(event: StringName, hero: Unit) -> int:
	_question = true
	_hurry = false
	Sound.play("chest", 0.8)
	var box := EventBox.new()
	_layer.add_child(box)
	box.open(event, hero, dungeon.run)
	var pick: int = await box.chosen
	_question = false
	return pick


## Time stops for a moment, so big hits land.
func _freeze(seconds: float) -> void:
	if Settings.calm or _hurry or _frozen_from > 0.0:
		return
	_frozen_from = Engine.time_scale
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	_thaw()


func _thaw() -> void:
	if _frozen_from > 0.0:
		Engine.time_scale = _frozen_from
		_frozen_from = 0.0


func _exit_tree() -> void:
	_thaw()


func show_event(event: StringName, data: Dictionary) -> void:
	var p := pace()
	match event:
		&"floor":
			hud.banner("Floor %d" % dungeon.run.depth, dungeon.run.floor_title(), Color.WHITE, 1.4)
			await wait(1.0)
		&"log":
			hud.log_line(data["text"])
		&"say":
			var topic: StringName = data["topic"]
			var length := hud.zargon.say(data["text"], topic)
			world.table.mood(ZargonBox.mood_for(topic))
			if topic.ends_with("_half"):
				_roar()
			if topic.begins_with("boss_") or topic in [&"zargon_half", &"lose", &"win"]:
				await wait(clampf(length, 2.2, 5.0))
			elif String(topic).begins_with("cheat_"):
				await wait(1.1)
		&"walk":
			await _show_walk(data["moves"], p)
		&"door":
			var opener: Unit = data["unit"]
			var opener_view := world.view_of(opener)
			opener_view.face_cell(data["cell"])
			Sound.play("door")
			world.open_door(data["cell"], opener.pos)
			await wait(0.3)
		&"reveal":
			await _show_reveal(data["room"], data["monsters"])
		&"combat":
			await _show_combat(data["on"])
		&"round":
			_idle = 0
			Sound.play("turn")
			hud.banner("Round %d" % data["number"], "", Color.WHITE, 0.35)
			for h in dungeon.heroes():
				if not selected.alive or selected.move_left <= 0:
					select(h, false)
			world.rig.follow(_at(selected))
			await wait(0.35)
		&"zargon":
			Sound.play("zargon")
			hud.banner("Zargon's turn", "", Ui.RED, 0.45)
			await wait(0.6)
		&"strike":
			await _show_dice(data, p)
		&"impact":
			await _show_impact(data, p)
		&"swing":
			await _swing(data["unit"], World.spot(data["cell"]), p)
		&"miss":
			var v := world.view_of(data["unit"])
			Sound.play("block" if (data["unit"] as Unit).def_dice() > 1 else "miss")
			overhead.say(_at(data["unit"]) + Vector3(0, 1.1, 0), "Miss", Color.WHITE, 28)
			if v:
				v.dodge(p)
			if not (data["unit"] as Unit).is_hero:
				_bark(&"miss", selected, 0.12)
			await wait(0.25)
		&"hurt":
			await _show_hurt(data["unit"], data["amount"], p)
		&"die":
			await _show_death(data["unit"], p)
		&"heal":
			var u: Unit = data["unit"]
			Sound.play("heal")
			world.fx.sparkle(_at(u), Color("7ee06a"))
			world.fx.flash(_at(u) + Vector3(0, 0.8, 0), Color("7ee06a"), 3.0, 3.5, 0.5)
			overhead.say(_at(u) + Vector3(0, 1.2, 0), "+%d" % data["amount"], Ui.GREEN)
			await wait(0.3)
		&"status":
			await _show_status(data["unit"], data["status"])
		&"spawn":
			await _show_spawn(data["unit"], p)
		&"teleport":
			var u: Unit = data["unit"]
			var v := world.view_of(u)
			if _leaping:
				_leaping = false
				await _show_leap(u, World.spot(data["from"]), p)
				return
			Sound.play("teleport")
			world.fx.sparkle(World.spot(data["from"]), Color("d3a8ff"))
			await v.vanish(p)
			v.position = _at(u)
			world.fx.sparkle(_at(u), Color("d3a8ff"))
			v.appear(p)
			world.rig.follow(_at(u))
			await wait(0.3)
		&"swap":
			await _show_swap(data["a"], data["b"], p)
		&"ability":
			await _show_ability(data["unit"], data["id"], data["cell"], p)
		&"cast":
			await _show_cast(data["unit"], data["cell"], data["style"], p)
		&"blast":
			await _show_blast(data["cell"], data["style"], data["from"], p)
		&"prop_new":
			Sound.play("thud")
			world.add_prop(data["cell"])
			await wait(0.2)
		&"freeze":
			var to := World.spot(data["cell"])
			world.rig.follow(to)
			Sound.play("freeze")
			await world.fx.projectile(World.spot(data["from"]) + Vector3(0, 1.1, 0), to + Vector3(0, 0.3, 0), Color("a8e6ff"), 0.3 * p, 0.4)
			world.fx.ring(to, Color("a8e6ff"), 4.4, 0.5)
			for c in Dungeon.blast_cells(data["cell"]):
				if not dungeon.board.opaque(c):
					world.fx.burst(World.spot(c) + Vector3(0, 0.1, 0), Color("c8f0ff"), 8, 2.4, 0.11, -2.0)
			world.fx.flash(to + Vector3(0, 1, 0), Color("8fd8ff"), 8.0, 6.0, 0.4)
			await wait(0.2)
		&"reset":
			var u: Unit = data["unit"]
			Sound.play("reset")
			hud.banner("The great reset", "", Ui.GREEN, 0.8)
			for h in dungeon.heroes():
				world.fx.ring(_at(h), Color("6bff8a"), 3.4, 0.7)
			world.fx.flash(_at(u) + Vector3(0, 1.4, 0), Color("6bff8a"), 8.0, 8.0, 0.8)
			await wait(0.8)
		&"prop_gone":
			world.remove_prop(data["cell"])
			Sound.play("hit0", 0.8)
		&"trap":
			var u: Unit = data["unit"]
			world.spring_trap(data["cell"])
			Sound.play("trap")
			world.rig.follow(_at(u))
			world.rig.shake(0.35)
			await wait(0.18)
		&"trap_seen":
			world.show_trap(data["cell"])
			Sound.play("click", 0.7)
		&"trap_gone":
			world.hide_trap(data["cell"])
			Sound.play("chest", 1.4)
		&"chest":
			if dungeon.board.props.has(data["cell"]) and dungeon.board.props[data["cell"]].kind == &"reliquary":
				Sound.play("glass")
				world.empty_case(data["cell"])
			else:
				Sound.play("chest")
				world.open_chest(data["cell"])
			await wait(0.55)
		&"fountain":
			world.drain(data["cell"])
			Sound.play("drink")
			await wait(0.4)
		&"loot":
			var u: Unit = data["unit"]
			Sound.play("coins" if data["icon"] == &"gold" else "loot")
			overhead.say(_at(u) + Vector3(0, 1.5, 0), data["text"], Ui.GOLD, 30, data["icon"])
			_bark(&"loot", u, 0.2)
			await wait(0.45)
		&"coins":
			Sound.play("coins")
			overhead.say(World.spot(data["cell"]) + Vector3(0, 0.5, 0), "+%d" % data["amount"], Ui.GOLD, 24, &"gold")
			world.fx.burst(World.spot(data["cell"]) + Vector3(0, 0.4, 0), Color("ffc94a"), 10, 3.0, 0.1, -9.0)
		&"search":
			var u: Unit = data["unit"]
			Sound.play("step0", 1.6)
			world.view_of(u).cheer(p)
			world.fx.ring(_at(u), Color("ffd060"), 7.0, 0.7)
			await wait(0.6)
		&"drink":
			Sound.play("drink")
			var u: Unit = data["unit"]
			overhead.say(_at(u) + Vector3(0, 1.4, 0), Defs.potions[data["id"]].title, Color.WHITE, 26, data["id"])
			await wait(0.55)
		&"stairs":
			Sound.play("stairs")
			if dungeon.board.revealed(dungeon.board.stairs):
				world.rig.follow(World.spot(dungeon.board.stairs))
			world.open_gate()
			hud.banner("The stairs are open", "", Ui.BLUE, 0.9)
			await wait(1.0)
		&"descend":
			await _show_descent(p)
		&"cheat":
			Sound.play("cheat")
			if dungeon.run.fate <= 0:
				hud.show_prompt("Zargon cheats: %s" % data["title"], data["detail"])
				await wait(1.5)
				hud.hide_prompt()
		&"objection":
			Sound.play("objection")
			hud.banner("Objection!", "", Ui.GOLD, 0.7, true)
			await wait(0.24)
			world.rig.shake(0.7)
			await wait(0.8)
		&"rule":
			hud.banner("House rule", Lore.RULES[data["id"]], Ui.VIOLET, 1.2)
			await wait(1.1)
		&"fate":
			Sound.play("fate")
			await wait(0.2)
		&"telegraph":
			var u: Unit = data["unit"]
			_marks = ""
			world.rig.follow(_at(u))
			world.view_of(u).cheer(p)
			Sound.play("hex", 0.7)
			world.rig.shake(0.3)
			await wait(0.8)
		&"slam":
			await _show_slam(data["cells"], data["unit"], p)
		&"undo":
			var u: Unit = data["unit"]
			world.view_of(u).position = _at(u)
			Sound.play("teleport", 1.5)
			_marks = ""
		&"seal" when dungeon.boss() and dungeon.boss().kind == &"lich":
			Sound.play("unplug")
			world.break_seal(data["cell"])
			await wait(0.5)
		&"seal":
			Sound.play("glass", 0.7)
			world.break_seal(data["cell"])
			world.rig.shake(0.5)
			hud.banner("Seal broken", "" if data["left"] > 0 else "That was the last one", Ui.RED, 0.6)
			await wait(0.7)
		&"idol":
			var u: Unit = data["unit"]
			world.remove_prop(data["cell"])
			Sound.play("alarm")
			world.rig.shake(0.6)
			hud.banner("Idol taken", "Everything on this floor just woke up", Ui.GOLD, 1.1, true)
			world.fx.sparkle(_at(u), Color("ffc94a"))
			await wait(1.2)
		&"event_done":
			world.finish_event(data["cell"])
		&"secret":
			Sound.play("slam", 1.3)
			world.open_secret(data["cell"])
			world.rig.follow(World.spot(data["cell"]))
			world.rig.shake(0.4)
			hud.banner("Hidden room", "", Ui.GOLD, 0.6)
			await wait(0.7)
		&"relic":
			var u: Unit = data["unit"]
			Sound.play("relic")
			world.view_of(u).cheer(p)
			world.fx.flash(_at(u) + Vector3(0, 1.4, 0), Color("ffd060"), 6.0, 5.0, 0.8)
			var r := Relics.all[data["id"]]
			hud.banner(r.title, r.text, Ui.GOLD, 1.4)
			await wait(1.5)
		&"shock":
			var cells: Array[Vector2i] = data["cells"]
			Sound.play("zap", 0.8)
			for c in cells:
				world.fx.burst(World.spot(c) + Vector3(0, 0.05, 0), Color("9fe4ff"), 7, 3.0, 0.1, -4.0)
			world.fx.flash(World.spot(cells[0]) + Vector3(0, 0.8, 0), Color("7cc8ff"), 9.0, 7.0, 0.4)
			await wait(0.25)
		&"throw":
			await _show_throw(data["unit"], data["from"], data["cell"], data["kind"], p)
		&"clock_out":
			var u: Unit = data["unit"]
			var v := world.view_of(u)
			Sound.play("bell")
			overhead.say(_at(u) + Vector3(0, 1.4, 0), "Shift over", Ui.GOLD, 32, &"clock_out")
			await wait(0.7)
			if v:
				v.gone = true
				world.fx.smoke(_at(u) + Vector3(0, 0.4, 0), 10, 0.5)
				await v.vanish(p)
				v.queue_free()
		&"web":
			world.add_web(data["cell"])
			Sound.play("web")
			await wait(0.15)
		&"web_gone":
			world.drop_ground(data["cell"])
		&"ignite":
			world.light_fire(data["cell"])
			Sound.play("fire", 1.3)
		&"fire_out":
			world.put_out(data["cell"])
		&"push":
			await _show_push(data, p)
		&"climb":
			var u: Unit = data["unit"]
			var v := world.view_of(u)
			overhead.say(_at(u) + Vector3(0, 1.2, 0), "Hangs on", Color.WHITE, 28)
			if v:
				v.appear(p)
				v.position = _at(u)
			await wait(0.35)
		&"fall":
			var u: Unit = data["unit"]
			var v := world.view_of(u)
			var to := World.spot(data["cell"])
			Sound.play("fall")
			if v:
				v.gone = true
				await v.drop_into(to, p)
				v.queue_free()
			if dungeon.board.ground.get(data["cell"], &"") == &"lava":
				Sound.play("fire")
				world.fx.burst(to, Color("ff8a20"), 26, 5.5, 0.2, -9.0)
				world.fx.flash(to + Vector3(0, 0.5, 0), Color("ff7a20"), 7.0, 5.0, 0.5)
			else:
				world.fx.smoke(to, 8, 0.5)
			await wait(0.3)
		&"promote":
			var u: Unit = data["unit"]
			var v := world.view_of(u)
			Sound.play("boon", 0.7)
			overhead.say(_at(u) + Vector3(0, 1.6, 0), "Promoted", Ui.GOLD, 34, &"boss")
			if v:
				world.fx.sparkle(_at(u), Color("ffc94a"))
				var fresh := world.replace_view(u)
				fresh.cheer(p)
			await wait(0.6)
		&"tax":
			Sound.play("coins", 0.7)
			hud.banner("-%d gold" % data["amount"], "", Ui.GOLD, 0.6)
			await wait(0.6)
		&"sweep":
			var u: Unit = data["unit"]
			Sound.play("swing", 0.6)
			world.fx.ring(_at(u), Color("ff7050"), 5.0, 0.4)
			world.view_of(u).cheer(p)
			await wait(0.35)
		&"gamble":
			var faces: Array[Defs.Face] = data["faces"]
			var guards: Array[Defs.Face] = data["guards"]
			await hud.dice.roll(faces, guards, true, 0, p, "You win" if data["won"] else "House wins")
			await wait(0.7)
			hud.dice.clear()
		&"flip":
			Sound.play("boom")
			hud.banner("Table flip!", "", Ui.RED, 0.9, true)
			world.rig.shake(1.0)
			await wait(1.0)


## Zargon reaches in and puts a miniature down.
func _show_spawn(u: Unit, p: float) -> void:
	world.rig.follow(_at(u))
	var v := world.add_unit(u, false)
	var arm := Geo.sprite(Geo.tile_texture("hand"), Geo.tile_texture("hand_n"), 2, 98, 22.0)
	var skin := (arm.mesh as QuadMesh).material as ShaderMaterial
	add_child(arm)
	v.show()
	var high := _at(u) + Vector3(0, 5.5, 0)
	var place := func(t: float) -> void:
		v.position = high.lerp(_at(u), t)
		arm.position = v.position + Vector3(0, v.height + 0.05, 0)
	place.call(0.0)
	var down := create_tween()
	down.tween_method(place, 0.0, 1.0, 0.34 * p).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await down.finished
	Sound.play("spawn")
	world.fx.smoke(_at(u) + Vector3(0, 0.1, 0), 10, 0.5, Color(0.45, 0.2, 0.6, 0.7))
	world.rig.shake(0.2)
	skin.set_shader_parameter("frame", 1)
	await wait(0.1)
	var up := create_tween()
	up.tween_property(arm, "position:y", 7.0, 0.3 * p).set_ease(Tween.EASE_IN)
	up.tween_callback(arm.queue_free)
	await wait(0.2)


func _show_cast(u: Unit, c: Vector2i, style: StringName, p: float) -> void:
	var colours: Dictionary[StringName, Color] = {&"heal": Color("7ee06a"), &"hex": Color("b060ff"), &"web": Color("e6ecff"), &"raise": Color("5fe0b0")}
	world.rig.follow(_at(u))
	var v := world.view_of(u)
	if v:
		v.face_cell(c)
		v.cheer(p)
	Sound.play({&"heal": "heal", &"hex": "hex", &"web": "web", &"raise": "hex"}[style], 0.8 if style == &"raise" else 1.0)
	await world.fx.projectile(_at(u) + Vector3(0, 0.9, 0), World.spot(c) + Vector3(0, 0.3, 0), colours[style], 0.35 * p, 0.6)
	if style == &"raise":
		world.fx.ring(World.spot(c), colours[style], 3.0, 0.5)
		world.fx.sparkle(World.spot(c), colours[style])


func _show_throw(u: Unit, from: Vector2i, c: Vector2i, kind: StringName, p: float) -> void:
	var thing := world.lift_prop(from)
	if thing == null:
		var rng := RandomNumberGenerator.new()
		thing = Furniture.make(kind, world, rng)
		world.add_child(thing)
	var v := world.view_of(u)
	v.face_cell(c)
	world.rig.follow((_at(u) + World.spot(c)) / 2.0)
	v.cheer(p)
	var start := World.spot(from)
	var over := _at(u) + Vector3(0, 1.3, 0)
	var to := World.spot(c) + Vector3(0, 0.3, 0)
	var fly := create_tween()
	fly.tween_property(thing, "position", over, 0.2 * p).from(start).set_ease(Tween.EASE_OUT)
	fly.tween_callback(func() -> void: Sound.play("swing", 0.6))
	fly.tween_method(func(t: float) -> void:
		thing.position = over.lerp(to, t) + Vector3(0, sin(t * PI) * 1.1, 0)
		thing.rotation = Vector3(t * 5.0, 0, t * 3.0), 0.0, 1.0, 0.32 * p)
	await fly.finished
	thing.queue_free()
	world.fx.burst(to, Color("a87043"), 20, 4.5, 0.18, -9.0, false)
	Sound.play("hit_big", 0.8)


func _show_push(data: Dictionary, p: float) -> void:
	var u: Unit = data["unit"]
	var v := world.view_of(u)
	Sound.play("shove")
	if v == null:
		return
	var from := World.spot(data["from"])
	if data["from"] != u.pos:
		world.fx.burst(from + Vector3(0, 0.1, 0), Color(0.7, 0.66, 0.6), 8, 2.0, 0.14, -2.0, false)
		await v.slide(_at(u), p)
	elif not data["fell"]:
		# Nowhere to go: into the wall and back.
		var wall := World.spot(data["into"])
		await v.slide(from.lerp(wall, 0.35), p * 0.6)
		world.rig.shake(0.35)
		v.slide(from, p * 0.8)


func _show_walk(moves: Array[Dictionary], p: float) -> void:
	var leader: Unit = moves[0]["unit"]
	var step := (0.105 if leader.is_hero else 0.125) * p
	if not dungeon.in_combat:
		step = 0.09 * p
	var longest := 0.0
	for i in moves.size():
		var u: Unit = moves[i]["unit"]
		var path: Array[Vector2i] = moves[i]["path"]
		var v := world.view_of(u)
		if i == 0:
			longest = path.size() * step
			world.rig.follow(_at(u))
			world.light_at(_at(u))
		else:
			longest = maxf(longest, path.size() * step + 0.06 * i)
		get_tree().create_timer(0.06 * i * p).timeout.connect(func() -> void:
			if is_instance_valid(v): v.walk(path, step))
	await get_tree().create_timer(longest + 0.05).timeout


func _show_reveal(room: Board.Room, found: Array[Unit]) -> void:
	Sound.play("reveal")
	world.rig.follow(World.spot(room.rect.get_center()))
	var door := room.doors[0]
	for c in room.doors:
		if dungeon.board.tile(c) == Board.Tile.OPEN_DOOR:
			door = c
	world.rig.shake(0.25)
	await wait(world.show_room(room, door, false) * 0.75)
	for u in found:
		var v := world.view_of(u)
		if v:
			v.show()
			v.appear(pace())
			Sound.play("spawn", 1.3)
			await wait(0.11)


## The boss makes itself heard. Zargon has a voice already.
func _roar() -> void:
	var chief := dungeon.boss()
	if chief and chief.kind != &"zargon":
		Sound.play("roar_%s" % chief.kind)


func _show_combat(on: bool) -> void:
	_marks = ""
	if on:
		Sound.play("combat")
		var chief := dungeon.boss()
		Sound.music("boss" if chief and chief.awake else "combat", 0.5)
		hud.banner(chief.title if chief and chief.awake else "Fight!", "", Ui.RED, 0.6, true)
		if chief and chief.awake:
			_roar()
		await wait(0.75)
		if selected and selected.alive:
			world.rig.follow(_at(selected))
	else:
		hud.dice.clear()
		if dungeon.result == Dungeon.Result.PLAYING:
			Sound.music(world.look.tune(), 1.6)
			hud.banner("Room cleared", "", Ui.GREEN, 0.5)
			for h in dungeon.heroes():
				world.view_of(h).cheer(pace())
			await wait(0.6)


func _show_dice(data: Dictionary, p: float) -> void:
	var a: Unit = data["attacker"]
	var b: Unit = data["defender"]
	world.rig.follow((_at(a) + _at(b)) / 2.0)
	var va := world.view_of(a)
	if va:
		va.face_cell(b.pos)
	var faces: Array[Defs.Face] = data["faces"]
	var guards: Array[Defs.Face] = data["guards"]
	await hud.dice.roll(faces, guards, a.is_hero, data["damage"], p)


func _swing(a: Unit, to: Vector3, p: float) -> void:
	var v := world.view_of(a)
	var from := _at(a)
	var hand := from + Vector3(0, 0.8, 0) + (to - from).normalized() * 0.4
	match a.shape:
		Defs.Shape.QUEEN:
			await v.attack(to, 0.0, p)
			Sound.play("fire", 1.5)
			await world.fx.projectile(hand, to + Vector3(0, 0.6, 0), Color("ff7a20"), 0.24 * p, 0.3)
		Defs.Shape.ROOK:
			await v.attack(to, 0.0, p)
			if a.kind in [&"shaman", &"necromancer"]:
				Sound.play("hex", 1.4)
				await world.fx.projectile(hand, to + Vector3(0, 0.6, 0), Color("b060ff") if a.kind == &"shaman" else Color("5fe0b0"), 0.22 * p)
			else:
				Sound.play("arrow")
				await world.fx.projectile(hand, to + Vector3(0, 0.6, 0), Color.WHITE, 0.035 * p * from.distance_to(to), 0.0, true)
		Defs.Shape.ROOK_THROUGH:
			await v.attack(to, 0.05, p)
			Sound.play("zap")
			world.fx.bolt(hand + Vector3(0, 0.25, 0), to + Vector3(0, 0.6, 0), Color("7cc8ff") if a.is_hero else Color("ff7a30"))
			await wait(0.08)
		_:
			Sound.play("swing")
			await v.attack(to, minf(0.55, from.distance_to(to) * 0.5), p)


func _show_impact(data: Dictionary, p: float) -> void:
	var a: Unit = data["attacker"]
	var b: Unit = data["defender"]
	await _swing(a, _at(b), p)
	hud.dice.clear()


func _show_hurt(u: Unit, amount: int, p: float) -> void:
	var v := world.view_of(u)
	var at := _at(u) + Vector3(0, 0.6, 0)
	if amount >= 3:
		Sound.play("hit_big")
	else:
		Sound.pick("hit", 2)
	world.rig.shake(clampf(0.22 + amount * 0.09, 0.0, 0.75) * (1.0 if u.is_hero or amount >= 3 else 0.7))
	world.fx.burst(at, Color("ff5a4a") if u.kind != &"slime" and u.kind != &"slimelet" else Color("74e08a"), 12 + amount * 5, 4.0, 0.14)
	world.fx.burst(at, Color("fff0c0"), 8, 5.0, 0.07)
	overhead.say(_at(u) + Vector3(0, 1.1, 0), str(amount), Ui.RED if u.is_hero else Color.WHITE, 40 + mini(amount, 6) * 5)
	if v:
		v.hurt(at + Vector3(0, 0, -1), p)
	if amount >= 3:
		await _freeze(0.06 + 0.012 * mini(amount, 6))
	if u.is_hero and u.hp > 0:
		_bark(&"low" if u.hp * 3 <= u.max_hp() else &"hurt", u, 0.3)
	await wait(0.32)


func _show_death(u: Unit, p: float) -> void:
	var v := world.view_of(u)
	Sound.play("hero_die" if u.is_hero else "die")
	world.fx.smoke(_at(u) + Vector3(0, 0.4, 0), 12, 0.55)
	if u.is_hero:
		world.rig.follow(_at(u))
		overhead.say(_at(u) + Vector3(0, 1.5, 0), "Fallen", Ui.RED, 40)
	else:
		_bark(&"kevin_kill" if selected.kind == &"kevin" and randf() < 0.4 else &"kill", selected, 0.16)
	if u.is_boss():
		world.rig.shake(1.0)
		for i in 5:
			world.fx.explosion(_at(u) + Vector3(randf_range(-0.8, 0.8), randf_range(0, 1.2), randf_range(-0.4, 0.4)), Color("ff8030"), 0.7)
			Sound.play("boom", 1.0 + i * 0.05)
			await wait(0.22)
	if v:
		if u.is_hero:
			await v.die(p)
			world.grave(u.pos)
			await wait(0.5)
		else:
			v.die(p)
			await wait(0.16)


func _show_status(u: Unit, id: StringName) -> void:
	var words: Dictionary[StringName, String] = {
		&"guard": "Stand fast", &"stone": "Tough", &"rage": "Spicy", &"rooted": "Stuck", &"hexed": "Hexed", &"speed": "Zoom",
		&"hidden": "Hidden", &"inspired": "Inspired", &"mocked": "Furious", &"encore": "Go again", &"meeting": "In a meeting",
	}
	var colours: Dictionary[StringName, Color] = {
		&"guard": Ui.GOLD, &"stone": Ui.GOLD, &"rage": Color("ff7a30"), &"rooted": Ui.BLUE, &"hexed": Ui.VIOLET, &"speed": Ui.GREEN,
		&"hidden": Ui.VIOLET, &"inspired": Color("ff8ac0"), &"mocked": Ui.RED, &"encore": Ui.GOLD, &"meeting": Color("d39c62"),
	}
	Sound.play("hex" if id == &"hexed" else ("block" if id in [&"guard", &"stone"] else "fate"), 1.1)
	world.fx.sparkle(_at(u), colours[id])
	overhead.say(_at(u) + Vector3(0, 1.4, 0), words[id], colours[id], 28)
	await wait(0.35)


func _show_swap(a: Unit, b: Unit, p: float) -> void:
	Sound.play("teleport")
	var va := world.view_of(a)
	var vb := world.view_of(b)
	for v: UnitView in [va, vb]:
		world.fx.sparkle(v.position, Color("d3a8ff"))
	var tween := create_tween().set_parallel()
	for pair: Array in [[va, _at(a)], [vb, _at(b)]]:
		var v: UnitView = pair[0]
		var from := v.position
		var to: Vector3 = pair[1]
		tween.tween_method(func(t: float) -> void:
			v.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 1.6, 0), 0.0, 1.0, 0.4 * p).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


func _show_ability(u: Unit, id: StringName, c: Vector2i, p: float) -> void:
	world.rig.follow((_at(u) + World.spot(c)) / 2.0)
	if id != &"shove":
		overhead.say(_at(u) + Vector3(0, 1.6, 0), Defs.abilities[id].title, Ui.GOLD, 30)
	var v := world.view_of(u)
	v.face_cell(c)
	match id:
		&"cleave":
			Sound.play("swing", 0.8)
			world.fx.ring(_at(u), Color("ffb060"), 3.6, 0.4)
			await v.cheer(p)
		&"taunt":
			Sound.play("combat", 1.3)
			world.fx.ring(_at(u), Color("ffd060"), 9.0, 0.6)
			await v.cheer(p)
		&"ballad", &"encore", &"heckle":
			Sound.play("lute" if id != &"heckle" else "deny")
			world.fx.ring(_at(u), Color("ff8ac0"), 8.0 if id == &"ballad" else 3.0, 0.6)
			await v.cheer(p)
		&"knives", &"flurry":
			Sound.play("knives")
			world.fx.ring(_at(u), Color("dfe8ff"), 4.0 if id == &"knives" else 1.8, 0.35)
			await v.cheer(p) if id == &"knives" else await wait(0.1)
		&"gust":
			Sound.play("gust")
			for i in 3:
				world.fx.ring(_at(u), Color("c8eef2"), 3.0 + i * 1.4, 0.4 + i * 0.12)
			await v.cheer(p)
		&"march", &"crescendo":
			Sound.play("drum")
			world.fx.ring(_at(u), Color("ff8ac0"), 8.0 if id == &"march" else 12.0, 0.6)
			await v.cheer(p)
			if id == &"crescendo":
				world.rig.shake(0.5)
		&"meeting":
			Sound.play("bell", 1.2)
			await v.cheer(p)
		&"rob":
			Sound.play("cloth")
			await v.attack(World.spot(c), 0.3, p)
		&"throw_out":
			Sound.play("swing", 0.7)
			await v.attack(World.spot(c), 0.5, p)
		&"plant":
			await v.cheer(p)
		&"leap":
			_leaping = true
		&"shadowstep", &"vanish":
			Sound.play("teleport", 0.8)
			world.fx.smoke(_at(u) + Vector3(0, 0.4, 0), 14, 0.7, Color(0.3, 0.2, 0.45, 0.8))
			await wait(0.2)
		&"shove":
			await v.attack(World.spot(c), 0.4, p)
		&"throw":
			pass
		&"bomb", &"fireball", &"mend":
			await v.cheer(p)
			if id == &"mend":
				world.fx.sparkle(World.spot(c), Color("7ee06a"))
		_:
			await wait(0.25)


## Over whatever is in the way, landing with a small bounce.
func _show_leap(u: Unit, from: Vector3, p: float) -> void:
	var v := world.view_of(u)
	var to := _at(u)
	Sound.play("swing", 1.4)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		v.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 1.9, 0), 0.0, 1.0, 0.36 * p)
	await tween.finished
	Sound.pick("step", 3, 0.8)
	world.fx.smoke(to, 5, 0.35)
	world.rig.follow(to)


func _show_blast(c: Vector2i, style: StringName, from: Vector2i, p: float) -> void:
	var to := World.spot(c)
	world.rig.follow(to)
	if style == &"fire":
		Sound.play("fire")
		await world.fx.projectile(World.spot(from) + Vector3(0, 1.1, 0), to + Vector3(0, 0.3, 0), Color("ff7a20"), 0.4 * p, 0.7)
	elif style == &"bomb":
		Sound.play("swing", 0.7)
		await world.fx.projectile(World.spot(from) + Vector3(0, 0.9, 0), to + Vector3(0, 0.2, 0), Color("ff4020"), 0.5 * p, 2.2)
	Sound.play("boom", 1.0 if style != &"fire" else 1.25)
	world.fx.explosion(to, Color("ff7a20"), 1.0 if style != &"keg" else 1.3)
	world.rig.shake(0.85)
	await wait(0.22)


func _show_slam(cells: Array[Vector2i], u: Unit, p: float) -> void:
	_marks = ""
	var middle := Vector3.ZERO
	for c in cells:
		middle += World.spot(c)
	middle /= maxi(1, cells.size())
	world.rig.follow(middle)
	var v := world.view_of(u)
	if v:
		await v.attack(middle, 0.5, p)
	Sound.play("slam")
	world.rig.shake(1.0)
	for c in cells:
		world.fx.burst(World.spot(c) + Vector3(0, 0.1, 0), Color("ff6030"), 9, 5.0, 0.2, -8.0)
	world.fx.flash(middle + Vector3(0, 1, 0), Color("ff6030"), 10.0, 8.0, 0.5)
	await wait(0.3)


func _show_descent(p: float) -> void:
	Sound.play("stairs", 0.9)
	world.rig.follow(World.spot(dungeon.board.stairs))
	world.rig.zoom = 9.0
	for h in dungeon.heroes():
		var v := world.view_of(h)
		if v:
			var goal := World.spot(dungeon.board.stairs)
			var tween := create_tween()
			tween.tween_property(v, "position", goal + Vector3(0, 0.1, 0.3), 0.32 * p)
			tween.tween_property(v, "position", goal + Vector3(0, -1.2, -0.3), 0.35 * p)
			Sound.pick("step", 3)
			await get_tree().create_timer(0.2 * p).timeout
	await wait(0.7)
