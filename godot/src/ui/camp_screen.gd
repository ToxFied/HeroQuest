class_name CampScreen
extends Node
## Between floors: the reward for the last one, two upgrades, the gift shop, then the way down.
## Before the first floor there is only something to take along.

signal done(route: Places.Route)
signal leave  ## The back button on a phone.

const UPGRADES := 2

var run: Run
var stage := CampStage.new()
var _ui := Control.new()
var _zargon := ZargonBox.new()
var _foot := Ui.column(14)
var _round := 0
var _rounds := UPGRADES
var _takes: Array[Callable] = []  ## What each numbered card does.
var _stock: Array[Dictionary] = []
var _busy := false
var _shopping := false


func start(p_run: Run) -> void:
	run = p_run
	add_child(stage)
	stage.build(run)
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui.theme = Ui.theme()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)
	_ui.add_child(Ui.shade(0.52))
	_foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_ui.add_child(_foot)
	_ui.add_child(_zargon)
	_zargon.show_face = false
	_zargon.mood_changed.connect(stage.table.mood)
	Sound.music("camp")
	Sound.place("fire")
	if run.gift == &"" and not run.at_camp:
		_gift()
		return
	_stock = run.shop_stock(run.rng_for("shop"))
	_reward()


func _process(_delta: float) -> void:
	_zargon.position = stage.head() + Vector2(-ZargonBox.WIDTH - 110, -20 if not Touch.on else -80)
	if Touch.on:
		_zargon.position.y = maxf(_zargon.position.y, -10)
	_foot.size = _foot.get_combined_minimum_size()
	var sides := Touch.edges(get_viewport())
	var room := _ui.size * Vector2(0.96, 0.62) if not Touch.on else _ui.size - Vector2(maxf(sides.x, sides.y) * 2, 24)
	var by := Fit.scale_for(_foot.size, room)
	_foot.scale = Vector2.ONE * by
	_foot.position = Vector2((_ui.size.x - _foot.size.x * by) / 2, _ui.size.y - _foot.size.y * by - (22 if not Touch.on else 10)).round()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE and Touch.on:
		leave.emit()
		return
	var i := key.keycode - KEY_1
	if i >= 0 and i < _takes.size():
		_choose(i)
	elif event.is_action_pressed(&"gear"):
		_open_gear()


func _clear() -> void:
	_takes = []
	_shopping = false
	for c in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()


# --- Cards -------------------------------------------------------------------------------

## Shows a row of cards. Choosing one runs its action and then `next`.
func _deal(title: String, cards: Array[PickCard], actions: Array[Callable], next: Callable) -> void:
	_clear()
	_foot.add_child(Ui.centre_text(Ui.label(title, 64, Ui.WHITE, true)))
	var line := Ui.row(12)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in cards.size():
		cards[i].picked.connect(_choose.bind(i))
		line.add_child(cards[i])
		_takes.append(func() -> void:
			await actions[i].call()
			await get_tree().create_timer(0.55).timeout
			next.call())
	_foot.add_child(line)


func _choose(i: int) -> void:
	if _busy or i >= _takes.size():
		return
	_busy = true
	var take := _takes[i]
	_clear()
	await take.call()
	_busy = false


func _gift() -> void:
	var cards: Array[PickCard] = []
	var actions: Array[Callable] = []
	for g in run.gift_options():
		cards.append(PickCard.gift(g, cards.size() + 1))
		actions.append(func() -> void:
			var inside := run.take_gift(g.id)
			Sound.play("loot")
			for h in run.heroes:
				stage.cheer(h, Ui.GOLD)
			if inside == "":
				return
			_foot.add_child(Ui.centre_text(Ui.wrapped(inside, 1300, 54)))
			await get_tree().create_timer(1.6).timeout)
	_zargon.say(Lore.line(&"gift", run), &"shop")
	_deal("Take something with you", cards, actions, func() -> void: done.emit(run.route))


