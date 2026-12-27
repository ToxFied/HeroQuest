class_name OldGame
extends Overlay
## The 2025 terminal game, running on something that looks like the right machine for it.

signal learned(key: StringName, n: int)
signal _entered(line: String)

const COLUMNS := 100
const FRAME := 0.09  ## The original waited 90 ms between frames.
const GREEN := Color("4cf07a")
const PURPLE := Color("d58bff")
const CYAN := Color("5fe6f0")
const RED := Color("ff6a5a")
const YELLOW := Color("e8c04a")
const GREY := Color("8a8a90")
const FAINT := Color("a8aaa8")
const TEXT := Color("e2ece2")
const LOGO: Array[String] = [
	"  _   _                 ___                 _   ",
	" | | | | ___ _ __ ___  / _ \\ _   _  ___  ___| |_ ",
	" | |_| |/ _ \\ '__/ _ \\| | | | | | |/ _ \\/ __| __|",
	" |  _  |  __/ | | (_) | |_| | |_| |  __/\\__ \\ |_ ",
	" |_| |_|\\___|_|  \\___/ \\__\\_\\__,_|\\___||___/\\__|",
]

## One printed line: pieces of [text, colour], always centred like the original did.
var _lines: Array[Array] = []
var _typed := ""
var _asking := false
var _quick := false  ## A key was pressed during an animation, so skip the rest of it.
var _phase := 0
var _seed := randi() % 100000
var _font: Font = Ui.keep("res://assets/fonts/VT323.ttf")
var _page := Control.new()
var _glass := SubViewport.new()
var _blink := 0.0


func _ready() -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crt := ShaderMaterial.new()
	crt.shader = load("res://src/shaders/crt.gdshader")
	box.material = crt
	box.resized.connect(func() -> void: crt.set_shader_parameter("size", box.size))
	add_child(box)
	if Touch.on:
		_keys(box)
	_glass.disable_3d = true
	_glass.gui_disable_input = true
	box.add_child(_glass)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.draw.connect(_paint)
	_glass.add_child(_page)
	var out := Ui.button("Esc" if not Touch.on else "Quit", close, 27)
	out.position = Vector2(26, 18) + Vector2(Touch.edges(get_viewport()).x, 0)
	add_child(out)
	Sound.music("")
	Sound.place("fans")
	closed.connect(func() -> void:
		Sound.music("title")
		Sound.place("fire"))
	_menu()


## The keyboard goes next to the screen, and tapping the screen hurries it along.
func _keys(box: Control) -> void:
	var pad := KeyPad.new(GREEN)
	add_child(pad)
	pad.typed.connect(func(letter: String) -> void: _type(letter))
	pad.erased.connect(_erase)
	pad.entered.connect(_enter)
	gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.is_pressed():
			_quick = true)
	var fit := func() -> void:
		var room := pad.get_combined_minimum_size()
		var by := minf(1.0, (size.y - 24) / room.y)
		var edge := Touch.edges(get_viewport())
		pad.scale = Vector2.ONE * by
		pad.position = Vector2(size.x - edge.y - room.x * by, (size.y - room.y * by) / 2)
		box.offset_left = edge.x
		box.offset_right = -(room.x * by + edge.y + 8)
	resized.connect(fit)
	fit.call_deferred()


# --- The machine ------------------------------------------------------------------------

func _process(delta: float) -> void:
	var was := fmod(_blink, 1.0) < 0.5
	_blink += delta
	if was != (fmod(_blink, 1.0) < 0.5):
		_page.queue_redraw()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and get_parent().get_child(-1) == self and _asking:
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_enter()
		elif key.keycode == KEY_BACKSPACE:
			_erase()
		elif key.unicode >= 32:
			_type(char(key.unicode))
	elif key and key.pressed and not key.echo:
		_quick = true
	super(event)


func _enter() -> void:
	if not _asking:
		_quick = true
		return
	_asking = false
	_print(_line_so_far())
	Sound.play("keys", 0.8)
	_entered.emit(_typed)


func _erase() -> void:
	_typed = _typed.left(-1)
	_blink = 0.0
	_page.queue_redraw()


func _type(letter: String) -> void:
	if not _asking:
		_quick = true
	elif _typed.length() < 60:
		_typed += letter
		Sound.play("keys", 1.0, 0.15)
	_blink = 0.0
	_page.queue_redraw()


func _clear() -> void:
	_lines.clear()


## Prints pieces of [text, colour], or plain text, which wraps like it would in a terminal.
func _print(what: Variant = "", colour: Color = TEXT) -> void:
	while what is String and what.length() > COLUMNS:
		var cut: int = what.rfind(" ", COLUMNS)
		_lines.append([[what.left(cut), colour]])
		what = what.substr(cut + 1)
	_lines.append(what if what is Array else [[what, colour]])
	_page.queue_redraw()


var _question := ""

func _line_so_far() -> Array:
	return [[_question, TEXT], [_typed, GREEN]]


