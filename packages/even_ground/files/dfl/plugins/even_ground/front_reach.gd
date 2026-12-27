extends RefCounted
## Stands in for the game's vehicles/front_reach.gd, which makes tanks and fighting vehicles see and shoot 1.6 times further,
## at everything, in Frontlines alone. Here they see that far in both modes, and shoot that far at soldiers alone (hull.gd).
## Nothing here may preload or name a script of the game.
const K := 1.6
static var real                    # the game's own script, set by the core
static var men := 0                # above 0 while a vehicle looks for soldiers or fires at them
static var hulls := 0              # above 0 while it looks for vehicles, which counts for more
static var FRONT_NOTES             # a constant in the original, filled in by the core
static var ifv_def:
	get: return real.ifv_def
	set(v): real.ifv_def = v
static var allowed:
	get: return real.allowed
	set(v): real.allowed = v
static var on:
	get: return real.on
	set(v): real.on = v
static var all_modes:
	get: return real.all_modes
	set(v): real.all_modes = v

static func begin(front) -> void: real.begin(front)
static func armour_k() -> float: return K if men > 0 and hulls == 0 else 1.0
static func paper(tanks, def, r, spread) -> float: return real.paper(tanks, def, r, spread)

## The original knows which vehicles it is for, but says so only while it is on.
static func k(v) -> float:
	var was = real.on
	real.on = true
	var out: float = real.k(v)
	real.on = was
	return out
