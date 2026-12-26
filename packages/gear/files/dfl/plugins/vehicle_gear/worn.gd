extends RefCounted
# The gear on one vehicle. The host decides; everyone else gets `pack()` and shows it.
const GEAR = preload("gear.gd")
var v
var flying                 # the rockets and drones in the air (flying.gd)
var mask := 0
var lives := [GEAR.LASTS, GEAR.LASTS, GEAR.LASTS, GEAR.LASTS]   # as GEAR.SIDES
var charges := GEAR.CHARGES
var cool := 0.0
var reload := 0.0
var changed := true
var drawn := -1

func _init(vehicle, what: int, air) -> void: v = vehicle; mask = what; flying = air

func pack() -> int:
	var n := mask | charges << 2
	for i in 4: n |= lives[i] << (5 + i * 3)
	return n

func unpack(n: int) -> void:
	mask = n & 3; charges = n >> 2 & 7
	for i in 4: lives[i] = n >> (5 + i * 3) & 7

# What is left of a hit, 0 to 1.
func meet(from: Vector3, arrive: Vector3, place: int) -> float:
	if not mask & GEAR.CAGE: return 1.0
	var by: Array = flying.at(from)
	if by.is_empty(): return 1.0
	if arrive == Vector3.ZERO and by[0] == GEAR.DRONE: arrive = from - by[1]
	var i := side_of(from, arrive, place)
	if i < 0 or lives[i] <= 0: return 1.0
	lives[i] -= 1; changed = true
	return 1.0 - GEAR.CUT[by[0]]

# Which side of the cage is in the way, as the turret stands now. -1: the open front.
# A rocket's hit comes without a direction (arrive is zero); then the point it hit decides.
func side_of(from: Vector3, arrive: Vector3, place: int) -> int:
	var way := arrive.normalized()
	if way.y < -0.55 or place == 8: return 0
	var t: Node3D = turret()
	var d := t.global_basis.orthonormalized().inverse() * (-way if way != Vector3.ZERO else from - t.global_position)
	var a := absf(rad_to_deg(atan2(d.x, -d.z)))
	if a < 40.0: return -1
	if a > 140.0: return 3
	return 1 if d.x < 0.0 else 2

func turret() -> Node3D:
	for path in ["Model/Sprung/Turret", "Model/Turret"]:
		var t = v.get_node_or_null(path)
		if t != null: return t
	return v

# Parts to leave out of the drawing.
func gone(what: StringName) -> Array:
	var out := []
	if what == &"cage":
		for i in 4: if lives[i] <= 0: out.append(GEAR.SIDES[i])
		if out.size() == 4: out.append("posts")
	else:
		# one charge is half of one side's caps; a side looks empty once both of its charges are gone
		if charges < 3: out.append("left ready")
		if charges < 1: out.append("right ready")
	return out
