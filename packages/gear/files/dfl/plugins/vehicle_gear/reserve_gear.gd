extends "res://scripts/logistics/front_reserve.gd"
# The Frontlines reserve: a vehicle waiting in it keeps what it was bought with. Host only.

func add(side: int, def: int, force: int = 0, group: int = 0) -> void:
	var row_count: int = held[side].size()
	super.add(side, def, force, group)
	var mask: int = war.trained(side, def, force) if war.has_method("trained") else 0
	if mask and held[side].size() > row_count: held[side][-1]["gear"] = mask

func _send(side: int, rows: Array, at: Vector2, player: bool) -> void:
	if war.has_method("trained"): war.sending = rows.filter(func(r): return r is Dictionary and r.has("def")).duplicate()
	super._send(side, rows, at, player)
	if war.has_method("trained"): war.sending = []
