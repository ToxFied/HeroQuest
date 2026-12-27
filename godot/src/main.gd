extends Node
## Moves between the title, party, dungeon, camp and end screens.

var run: Run
var _screen: Node
var _layer := CanvasLayer.new()
var _overlays := Control.new()
var _curtain := Ui.backdrop()
var _toast := Toast.new()
var _changing := false
var _touch := Touch.new()


func _ready() -> void:
	Touch.me = _touch
	add_child(_touch)
	_layer.layer = 10
	add_child(_layer)
	_overlays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_overlays)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://src/shaders/curtain.gdshader")
	cloth.set_shader_parameter("shut", 1.0)
	_curtain.material = cloth
	_layer.add_child(_curtain)
	_toast.theme = Ui.theme()
	_layer.add_child(_toast)
	title()


## Closes the curtain, swaps the screen, opens it. `ready` runs once the new screen is in the tree.
func _show(screen: Node, ready: Callable = Callable()) -> void:
	if _changing:
		screen.free()
		return
	_changing = true
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	if _screen:
		var out := create_tween()
		out.tween_property(_curtain, "material:shader_parameter/shut", 1.0, 0.35).from(0.0)
		await out.finished
		_screen.queue_free()
		for o in _overlays.get_children():
			o.queue_free()
		await get_tree().process_frame
	_screen = screen
	add_child(screen)
	move_child(screen, 0)
	if screen is CampScreen:
		(screen as CampScreen).leave.connect(_leave_camp)
	if ready.is_valid():
		ready.call()
	# Let shaders and shadows settle before showing anything.
	for i in 3:
		await get_tree().process_frame
	_changing = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(_curtain, "material:shader_parameter/shut", 0.0, 0.45).from(1.0)
	Settings.tune(screen is DungeonScreen)


func title() -> void:
	var s := TitleScreen.new()
	s.wants.connect(_title_choice)
	_show(s)


func _title_choice(what: StringName) -> void:
	match what:
		&"continue":
			run = Run.load_saved()
			if run == null:
				party()
			elif run.at_camp:
				camp()
			else:
				_begin(run)
		&"new":
			_replace(party)
		&"daily":
			_replace(func() -> void: _begin(Run.start_daily(Time.get_date_string_from_system())))
		&"collection": _overlays.add_child(Collection.new())
		&"help": _overlays.add_child(HelpPanel.new())
		&"settings": _overlays.add_child(SettingsPanel.new())
		&"original":
			var old := OldGame.new()
			old.learned.connect(func(key: StringName, n: int) -> void: _toast.push(Profile.tally(key, n)))
			_overlays.add_child(old)
		&"credits":
			var roll := Credits.new()
			roll.finished.connect(func() -> void: _toast.push(Profile.tally(&"credits")))
			_overlays.add_child(roll)
		&"update":
			if Updates.page == "":
				Updates.install()
			else:
				OS.shell_open(download(Updates.page, OS.get_name()))
		&"quit": get_tree().quit()


## Asks first when starting something would throw away a saved run.
func _replace(go: Callable) -> void:
	if not Run.has_save():
		go.call()
		return
	var sure := ConfirmBox.new()
	sure.ask("This ends the run you have going.", "Start over", "Keep it")
	sure.answered.connect(func(yes: bool) -> void:
		if yes:
			go.call())
	_overlays.add_child(sure)


func party() -> void:
	var s := PartyScreen.new()
	s.back.connect(title)
	s.chosen.connect(_begin)
	_show(s)


## A new run stops at camp for a present first.
func _begin(fresh: Run) -> void:
	run = fresh
	run.save()
	if run.gift != &"":
		floor_start()
		return
	var s := CampScreen.new()
	s.done.connect(func(_r: Places.Route) -> void: floor_start())
	_show(s, func() -> void: s.start(run))


func floor_start() -> void:
	run.at_camp = false
	run.save()
	var s := DungeonScreen.new()
	s.paused.connect(_pause)
	s.help_wanted.connect(func() -> void: _overlays.add_child(HelpPanel.new()))
	s.finished.connect(func(result: Dungeon.Result) -> void:
		_toast.push(Profile.learn(run))
		if result == Dungeon.Result.LOST:
			await get_tree().create_timer(1.0).timeout
			_end(s.dungeon.last_reason)
		elif run.depth == Defs.LAST_FLOOR:
			run.won = true
			_toast.push(Profile.learn(run))
			_end("")
		else:
			_rest())
	_show(s, func() -> void: s.start(run))


func _rest() -> void:
	run.camp_rest()
	run.at_camp = true
	run.save()
	camp()


func camp() -> void:
	var s := CampScreen.new()
	s.done.connect(func(route: Places.Route) -> void:
		_toast.push(Profile.learn(run))
		run.travel(route)
		floor_start())
	_show(s, func() -> void: s.start(run))


## Only the back button on a phone gets here.
func _leave_camp() -> void:
	if _overlays.get_child_count() > 0:
		return
	var sure := ConfirmBox.new()
	sure.ask("Back to the title? This camp starts over later.", "Leave", "Stay")
	sure.answered.connect(func(yes: bool) -> void:
		if yes:
			title())
	_overlays.add_child(sure)


func _end(reason: String) -> void:
	Run.clear_save()
	_toast.push(Profile.learn(run))
	var table := Profile.record(run)
	var place := -1
	for i in table.size():
		if int(table[i]["score"]) == run.score() and table[i]["seed"] == str(run.seed_value):
			place = i
	var s := EndScreen.new()
	s.wants.connect(_end_choice)
	_show(s, func() -> void: s.start(run, reason, table, place))


func _end_choice(what: StringName) -> void:
	match what:
		&"deeper": _rest()
		&"new": party()
		&"title": title()
		&"again":
			_begin(run.again())


func _pause() -> void:
	var menu := PauseMenu.new()
	menu.run = run
	menu.wants.connect(_pause_choice)
	_overlays.add_child(menu)


func _pause_choice(what: StringName) -> void:
	match what:
		&"help": _overlays.add_child(HelpPanel.new())
		&"settings": _overlays.add_child(SettingsPanel.new())
		&"collection": _overlays.add_child(Collection.new())
		&"command":
			for o: Overlay in _overlays.get_children():
				o.close()
			(_screen as DungeonScreen).hud.open_console()
		&"title": title()
		&"give_up": _end("Walked out")


## The right file from a GitHub release page, or the page itself when there is none.
static func download(page: String, system: String) -> String:
	var files := {"Windows": "HeroQuest-Windows.zip", "macOS": "HeroQuest-Mac.zip", "Android": "HeroQuest-Android.apk"}
	if "/releases/tag/" not in page or system not in files:
		return page
	return page.replace("/releases/tag/", "/releases/download/").path_join(files[system])
