class_name Profile
## What the game remembers between runs: unlocked heroes, achievements, the bestiary and old scores.

const PATH := "user://profile.json"

## Totals that are records rather than sums.
const RECORDS: Array[StringName] = [&"multi", &"big_hit", &"richest", &"relics", &"long_fight", &"original_deep"]

## Heroes you have to earn, the bosses that unlock them and how to say so.
const LOCKED: Dictionary[StringName, Array] = {
	&"rogue": [[&"ogre", &"slime_queen"], "Beat the first boss"],
	&"bard": [[&"dragon", &"lich"], "Beat the second boss"],
	&"kevin": [[&"zargon"], "Beat Zargon"],
}

static var _data := {}


static func _load() -> Dictionary:
	if _data.is_empty():
		_data = Run.read_json(PATH)
		for key: String in ["feats", "kills", "relics", "gear", "daily", "seen", "totals", "progress", "hero_kills", "won_with"]:
			if not _data.has(key):
				_data[key] = {}
		if not _data.has("runs"):
			_data["runs"] = []
	return _data


## Forgets everything held in memory, for tests.
static func forget() -> void:
	_data = {}


static func unlocked(hero: StringName) -> bool:
	return not LOCKED.has(hero) or LOCKED[hero][0].any(func(boss: StringName) -> bool: return killed(boss) > 0)


## Kills by one hero, across every run.
static func kills_by(hero: StringName) -> int:
	return int(_load()["hero_kills"].get(String(hero), 0))


static func has_kit(hero: StringName) -> bool:
	return kills_by(hero) >= Defs.KIT_KILLS


static func total(key: StringName) -> int:
	return int(_load()["totals"].get(String(key), 0))


static func found(group: String) -> int:
	return _load()[group].size()


static func dailies() -> int:
	return _load()["daily"].size()


static func won_with() -> int:
	return _load()["won_with"].size()


## The highest Grudge that Zargon has lost at.
static func grudge_beaten() -> int:
	return int(_load()["seen"].get("grudge", 0))


## How high Grudge can be set. Nothing until the first win.
static func grudge_limit() -> int:
	return 0 if wins() == 0 else mini(grudge_beaten() + 1, Run.TOP_GRUDGE)


static func feat_count() -> int:
	return _load()["feats"].size()


## How far along an achievement got, at best.
static func progress(id: StringName) -> int:
	return int(_load()["progress"].get(String(id), 0))


## Counts something that happens outside a run. Returns new achievements.
static func tally(key: StringName, n: int = 1) -> Array[Dictionary]:
	var totals: Dictionary = _load()["totals"]
	totals[String(key)] = maxi(total(key), n) if key in RECORDS else total(key) + n
	var news := _judge(Run.new())
	_save()
	return news


static func killed(kind: StringName) -> int:
	return int(_load()["kills"].get(String(kind), 0))


static func has_feat(id: StringName) -> bool:
	return _load()["feats"].has(String(id))


static func knows(group: String, id: StringName) -> bool:
	return _load()[group].has(String(id))


static func runs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_load()["runs"])
	return out


static func best_score() -> int:
	var top := 0
	for r in runs():
		top = maxi(top, int(r["score"]))
	return top


static func daily_best(date: String) -> int:
	return int(_load()["daily"].get(date, 0))


static func wins() -> int:
	return int(_load()["seen"].get("wins", 0))


## Things that should only ever be explained once.
static func seen(id: String) -> bool:
	return _load()["seen"].has(id)


static func mark_seen(id: String) -> void:
	_load()["seen"][id] = 1
	_save()


static func forget_hints() -> void:
	var seen_list: Dictionary = _load()["seen"]
	for key: String in seen_list.keys():
		if key.begins_with("hint_"):
			seen_list.erase(key)
	_save()


