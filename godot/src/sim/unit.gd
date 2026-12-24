class_name Unit
extends RefCounted
## A hero or a monster. Heroes live for the whole run, monsters for one floor.

## What makes an elite monster special: its title and a note.
const AFFIXES: Dictionary[StringName, Array] = {
	&"armoured": ["Armoured", "2 more defence dice."],
	&"angry": ["Angry", "2 more attack dice."],
	&"huge": ["Huge", "Twice the health."],
	&"speedy": ["Caffeinated", "Moves 4 squares further."],
	&"explosive": ["Explosive", "Blows up when it dies."],
	&"healing": ["Refreshed", "Heals 1 every turn."],
	&"prickly": ["Prickly", "Hitting it up close hurts you for 1."],
}

var id: int
var kind: StringName
var second := false  ## Plays the hero's second kit.
var title: String
var is_hero: bool
var hp: int
var base_hp: int
var base_atk: int
var base_def: int
var base_move: int
var shape: Defs.Shape
var pos: Vector2i
var alive := true
var awake := false
var move_left := 0
var acted := false
var status: Dictionary[StringName, int] = {}  ## Status id to turns left.
var cooldowns: Dictionary[StringName, int] = {}
var gear: Dictionary[StringName, StringName] = {}
var boons: Dictionary[StringName, int] = {}
var used: Dictionary[StringName, bool] = {}  ## Once-per-turn and once-per-floor flags.
var carries_key := false
var mocked_by: Unit  ## The bard this monster is after.
var boon_power := 0  ## Extra dice from a louder ballad.
var bio := ""
var affix: StringName = &""  ## Set for elite monsters.

# Run totals for the summary screens.
var kills := 0
var damage_dealt := 0
var damage_taken := 0


static func hero(p_kind: StringName, p_id: int, p_second: bool = false) -> Unit:
	var d := Defs.kits[p_kind] if p_second else Defs.heroes[p_kind]
	var u := Unit.new()
	u.second = p_second
	u.id = p_id
	u.kind = p_kind
	u.title = d.title
	u.is_hero = true
	u.awake = true
	u._stats(d.hp, d.atk, d.def, d.move, d.shape)
	return u


static func monster(p_kind: StringName, p_id: int) -> Unit:
	var d := Defs.monsters[p_kind]
	var u := Unit.new()
	u.id = p_id
	u.kind = p_kind
	u.title = d.title
	u._stats(d.hp, d.atk, d.def, d.move, d.shape)
	return u


func _stats(p_hp: int, p_atk: int, p_def: int, p_move: int, p_shape: Defs.Shape) -> void:
	base_hp = p_hp
	hp = p_hp
	base_atk = p_atk
	base_def = p_def
	base_move = p_move
	shape = p_shape


## Makes this monster an elite.
func promote(p_affix: StringName) -> void:
	affix = p_affix
	title = "%s %s" % [AFFIXES[affix][0], title]
	match affix:
		&"armoured": base_def += 2
		&"angry": base_atk += 2
		&"huge": base_hp *= 2
		&"speedy": base_move += 4
	base_hp += 1
	hp = base_hp


## The hero's own page: stats, abilities and colour, for whichever kit is on.
func page() -> Defs.HeroDef:
	return Defs.kits[kind] if second else Defs.heroes[kind]


## Which sprite sheet to draw.
func look() -> StringName:
	return page().id if is_hero else kind


func boon(id_: StringName) -> int:
	return boons.get(id_, 0)


func has_status(id_: StringName) -> bool:
	return status.get(id_, 0) > 0


func has_flag(flag: StringName) -> bool:
	for g: StringName in gear.values():
		if Defs.gear[g].flag == flag:
			return true
	return false


func max_hp() -> int:
	var n := base_hp + boon(&"tough") * 2 - boon(&"glass")
	for g: StringName in gear.values():
		n += Defs.gear[g].hp
	return maxi(1, n)


func atk_dice() -> int:
	var n := base_atk + boon(&"sharp") + boon(&"glass") * 2
	for g: StringName in gear.values():
		n += Defs.gear[g].atk
	if boon(&"underdog") > 0 and hp * 2 <= max_hp():
		n += 2
	if has_status(&"rage"):
		n += 3
	if has_status(&"inspired"):
		n += 1 + boon_power
	if has_status(&"hexed"):
		n -= 1
	if has_status(&"mocked"):
		n -= 2
	return maxi(1, n)


func def_dice() -> int:
	var n := base_def + boon(&"guarded")
	for g: StringName in gear.values():
		n += Defs.gear[g].def
	if has_status(&"guard"):
		n += 2
	if has_status(&"stone"):
		n += 2
	return maxi(0, n)


func move_points() -> int:
	if has_status(&"rooted"):
		return 0
	var n := base_move + boon(&"quick") + boon(&"keys") * 2
	for g: StringName in gear.values():
		n += Defs.gear[g].move
	return maxi(1, n)


func cooldown_of(ability: StringName) -> int:
	var n := Defs.abilities[ability].cooldown
	if has_flag(&"haste"):
		n -= 1
	if ability == &"cleave" and boon(&"big_cleave") > 0:
		n -= 1
	if ability == &"mend" and boon(&"medic") > 0:
		n -= 1
	if ability == &"encore" and boon(&"tour") > 0:
		n -= 2
	if ability == &"plant" and boon(&"bulk_order") > 0:
		n -= 2
	return maxi(1, n)


func ability_ready(ability: StringName) -> bool:
	return cooldowns.get(ability, 0) <= 0


func abilities() -> Array[StringName]:
	if is_hero:
		return page().abilities
	return []


func is_boss() -> bool:
	return kind in Defs.BOSSES


## Bosses and golems stay where they are.
func is_heavy() -> bool:
	return is_boss() or kind == &"golem"


func fireproof() -> bool:
	return kind in [&"imp", &"dragon", &"golem", &"ghost", &"lich"] or boon(&"asbestos") > 0 or has_flag(&"fireproof")


func the_name() -> String:
	if is_hero:
		return "the " + title
	return title


func to_save() -> Dictionary:
	return {
		"kind": String(kind), "second": second, "hp": hp, "alive": alive, "kills": kills,
		"dealt": damage_dealt, "taken": damage_taken,
		"gear": _strings(gear), "boons": _strings(boons),
	}


static func from_save(data: Dictionary, p_id: int) -> Unit:
	var u := Unit.hero(StringName(str(data["kind"])), p_id, bool(data.get("second", false)))
	var g: Dictionary = data["gear"]
	for slot: String in g:
		u.gear[StringName(slot)] = StringName(str(g[slot]))
	var b: Dictionary = data["boons"]
	for key: String in b:
		u.boons[StringName(key)] = int(b[key])
	u.hp = int(data["hp"])
	u.alive = bool(data["alive"])
	u.kills = int(data["kills"])
	u.damage_dealt = int(data["dealt"])
	u.damage_taken = int(data["taken"])
	return u


static func _strings(d: Dictionary) -> Dictionary:
	var out := {}
	for key: StringName in d:
		var v: Variant = d[key]
		out[String(key)] = String(v) if v is StringName else v
	return out
