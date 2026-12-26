extends "res://scripts/core/mp_split.gd"
## The host's window passes each joiner on to the battle's own process, and the game stops at seven. Six a side needs eleven.

const GAME_MOST := 7
const MOST := 11

func _on_outer_in(id: int) -> void:
	if _links.size() < GAME_MOST or _links.size() >= MOST:
		super._on_outer_in(id)
		return
	# The game counts the links it has: it gets to see none, and the new one is put with the others afterwards.
	var had: Dictionary = _links
	_links = {}
	super._on_outer_in(id)
	had.merge(_links)
	_links = had
