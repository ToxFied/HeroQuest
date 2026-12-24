class_name Presenter
extends RefCounted
## Shows what the rules decided and answers their questions. This one shows nothing, for tests.

func play(_event: StringName, _data: Dictionary) -> void:
	pass


## A yes or no question, like spending Fate.
func ask(_question: StringName, _data: Dictionary) -> bool:
	return false


## Which of an event's choices to take. The last one always walks away.
func choose(event: StringName, _hero: Unit) -> int:
	return Events.all[event].choices.size() - 1
