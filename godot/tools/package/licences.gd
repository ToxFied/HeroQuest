extends SceneTree
## Prints the licences that have to travel with the game: Godot, everything inside it and the fonts.


func _init() -> void:
	print("HeroQuest is made with Godot Engine and three fonts. These are their licences.\n")
	print("--- Godot Engine, godotengine.org/license\n\n", Engine.get_license_text())
	for font: String in ["Jersey", "Jacquard24", "VT323"]:
		print("\n--- ", font, "\n\n", FileAccess.get_file_as_string("res://assets/fonts/%s-OFL.txt" % font))
	print("\n--- Parts of Godot made by others")
	for part: Dictionary in Engine.get_copyright_info():
		for p: Dictionary in part["parts"]:
			print("\n", part["name"], ", ", p["license"], "\n  (c) ", "\n  (c) ".join(p["copyright"]))
	var texts := Engine.get_license_info()
	for id: String in texts:
		print("\n--- ", id, "\n\n", texts[id])
	quit()