## Adds what this run has done since the last call. Returns new achievements and heroes.
static func learn(run: Run) -> Array[Dictionary]:
	var data := _load()
	var news: Array[Dictionary] = []
	var locked: Array[StringName] = []
	for hero: StringName in LOCKED:
		if not unlocked(hero):
			locked.append(hero)
	var known: Dictionary = data["kills"]
	for kind: StringName in run.kills:
		var fresh: int = run.kills[kind] - run.tally.get(StringName("told_" + kind), 0)
		known[String(kind)] = int(known.get(String(kind), 0)) + fresh
		run.tally[StringName("told_" + kind)] = run.kills[kind]
	_add_up(run)
	for id in run.relics:
		data["relics"][String(id)] = 1
	for id in run.stash:
		data["gear"][String(id)] = 1
	for h in run.heroes:
		for id: StringName in h.gear.values():
			data["gear"][String(id)] = 1
		var had := has_kit(h.kind)
		data["hero_kills"][String(h.kind)] = kills_by(h.kind) + _fresh(run, "by_" + h.kind, h.kills)
		if has_kit(h.kind) and not had:
			news.append({"type": &"hero", "id": Defs.kits[h.kind].id, "title": Defs.kits[h.kind].title, "text": "New kit for the %s" % Defs.heroes[h.kind].title})
	var limit := grudge_limit()
	if run.won and _fresh(run, "won", 1) > 0:
		data["seen"]["wins"] = wins() + 1
		data["seen"]["grudge"] = maxi(grudge_beaten(), run.grudge)
		for h in run.heroes:
			data["won_with"][String(h.kind)] = 1
	if grudge_limit() > limit:
		news.append({"type": &"grudge", "id": &"grudge", "icon": &"grudge", "title": "Grudge %d" % grudge_limit(), "text": "He wants a rematch" if limit == 0 else "He is still not over it"})
	for hero in locked:
		if unlocked(hero):
			news.append({"type": &"hero", "id": hero, "title": "%s joins the party" % Defs.heroes[hero].title, "text": "New hero"})
	news.append_array(_judge(run))
	_save()
	return news


## How much `now` grew since the last time this run was asked about `key`.
static func _fresh(run: Run, key: String, now: int) -> int:
	var told := StringName("told_" + key)
	var gained: int = now - run.tally.get(told, 0)
	run.tally[told] = now
	return gained


## Adds this run's counts to the lifetime ones.
static func _add_up(run: Run) -> void:
	var totals: Dictionary = _load()["totals"]
	for key: StringName in run.tally.keys():
		if key.begins_with("told_"):
			continue
		if key in RECORDS:
			totals[String(key)] = maxi(total(key), run.tally[key])
		else:
			totals[String(key)] = total(key) + _fresh(run, "sum_" + key, run.tally[key])
	totals["objections"] = total(&"objections") + _fresh(run, "objections", run.objections)
	totals["cheats"] = total(&"cheats") + _fresh(run, "cheats", run.cheats_seen)
	totals["turns"] = total(&"turns") + _fresh(run, "turns", run.turns)


## Hands out whatever has been earned. The last one waits for all the others.
static func _judge(run: Run) -> Array[Dictionary]:
	var data := _load()
	var news: Array[Dictionary] = []
	for f in Feats.all:
		if has_feat(f.id):
			continue
		var goal := f.goal if f.id != &"all" else Feats.all.size() - 1
		var at: int = f.measure.call(run)
		if at >= goal:
			var sets := dice_owned()
			data["feats"][String(f.id)] = 1
			news.append({"type": &"feat", "id": f.id, "icon": f.icon, "title": f.title, "text": f.text})
			if dice_owned() > sets:
				news.append({"type": &"dice", "id": Feats.DICE[dice_owned() - 1][0], "icon": &"own_dice", "title": "%s dice" % Feats.DICE[dice_owned() - 1][1], "text": "Pick them under Achievements"})
		elif goal > 1:
			data["progress"][String(f.id)] = maxi(progress(f.id), at)
	return news


## How many dice sets are open. They open in order.
static func dice_owned() -> int:
	var n := 0
	while n < Feats.DICE.size() and feat_count() >= Feats.dice_price(n):
		n += 1
	return n


## Puts a finished run in the history and returns the list, best first.
static func record(run: Run) -> Array[Dictionary]:
	var data := _load()
	var list := runs()
	if run.won and run.depth > Defs.LAST_FLOOR:
		# The same run already went in when it beat the last floor.
		list = list.filter(func(r: Dictionary) -> bool: return not (r["won"] and r["seed"] == str(run.seed_value)))
	list.append({
		"score": run.score(), "depth": run.depth, "won": run.won, "difficulty": run.difficulty,
		"party": run.letters(), "seed": str(run.seed_value), "daily": run.daily, "killer": run.killer, "grudge": run.grudge,
	})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	list.resize(mini(list.size(), 12))
	data["runs"] = list
	if run.daily != "":
		data["daily"][run.daily] = maxi(daily_best(run.daily), run.score())
	_save()
	return list


static func _save() -> void:
	Run.write_json(PATH, _data)