func _ask(question: String) -> String:
	_question = question
	_typed = ""
	_quick = false
	_asking = true
	_page.queue_redraw()
	return await _entered


## Waits one frame of animation, unless the player is in a hurry.
func _frame(times: float = 1.0) -> void:
	if not _quick:
		await get_tree().create_timer(FRAME * times).timeout


func _paint() -> void:
	var lines := _lines.duplicate()
	if _asking:
		var last := _line_so_far()
		last.append(["_" if fmod(_blink, 1.0) < 0.5 else " ", GREEN])
		lines.append(last)
	var wide := 64
	for line: Array in lines:
		wide = maxi(wide, _width(line))
	# Whole steps of the font's own 16 pixels where they fit.
	var letters := 16 if not Touch.on else 12
	for size_of: int in ([32, 24] if not Touch.on else [32, 24, 20, 16, 14]):
		if lines.size() * size_of <= _page.size.y - (60 if not Touch.on else 20) and wide * size_of * 0.4 <= _page.size.x - (80 if not Touch.on else 30):
			letters = size_of
			break
	var step := Vector2(letters * 0.4, letters)
	var room := int((_page.size.y - 60) / step.y)
	lines = lines.slice(maxi(0, lines.size() - room))
	var y := roundf((_page.size.y - lines.size() * step.y) / 2.0) + _font.get_ascent(letters)
	for line: Array in lines:
		var x := roundf((_page.size.x - _width(line) * step.x) / 2.0)
		for piece: Array in line:
			for letter: String in piece[0]:
				if letter != " ":
					_page.draw_char(_font, Vector2(x, y), letter, letters, piece[1])
				x += step.x
		y += step.y


static func _width(line: Array) -> int:
	return line.reduce(func(n: int, piece: Array) -> int: return n + str(piece[0]).length(), 0)


# --- The program ------------------------------------------------------------------------

func _border(inner: int, marker: int) -> void:
	_print([["+" + "-".repeat(marker), TEXT], ["*", PURPLE], ["-".repeat(inner - marker - 1) + "+", TEXT]])


func _boxed(text: String, inner: int, colour: Color) -> void:
	var left := (inner - text.length()) / 2
	_print([["|" + " ".repeat(left), TEXT], [text, colour], [" ".repeat(inner - text.length() - left) + "|", TEXT]])


func _logo(phase: int) -> void:
	_border(60, phase % 60)
	for text in LOGO:
		_boxed(text, 60, GREEN)
	_boxed("A terminal dungeon adventure", 60, PURPLE)
	_border(60, 59 - phase % 60)
	_print()


func _menu() -> void:
	while true:
		for i in 5:
			_clear()
			_logo(i * 7)
			await _frame()
		_clear()
		_logo(_phase)
		_phase += 9
		for text: String in ["[1] New game", "[2] How to play", "[3] Quit", ""]:
			_print(text)
		var choice := (await _ask("Choose [1-3]: ")).strip_edges()
		if choice == "3":
			_print("Farewell, heroes.")
			await get_tree().create_timer(0.6).timeout
			close()
			return
		if choice == "2":
			_clear()
			_help()
			await _ask("Press Enter to return to the menu...")
		elif choice == "1":
			await _new_game()
		else:
			_print("Please enter 1, 2, or 3.")
			await _frame(8)


func _new_game() -> void:
	_print()
	for text: String in ["Choose difficulty:", "[1] Easy       - up to 2 monsters per room, 1-3 health",
			"[2] Medium     - up to 4 monsters per room, 4-6 health", "[3] Impossible - up to 6 monsters per room, 7-9 health", ""]:
		_print(text)
	var level := 0
	while level < 1 or level > 3:
		level = int(await _ask("Difficulty [1-3]: "))
		if level < 1 or level > 3:
			_print("Please enter 1, 2, or 3.")
	_print()
	for text: String in ["Choose one or more unique heroes:", "B - Barbarian (8 health, 8 movement)", "D - Dwarf     (7 health, 6 movement)",
			"E - Elf       (6 health, 12 movement)", "W - Wizard    (4 health, 10 movement)", ""]:
		_print(text)
	var party := ""
	while party == "":
		party = Original.read_party(await _ask("Party (example: BD, or ALL): "))
		if party == "":
			_print("Use B, D, E, and W without duplicates, or enter ALL.")
	await _play(Original.make(party, level, _seed))
	_seed += 1
	_print()
	await _ask("Press Enter to return to the main menu...")