func _reward() -> void:
	var prize := run.route.reward
	var rng := run.rng_for("reward")
	var cards: Array[PickCard] = []
	var actions: Array[Callable] = []
	if run.depth == 1:
		_upgrades()
		return
	if run.claim_reward():
		var words := {&"gold": "%d gold" % run.reward_gold(), &"rest": "Everyone back to full health", &"fate": "2 Fate and a healing potion"}
		Sound.play("coins" if prize == &"gold" else ("heal" if prize == &"rest" else "fate"))
		for h in run.living():
			stage.cheer(h, Ui.GOLD if prize == &"gold" else (Ui.GREEN if prize == &"rest" else Ui.VIOLET))
		_foot.add_child(Ui.centre_text(Ui.label(words[prize], 86, Ui.WHITE, true)))
		await get_tree().create_timer(1.3).timeout
		_upgrades()
		return
	match prize:
		&"relic", &"boss":
			for id in run.relic_options(rng, 3):
				cards.append(PickCard.relic(id, cards.size() + 1))
				actions.append(func() -> void:
					run.add_relic(id)
					Sound.play("relic")
					for h in run.living():
						stage.cheer(h, Ui.GOLD))
		&"gear":
			for id in run.gear_options(rng, 3):
				cards.append(PickCard.gear(id, cards.size() + 1))
				actions.append(func() -> void:
					var wearer := run.receive_gear(id, null)
					Sound.play("loot")
					stage.cheer(wearer if wearer else run.living()[0], Ui.BLUE))
		&"boon":
			_rounds = UPGRADES + 1
	if cards.is_empty():
		_upgrades()
	else:
		_deal("Take one" if prize == &"gear" else "Take a relic", cards, actions, _upgrades)


func _upgrades() -> void:
	var picks: Array[Dictionary] = []
	if _round < _rounds:
		picks = run.boon_choices(run.rng_for("boon%d" % _round))
	if picks.is_empty():
		_shop()
		return
	var cards: Array[PickCard] = []
	var actions: Array[Callable] = []
	for pick in picks:
		var hero: Unit = pick["hero"]
		var id: StringName = pick["boon"]
		cards.append(PickCard.boon(hero, id, cards.size() + 1))
		actions.append(func() -> void:
			run.take_boon(hero, id)
			Sound.play("boon")
			stage.cheer(hero, Ui.GOLD))
	_round += 1
	_deal("Pick an upgrade" if _round < _rounds else "And one more", cards, actions, _upgrades)


# --- Shop ----------------------------------------------------------------------------------

func _shop(first: bool = true) -> void:
	_clear()
	stage.make_room(false)
	_shopping = true
	if first:
		_zargon.say(Lore.line(&"shop_poor" if run.gold < 20 else (&"shop_rich" if run.gold > 250 else &"shop"), run), &"shop")
	var head := Ui.row(16)
	head.add_child(Ui.label("Gift shop", 64, Ui.WHITE, true))
	head.add_child(_push())
	head.add_child(Ui.picture(&"gold", 2.0))
	head.add_child(Ui.label(str(run.gold), 54, Ui.GOLD))
	_foot.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for item in _stock:
		grid.add_child(_for_sale(item))
	if run.living().any(func(h: Unit) -> bool: return h.hp < h.max_hp()):
		var price := run.rest_price()
		grid.add_child(ShopRow.make(&"rest", "A proper nap", "Everyone back to full health.", price, run.gold >= price, func() -> void:
			for h in run.living():
				h.hp = h.max_hp()
				stage.cheer(h, Ui.GREEN)
			Sound.play("heal")
			_bought({}, price)))
	for h in run.heroes:
		if run.can_revive(h):
			var price := run.revive_price()
			grid.add_child(ShopRow.make(&"skull", "Revive the %s" % h.title if h.kind != &"kevin" else "Revive Kevin", "Comes back at half health.", price, run.gold >= price, func() -> void:
				h.alive = true
				h.hp = ceili(h.max_hp() / 2.0)
				stage.revive(h)
				Sound.play("heal")
				_zargon.say(Lore.line(&"revive", run), &"revive")
				_bought({}, price)))
	if Touch.on:
		grid.columns = _shop_columns(grid.get_child_count())
	_foot.add_child(grid)
	var foot := Ui.row(26)
	for h in run.living():
		var pair := Ui.row(8)
		pair.add_child(Ui.label(h.title, 27, h.page().color))
		pair.add_child(Ui.label("%d/%d" % [h.hp, h.max_hp()], 27, Ui.WHITE if h.hp * 2 > h.max_hp() else Ui.RED))
		foot.add_child(pair)
	foot.add_child(_push())
	foot.add_child(Ui.button("Gear" + (" (%d in the bag)" % run.stash.size() if not run.stash.is_empty() else ""), _open_gear, 40))
	var go := Ui.button("Leave the shop", func() -> void:
		if not _busy:
			_routes(), 54)
	go.add_theme_color_override("font_color", Ui.GOLD)
	foot.add_child(go)
	_foot.add_child(foot)


