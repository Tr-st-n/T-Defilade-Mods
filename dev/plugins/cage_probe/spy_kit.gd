extends "res://scripts/vehicles/kit_hull.gd"
func meet(v: Vehicle, amount: float, from: Vector3, arrive: Vector3, threat: int) -> float:
	print("SPY meet kind ", v.kind, " amount ", amount, " from ", from - v.global_position, " arrive ", arrive, " threat ", threat, " lives ", lives)
	var r = super.meet(v, amount, from, arrive, threat)
	print("SPY   -> ", r, " lives ", lives)
	return r
