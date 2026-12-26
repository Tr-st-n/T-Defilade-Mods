extends RefCounted
# Every rocket, missile and FPV drone in the air. The game's own list (cram_prey.gd) has no rockets or missiles.
const GEAR = preload("gear.gd")
const NEAR := 6.5              # metres between a hit and the thing that made it. A diving drone goes off above the hull
var all := {}                  # node -> kind of threat

func added(n: Node) -> void:
	var s = n.get_script()
	if s != null and GEAR.FLIES.has(s.resource_path.get_file()) and s.resource_path.contains("/weapons/"): all[n] = GEAR.FLIES[s.resource_path.get_file()]

func tick() -> void:
	for n in all.keys(): if not is_instance_valid(n) or n.is_queued_for_deletion(): all.erase(n)

func kind(n) -> int: return GEAR.MISSILE if all[n] == GEAR.ROCKET and n.tow else all[n]

# What made a hit at p: [kind of threat, where it is], or [].
func at(p: Vector3) -> Array:
	var best := NEAR; var got := []
	for n in all:
		if not is_instance_valid(n) or not n.is_inside_tree(): continue
		var d: float = n.global_position.distance_to(p)
		if d < best: best = d; got = [kind(n), n.global_position]
	return got

# Those that can still do harm to this team.
func against(team: int) -> Array:
	var out := []
	for n in all:
		if not is_instance_valid(n) or not n.is_inside_tree() or n.team == team or not n.live: continue
		if all[n] == GEAR.DRONE and (n._wreck or n._crash): continue
		out.append(n)
	return out