func _play(g: Original) -> void:
	var start := g.level
	g.show = func(caption: String) -> void:
		if _quick:
			return
		_clear()
		var inner := clampi(caption.length() + 4, 28, 72)
		_border(inner, _phase % inner)
		_boxed(caption, inner, TEXT)
		_border(inner, inner - 1 - _phase % inner)
		_phase += 1
		_board(g)
		await _frame()
	_clear()
	_logo(0)
	_print("The dungeon stirs. Your seed is %d." % g.seed_value)
	_print(g.flavour())
	_board(g)
	_print()
	_print("Enter H at any time to review the commands.")
	var survived := true
	while true:
		_print()
		var c := Commands.parse(await _ask("Make your move > "))
		match c.type:
			&"invalid":
				_print("Invalid command: %s" % c.error)
				continue
			&"help":
				_clear()
				_help()
				await _ask("Press Enter to return to the dungeon...")
				_clear()
				_board(g)
				continue
			&"quit":
				if (await _ask("Are you sure you want to abandon the quest? [y/N]: ")).strip_edges().to_upper().begins_with("Y"):
					break
				continue
			&"end":
				pass
			_:
				var result: Array = await g.apply(c)
				if not result[0]:
					_print()
					_print(result[1])
					continue
				_clear()
				_print(result[1])
				_board(g)
				if g.monsters.is_empty():
					await _cleared(g, g.level - start + 1)
					continue
				if not g.all_done():
					continue
				_print()
				_print("Every hero has moved and attacked; Zargon takes the turn.")
				await _frame(8)
		_quick = false
		var words := await g.zargon()
		_clear()
		_print(words[0])
		_board(g)
		if words.size() == 1:
			_print()
			_print("No attacks this round.")
		for text in words.slice(1):
			_print(text)
		if g.lost():
			survived = false
			_print()
			_print("The last hero has fallen. Zargon rules the dungeon.")
			break
	_print()
	_print("RUN SUMMARY", PURPLE)
	for text: String in ["Outcome: %s" % ("Quest ended by the party" if survived else "Zargon was victorious"), "Deepest level: %d" % g.level,
			"Zargon turns: %d" % g.turns, "Monsters defeated: %d" % g.defeated, "Damage dealt: %d" % g.dealt, "Damage taken: %d" % g.taken,
			"Dungeon seed: %d" % g.seed_value, "", "Until next time, heroes." if survived else "Gather a new party and challenge Zargon again."]:
		_print(text)


func _cleared(g: Original, in_a_row: int) -> void:
	if not g.helped:
		learned.emit(&"original_levels", 1)
		learned.emit(&"original_deep", in_a_row)
	_print()
	_print("All enemies are gone. Level %d is clear!" % g.level)
	_quick = false
	var words: Array[String] = ["The final monster falls.", "The dungeon trembles around the surviving heroes...", "Zargon reshapes the passages ahead."]
	for i in 3:
		await _frame(4)
		_clear()
		_logo(i * 11)
		_print("Level %d cleared!" % g.level)
		_print()
		_print(words[i])
	await _frame(6)
	g.next_level()
	_clear()
	_print("Welcome to dungeon level %d. The heroes keep their health." % g.level)
	_print(g.flavour())
	_board(g)


func _board(g: Original) -> void:
	var margin := str(g.size.y).length()
	_print()
	var head := " ".repeat(margin + 2)
	for x in g.size.x:
		head += Original.column(x).lpad(3)
	_print(head)
	for y in g.size.y:
		var line: Array = [[str(y + 1).lpad(margin) + " |", TEXT]]
		for x in g.size.x:
			var c := Vector2i(x, y)
			line.append([g.symbol(c).lpad(3), {Original.Cell.WALL: GREY, Original.Cell.FURNITURE: YELLOW, Original.Cell.HERO: CYAN, Original.Cell.MONSTER: RED}.get(g.cell(c), FAINT)])
		_print(line)
	_print()
	_print("Level %d  |  %s  |  Monsters: %d" % [g.level, Original.DIFFICULTIES[g.difficulty], g.monsters.size()])
	var words: PackedStringArray = []
	for h in g.heroes:
		words.append("%s:%d/%d [%s, %s]" % [h.symbol, h.health, h.most, "moved" if h.moved else "move ready", "attacked" if h.attacked else "attack ready"] if h.alive() else "%s:DEAD" % h.symbol)
	_print("Heroes: " + "  ".join(words))
	_print("Run: %d turn(s) | %d defeated | %d damage dealt | %d taken" % [g.turns, g.defeated, g.dealt, g.taken])
	_print("Legend: # wall  |  @ furniture  |  1-9 monster health  |  . open floor")


func _help() -> void:
	_print("HEROQUEST COMMANDS", CYAN)
	_print()
	for text: String in ["B>L3U2   Move Barbarian 3 left, then 2 up.", "D>A*E2   Dwarf attacks the monster in E2.",
			"M>E2     Create a monster on an empty E2, or destroy one there.", "X        End your turn and let Zargon play.",
			"Q        Quit the game after confirmation.", "H        Show this help."]:
		_print(text, PURPLE)
	_print()
	for text: String in ["Movement: Barbarian 8, Dwarf 6, Elf 12, Wizard 10 squares.", "Attacks: Barbarian orthogonally adjacent; Dwarf any adjacent;",
			"Elf non-adjacent in a clear row/column; Wizard anywhere", "in the same row/column, even through obstacles.",
			"Each living hero may move once and attack once per turn, in any order.",
			"Commands are case-insensitive. The status panel shows remaining actions.", ""]:
		_print(text)
