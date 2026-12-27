extends Node
# Artillery reaches further, in the order of real life: TOS 6 km, mortar 7, Katyusha 8.5, M119 19.5, Grad 20.
# 250 m for the TOS, and the rest times (real / 6) to the power of 0.64. Drones stay in the air longer.
const ID := "better_arty"
const REACH := {"tos": 250.0, "mortar": 275.0, "grad": 675.0, "gun": 535.0}      # the game takes 0.8 of the Grad's: 540
const BOOK := {"tos": 250.0, "mortar": 275.0, "grad": 540.0, "artillery": 535.0, "scud": 374.0}
const FPV := 1.75              # how much longer a battery lasts (82 s in the game)
const SCOUT := 1.75            # (180 s)
const OURS := {"res://scripts/vehicles/bm13_launcher.gd": "katyusha.gd", "res://scripts/weapons/fpv_pilot.gd": "pilot.gd"}
var core
var _indirect: Script
var _swap := {}                # the game's script -> ours
var _said := {}
var _drones := {}             # id -> [drone, its clock, what that said last, how much slower]

func early(c) -> void: core = c

func start(_c) -> void:
	_indirect = load("res://scripts/weapons/indirect_reach.gd")
	var have := [] if _indirect == null else _indirect.get_property_list().map(func(p): return p.name)
	if not REACH.keys().all(func(k): return k in have): core.problem(ID, "the ranges of artillery have moved in this version of the game"); return
	for k in BOOK: core.plugins["even_ground"].node.ranges[k] = BOOK[k]
	for path in OURS:
		var s: Script = load(core.dir_of(ID).path_join(OURS[path]))
		if s == null or not s.can_instantiate(): core.problem(ID, "%s doesn't load on this version of the game" % OURS[path])
		else: _swap[path] = s
	get_tree().node_added.connect(_added)
	get_tree().process_frame.connect(_tick); get_tree().physics_frame.connect(_slow)

# The game sets them again at the start of every match.
func _tick() -> void:
	for k in REACH: if _indirect.get(k) != REACH[k]: _indirect.set(k, REACH[k])

func _added(n: Node) -> void:
	var s := n.get_script() as Script
	if s == null: return
	if _swap.has(s.resource_path):
		if not core.refit(n, _swap[s.resource_path]): _say("couldn't change %s" % s.resource_path)
		else: _say("changed %s" % s.resource_path.get_file())
	elif s.resource_path == "res://scripts/weapons/fpv_drone.gd": _drones[n.get_instance_id()] = [n, "_life", null, FPV]
	elif s.resource_path == "res://scripts/weapons/scout_drone.gd": _drones[n.get_instance_id()] = [n, "battery", null, SCOUT]

# Their battery clocks run slower: an FPV's counts up, a scout's down.
func _slow() -> void:
	for id in _drones.keys():
		var d: Array = _drones[id]
		if not is_instance_valid(d[0]) or d[0].get(d[1]) == null: _drones.erase(id); continue
		var now: float = d[0].get(d[1])
		if d[2] != null and absf(now - d[2]) < 1.0: now = d[2] + (now - d[2]) / d[3]; d[0].set(d[1], now)
		d[2] = now

func _say(what: String) -> void:
	if not _said.has(what): _said[what] = true; core.say(ID, what)
