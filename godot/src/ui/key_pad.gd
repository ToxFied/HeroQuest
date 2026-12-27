class_name KeyPad
extends GridContainer
## Just the keys the 2025 commands need. The phone's own keyboard would cover the board.

signal typed(letter: String)
signal erased
signal entered
signal closed

const KEYS: Array[String] = [
	"A", "B", "C", "D", "E", "F",
	"G", "H", "I", "J", "K", "L",
	"M", "N", "O", "P", "Q", "R",
	"S", "T", "U", "V", "W", "X",
	"Y", "Z", ">", "*", "1", "2",
	"3", "4", "5", "6", "7", "8",
	"9", "0", "Del", "Enter",
]
const STEP := 62.0


func _init(ink: Color = Ui.WHITE, closes: bool = false) -> void:
	columns = 6
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 4)
	for name_of: String in (KEYS + ["Close"] if closes else KEYS):
		var b := Ui.button(name_of, func() -> void: _hit(name_of), 27 if name_of.length() == 1 else 21)
		var plate := StyleBoxFlat.new()
		plate.bg_color = Ui.TILE
		b.add_theme_stylebox_override("normal", plate)
		b.add_theme_color_override("font_color", ink)
		for state: String in ["hover", "pressed", "hover_pressed"]:
			var lit := plate.duplicate() as StyleBoxFlat
			lit.bg_color = Ui.WHITE
			b.add_theme_stylebox_override(state, lit)
		b.custom_minimum_size = Vector2(STEP, STEP)
		add_child(b)


func _hit(name_of: String) -> void:
	match name_of:
		"Del": erased.emit()
		"Enter": entered.emit()
		"Close": closed.emit()
		_: typed.emit(name_of)
