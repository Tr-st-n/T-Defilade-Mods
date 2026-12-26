extends "res://scripts/vehicles/kit_hull.gd"
# The game asks a tank's kit what a hit is worth. Ours answers for the cage. The game's own guess at what hit
# (threat) goes by the damage alone and takes artillery for a missile, so we go by what is flying there.
var worn

func meet(v: Vehicle, amount: float, from: Vector3, arrive: Vector3, threat := -1) -> float:
	return worn.meet(from, arrive, place_of(v, from, arrive))
func roof_tick(_v, _delta) -> void: pass
func is_gone(_id, _place) -> bool: return false
func knock_off(_v, _id, _place, _from, _chunk) -> void: pass
