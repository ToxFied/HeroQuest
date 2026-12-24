class_name Challenge
## A run squeezed into a line of text, so a friend can play the same dungeon and try to do better.
## HQ-BdEW-21-2K8F9-1A-3F0-7Q is party, difficulty and Grudge, seed, house rules, score and a check.
## Lowercase letters mean the second kit.

const DIGITS := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
## Fixed order, so old codes keep working. New rules go at the end.
const RULES: Array[StringName] = [&"crowd", &"cheater", &"fragile", &"no_fate", &"no_rest", &"expensive", &"one_life", &"glass_table", &"dry", &"shot_clock"]

var party: Array[StringName] = []
var seconds: Array[StringName] = []
var difficulty := 2
var grudge := 0
var seed_value := 0
var rules: Array[StringName] = []
var score := 0


static func of(run: Run) -> String:
	var bits := 0
	for i in RULES.size():
		if RULES[i] in run.mutators and RULES[i] != run.dared:
			bits |= 1 << i
	var text := "HQ-%s-%d%s-%s-%s-%s" % [run.letters(), run.difficulty, DIGITS[run.grudge], _write(run.seed_value), _write(bits), _write(run.score())]
	return "%s-%s" % [text, _check(text)]


## Reads a code, or returns null when it isn't one.
static func read(text: String) -> Challenge:
	# People paste the whole message, so look for the code inside it.
	var pattern := RegEx.create_from_string("HQ-[A-Za-z]{1,4}-[1-3][0-9A-Z]-[0-9A-Z]{1,12}-[0-9A-Z]{1,4}-[0-9A-Z]{1,8}-[0-9A-Z]{2}")
	var found := pattern.search(text)
	if found == null:
		return null
	var code := found.get_string()
	var cut := code.rfind("-")
	if _check(code.left(cut)) != code.substr(cut + 1):
		return null
	var parts := code.split("-")
	var c := Challenge.new()
	for letter in parts[1]:
		for kind in Defs.HERO_ORDER:
			if Defs.heroes[kind].letter == letter.to_upper() and kind not in c.party:
				c.party.append(kind)
				if letter == letter.to_lower():
					c.seconds.append(kind)
	c.difficulty = int(parts[2][0])
	c.grudge = mini(DIGITS.find(parts[2][1]), Run.TOP_GRUDGE)
	c.seed_value = _read(parts[3])
	var bits := _read(parts[4])
	for i in RULES.size():
		if bits & (1 << i):
			c.rules.append(RULES[i])
	c.score = _read(parts[5])
	return c if c.party.size() == parts[1].length() else null


func start() -> Run:
	var r := Run.start(party, difficulty, seed_value, rules, grudge, seconds)
	r.target = score
	return r


static func _write(n: int) -> String:
	var out := ""
	n = absi(n)
	while n > 0 or out == "":
		out = DIGITS[n % 36] + out
		n /= 36
	return out


static func _read(text: String) -> int:
	var n := 0
	for c in text:
		n = n * 36 + DIGITS.find(c)
	return n


static func _check(text: String) -> String:
	var sum := 7
	for i in text.length():
		sum = (sum * 31 + text.unicode_at(i)) % 1296
	return DIGITS[sum / 36] + DIGITS[sum % 36]
