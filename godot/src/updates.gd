extends Node
## Keeps installed copies current. Downloads a new version while you play and starts it next time.
##
## An update is a resource pack that replaces everything in the installed game. This is the first
## autoload, so the pack is in before any other script loads. Don't use the game's own classes
## here: they would come from the old version. This file always runs from the installed game, so
## later versions have to keep using it the way title_screen.gd does now.
##
## Phones work the same way. The first install is an APK, and later versions arrive here.

signal changed

const HOME := "https://hq-861c76.anestos-archon.workers.dev/904ee3f3c1875ad5a41b87d8d1d7f1f8/"
const DIR := "user://updates"
const NOTE := DIR + "/current.json"
const TRIES := 3  ## Starts an update gets to reach the title screen before it is thrown out.
const EVERY := 1800.0  ## Seconds between looks.

var version: String = ProjectSettings.get_setting("application/config/version")
var waiting := ""  ## A newer version that is ready, or that needs a new download by hand.
var page := ""  ## Where to get it by hand. Empty when a restart is enough.

## Changes when an update pack can't do the job, such as a new Godot. scripts/release.sh sets it.
var _base: String = ProjectSettings.get_setting("application/config/base", "")
var _home := HOME
var _note := {}  ## The downloaded version, its file and hash, and how often it has started.


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		# Not on Android, where any other app could start the game with one.
		if arg.begins_with("--updates=") and not OS.has_feature("android"):
			_home = arg.trim_prefix("--updates=")
	if not _installed():
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	_note = _read(FileAccess.get_file_as_string(NOTE)) if FileAccess.file_exists(NOTE) else {}
	_apply()
	for file in DirAccess.get_files_at(DIR):
		if file != NOTE.get_file() and file != str(_note.get("file", "")):
			DirAccess.remove_absolute(DIR.path_join(file))


func _ready() -> void:
	if not _installed():
		return
	if _home != HOME:
		print("HeroQuest ", version)
	await get_tree().create_timer(2.0).timeout
	var scene := get_tree().current_scene
	if _note.get("version", "") == version and scene and scene.get_child_count() > 0:
		_note["tries"] = 0
		_save()
	while true:
		await _look()
		await get_tree().create_timer(EVERY).timeout


## Restarts into the new version, or opens the page to download it.
func install() -> void:
	if page != "":
		OS.shell_open(page)
		return
	if OS.has_feature("android"):
		# Android starts the app again by itself when it is asked for another copy of it.
		OS.create_instance([])
		return
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()


## True for an exported game. Running from the source has nothing to update.
func _installed() -> bool:
	return FileAccess.file_exists("res://project.binary")


func _apply() -> void:
	var file := str(_note.get("file", ""))
	if file == "":
		return
	if _note.get("base", "") != _base or not _newer(str(_note["version"]), version):
		_note = {}
	elif int(_note.get("tries", 0)) >= TRIES or FileAccess.get_sha256(DIR.path_join(file)) != _note["sha256"]:
		# Don't fetch the same broken version again. A damaged file is worth another go.
		_note = {"bad": _note["version"]} if int(_note.get("tries", 0)) >= TRIES else {}
	else:
		_note["tries"] = int(_note.get("tries", 0)) + 1
		_save()
		if ProjectSettings.load_resource_pack(DIR.path_join(file)):
			version = _note["version"]
		return
	_save()


func _look() -> void:
	var news := _read((await _fetch("latest.json")).get_string_from_utf8())
	var found := str(news.get("version", ""))
	var files: Variant = news.get("files")
	if not _newer(found, version) or found == waiting or found == _note.get("bad", ""):
		return
	if news.get("base", "") != _base:
		page = str(news.get("page", ""))
		if page.begins_with("https://"):
			waiting = found
			changed.emit()
		return
	var mine: Variant = files.get(OS.get_name().to_lower()) if files is Dictionary else null
	if mine is not Dictionary:
		return
	var file := str(mine.get("file", "")).get_file()
	var part := DIR.path_join(file + ".part")
	await _fetch(file, part)
	if file == "" or FileAccess.get_sha256(part) != str(mine.get("sha256", "-")):
		DirAccess.remove_absolute(part)
		return
	if DirAccess.rename_absolute(part, DIR.path_join(file)) != OK:
		return
	_note = {"version": found, "base": _base, "file": file, "sha256": mine["sha256"], "tries": 0}
	_save()
	page = ""
	waiting = found
	changed.emit()


## Returns what the server sent, or nothing at all if anything went wrong.
func _fetch(file: String, into: String = "") -> PackedByteArray:
	var ask := HTTPRequest.new()
	ask.download_file = into
	ask.timeout = 20.0 if into == "" else 900.0
	add_child(ask)
	var answer: Array = [0, 0, null, PackedByteArray()]
	if ask.request(_home + file) == OK:
		answer = await ask.request_completed
	ask.queue_free()
	return answer[3] if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200 else PackedByteArray()


func _read(text: String) -> Dictionary:
	var json := JSON.new()
	return json.data if json.parse(text) == OK and json.data is Dictionary else {}


## Written beside the old note and swapped in, so losing power can't leave half of one.
func _save() -> void:
	var file := FileAccess.open(NOTE + ".new", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(_note))
	file.close()
	DirAccess.rename_absolute(NOTE + ".new", NOTE)


static func _newer(a: String, b: String) -> bool:
	return _rank(a) > _rank(b)


static func _rank(v: String) -> int:
	var n := v.split(".")
	return int(n[0]) * 1000000 + int(n[1]) * 1000 + int(n[2]) if n.size() == 3 else -1