## Whichever way of stacking them leaves the words biggest.
func _shop_columns(rows: int) -> int:
	var best := 3
	var most := 0.0
	for across: int in [3, 2, 1]:
		var need := Vector2(across * (ShopRow.SIZE.x + 10), ceilf(rows / float(across)) * (ShopRow.SIZE.y + 10) + 190)
		var by := Fit.scale_for(need, _ui.size - Vector2(80, 24))
		if by > most * 1.15:
			most = by
			best = across
	return best


static func _push() -> Control:
	var g := Ui.gap(0)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g


func _for_sale(item: Dictionary) -> ShopRow:
	var id: StringName = item["id"]
	var price: int = item["price"]
	var rich := run.gold >= price
	match item["type"]:
		&"relic":
			var r := Relics.all[id]
			return ShopRow.make(id, r.title, r.text, price, rich, func() -> void:
				run.add_relic(id)
				_bought(item, price))
		&"gear":
			return ShopRow.make(id, Defs.gear[id].title, Defs.gear[id].summary(), price, rich, func() -> void:
				run.receive_gear(id, null)
				_bought(item, price))
	var room := run.potions.size() < Defs.MAX_POTIONS
	return ShopRow.make(id, Defs.potions[id].title, Defs.potions[id].text if room else "Your bag is full.", price, room and rich, func() -> void:
		run.add_potion(id)
		_bought({}, price))


func _bought(item: Dictionary, price: int) -> void:
	run.gold -= price
	Sound.play("buy")
	_stock.erase(item)
	_shop.call_deferred(false)


func _open_gear() -> void:
	var sheet := GearSheet.new()
	_ui.add_child(sheet)
	sheet.open(run, false, _shopping)
	sheet.closed.connect(func() -> void:
		if _shopping:
			_shop(false))


# --- Where next ------------------------------------------------------------------------------

func _routes() -> void:
	_clear()
	stage.make_room(true)
	_zargon.say(Lore.line(&"route", run), &"route")
	var options := run.next_routes()
	var head := Ui.row(40)
	head.add_child(Ui.label("The way down" if options.size() == 1 else "Pick a door", 64, Ui.WHITE, true))
	head.add_child(_push())
	head.add_child(Ui.button("Back to the shop", func() -> void: _shop(false), 40))
	_foot.add_child(head)
	var line := Ui.row(12)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in options.size():
		var card := RouteCard.make(options[i], i + 1, run.depth + 1, 60 + (run.depth + 1) * 15)
		card.picked.connect(_choose.bind(i))
		line.add_child(card)
		_takes.append(func() -> void:
			Sound.play("stairs")
			done.emit(options[i]))
	_foot.add_child(line)
