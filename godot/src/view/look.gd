class_name Look
## Light and materials for each place.

var place: String
var tint: Color
var torch: Color
var ambient: Color
var ambient_energy: float
var sky: float  ## Strength of the light from above.
var dust: Color
var turns: bool  ## Whether floor tiles may be rotated.
var fire: StringName  ## What stands in for a wall torch: torch, lamp or none.

static var all: Dictionary[StringName, Look] = {
	&"cellar": Look.new("cellar", "ffffff", "ff9a45", "646a9c", 0.6, 0.5, "ffd9a6", true, &"torch"),
	&"sewer": Look.new("sewer", "ffffff", "9dff8a", "3f8478", 0.68, 0.5, "a6ffd0", false, &"torch"),
	&"crypt": Look.new("crypt", "f2f0ff", "7cb4ff", "55629a", 0.62, 0.48, "b9ccff", true, &"torch"),
	&"forge": Look.new("forge", "ffffff", "ff6a25", "8c5560", 0.8, 0.6, "ff9a50", true, &"torch"),
	&"library": Look.new("library", "ffffff", "ffc070", "746486", 0.66, 0.55, "ffe0a8", false, &"lamp"),
	&"paper": Look.new("paper", "b4aca2", "ffe2b0", "8e8aa8", 0.6, 0.8, "ffffff", false, &"none"),
}


func _init(p_place: String, p_tint: String, p_torch: String, p_ambient: String, p_energy: float, p_sky: float,
		p_dust: String, p_turns: bool, p_fire: StringName) -> void:
	place = p_place
	tint = Color(p_tint)
	torch = Color(p_torch)
	ambient = Color(p_ambient)
	ambient_energy = p_energy
	sky = p_sky
	dust = Color(p_dust)
	turns = p_turns
	fire = p_fire


## What plays while nobody is fighting.
func tune() -> String:
	return {"crypt": "crypt", "library": "crypt", "forge": "forge"}.get(place, "explore")


func tile(part: String) -> String:
	return "%s_%s" % [place, part]
