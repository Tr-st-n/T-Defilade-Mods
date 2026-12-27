extends "res://scripts/vehicles/vehicle.gd"
## A tank or a fighting vehicle: further at soldiers, the same as before at vehicles.
static var REACH                   # front_reach.gd, set by main.gd: the compiler would look in the original for `men`

func weapon_range() -> float:
	REACH.men += 1
	var out: float = super()
	REACH.men -= 1
	return out

func gun_range() -> float:
	REACH.men += 1
	var out: float = super()
	REACH.men -= 1
	return out

func _coax_tick(delta, err):
	REACH.men += 1
	super(delta, err)
	REACH.men -= 1

func _coax_man_in_envelope(who) -> bool:
	REACH.men += 1
	var out: bool = super(who)
	REACH.men -= 1
	return out

func hull_reach() -> float:
	REACH.hulls += 1
	var out: float = super()
	REACH.hulls -= 1
	return out

func _attack_hull_reach() -> float:
	REACH.hulls += 1
	var out: float = super()
	REACH.hulls -= 1
	return out

func duel_reach() -> float:
	REACH.hulls += 1
	var out: float = super()
	REACH.hulls -= 1
	return out

func _ifv_tick(delta):
	REACH.men += 1
	super(delta)
	REACH.men -= 1

func _ifv_retarget(sight):
	REACH.men += 1
	super(sight)
	REACH.men -= 1

func _ifv_pick_hull(sight, reach, minimum):
	reach = _at_hulls(reach)
	REACH.hulls += 1
	var out = super(sight, reach, minimum)
	REACH.hulls -= 1
	return out

func _ifv_hull_ok(v, sight, reach, minimum) -> bool:
	reach = _at_hulls(reach)
	REACH.hulls += 1
	var out: bool = super(v, sight, reach, minimum)
	REACH.hulls -= 1
	return out

## The game works the reach out before it asks, for the cannon or the missile: back to what it is at vehicles.
func _at_hulls(reach: float) -> float:
	if is_equal_approx(reach, weapon_range()): return hull_reach()
	return minf(reach, duel_reach())
