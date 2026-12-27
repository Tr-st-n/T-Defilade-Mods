extends "res://scripts/units/manpads_gunner.gd"
# A shoulder-fired gunner who engages from further out and gets his missile away sooner.
const MORE := 2.0              # of 160, or more from a roof
const MORE_HELI := 1.6         # helicopters come low and stay, so they need less
const HASTE := 3.0             # his wait before a shot (2.5 s) runs down this much faster on top
var _air

func _init(s = null) -> void: super(s)      # the engine makes one without a soldier when a gunner is changed over

func reach() -> float: return super.reach() * MORE
func reach_at(v) -> float: return super.reach_at(v) * (MORE_HELI if v != null and "kind" in v else MORE)

func tick(delta: float) -> void:
	super.tick(delta)
	if target != null and _rest_t > 0.0: _rest_t = maxf(0.0, _rest_t - delta * HASTE)

# The game's own search first, which stops at 160 m whatever reach() says; then the nearest further out.
func pick() -> Node3D:
	var near = super.pick()
	if near != null or man == null or not man.is_inside_tree(): return near
	if _air == null: _air = load("res://scripts/weapons/air_target.gd")
	var g := man.get_node_or_null("/root/Main")
	if g == null: return null
	var eye: Vector3 = man.global_position + Vector3(0, 1.6, 0)
	var best = null; var best_d := INF
	for v in _air.all(g, man.team):
		if not is_instance_valid(v) or not _air.hostile(v, man.team) or not _valid(v): continue
		var d: float = eye.distance_to(v.global_position)
		if d < best_d and d > MIN_RANGE and d < reach_at(v) and _sees(eye, v): best = v; best_d = d
	return best
