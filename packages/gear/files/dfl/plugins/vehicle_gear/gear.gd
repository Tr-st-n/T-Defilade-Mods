extends RefCounted
# What can be bought with a vehicle, for whom, and at what price. A vehicle's gear is a mask of these.
const CAGE := 1
const APS := 2
const ALL := [CAGE, APS]
const NAMES := {CAGE: "CAGE", APS: "APS"}
const SHARE := {CAGE: 0.10, APS: 0.30}      # of the vehicle's own price, to the nearest 5
const KINDS := {7: true, 8: true, 9: true, 12: true}   # vehicle kinds with models for it: Leopard, BMP-3, Bradley, T-90
const FRONT := {"tanks": true, "ifv": true}   # what they are called in the orders of Frontlines
const SHIFT := 16                           # in an order the mask travels above the tool number

static var core                             # the plugin loader, for its log
static var on := {}                         # the switches of this player: tool number, or name in Frontlines -> mask
static var open := true                     # false for a joiner while the host hasn't said that it has this plugin too
static var command_script: Script
static var facility_script: Script

static var COST := {"tanks": 1600.0, "ifv": 1450.0}   # supply; corrected by the first order
const FRONT_NAMES := {"tanks": "TANK", "ifv": "IFV"}
const TELLS := {CAGE: "Takes 80% off drone hits, 70% off RPGs, 15% off guided missiles.\nEach side lasts 5 hits. Nothing against shells and artillery.",
	APS: "Shoots down 4 drones, RPGs or guided missiles, 5 seconds apart.\nReloads at a base or an ammo truck. Nothing against shells and artillery."}

## What a vehicle costs in Frontlines without anything on it.
static func front_price(d: String) -> float:
	return COST.get(d, 0.0)

## The host player's switches, if this army is theirs.
static func mine(side: int, force: int, d: String) -> int:
	var s = load("res://scripts/core/net.gd").get("session")
	var own: bool = s == null or not s.is_client() and int(s.my_team) == side and int(s.my_force) == force
	return int(on.get(d, 0)) if own else 0

## An order to train a tank or IFV, with this player's switches on it.
static func with_gear(kind, args):
	if not open or str(kind) != "train" or not args is Dictionary or args.has("gear") or not FRONT.has(str(args.get("def"))): return args
	var out: Dictionary = args.duplicate(); out["gear"] = int(on.get(str(args.def), 0)); return out

static func price(base: float, mask: int) -> float:
	var sum := 0.0
	for g: int in ALL:
		if mask & g: sum += roundf(base * SHARE[g] / 5.0) * 5.0
	return sum

# What the gear works against. Anything else (shells, mortars, artillery, bombs) passes both.
const DRONE := 1
const ROCKET := 2
const MISSILE := 3
const THREAT := ["", "drone", "rocket", "missile"]
const FLIES := {"fpv_drone.gd": DRONE, "rocket.gd": ROCKET, "hull_atgm.gd": MISSILE, "spike_missile.gd": MISSILE, "hellfire.gd": MISSILE}

# ---- the cage: what it takes off a hit, and how many such hits each side of it lasts
const CUT := {DRONE: 0.80, ROCKET: 0.70, MISSILE: 0.15}
const SIDES := ["roof", "left", "right", "rear"]
const LASTS := 5
const DRIVE := 0.97                         # of the usual pace, and of the turret's speed
const TURN := 0.90

# ---- APS
const CHARGES := 4
const COOLDOWN := 5.0                       # seconds between two shots
const REACH := 24.0                         # metres: shoots at what is this near
const TOO_CLOSE := 5.0                      # and not nearer than this
const PASS := 4.5                           # only at what would come this near to the vehicle
const RELOAD := 8.0                         # seconds for one charge, beside a base or an ammo truck
const FROM := 12.0                          # metres: waits until it is this near, if it is slow enough
