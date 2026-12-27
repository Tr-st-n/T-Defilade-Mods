extends Node
func early(_c): if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func dump(tag, o, depth = 0):
	if o == null or not is_instance_valid(o) or o.get_script() == null: return
	for v in o.get_property_list():
		if not (v.usage & 4096): continue
		var x = o.get(v.name)
		if x is float or x is int or x is bool or x is String: print("MD %s.%s=%s" % [tag, v.name, snappedf(x, 0.001) if x is float else x])
		elif x is Dictionary and v.name in ["spec", "_s"]: print("MD %s.%s=%s" % [tag, v.name, var_to_str(x).replace("\n", " ")])
		elif x is Object and depth < 1 and v.name in ["aad", "gun", "turret", "launcher", "cannon", "heli", "air", "tow", "atgm", "motion", "stats", "weapon", "manpads"]: dump("%s.%s" % [tag, v.name], x, depth + 1)
func start(_c):
	await get_tree().create_timer(5).timeout
	var g = get_node("/root/Main"); var m = int(OS.get_environment("SZ"))
	var cfg = load("res://scripts/core/match_config.gd").new(); cfg.backdrop = false; cfg.mode = m
	if m == 10: cfg.set("mapgen", "W2-1C4T-R1H1W1-F-QJV20")
	else: cfg.layout = 3; cfg.farm_size = 2
	g._start_match(cfg)
	for k in 9:
		await get_tree().create_timer(5, true, false, true).timeout
		if k == 5: get_tree().paused = false
	print("FR kinds %s" % [load("res://scripts/vehicles/vehicle.gd").KIND_NAME])
	var blasts := []
	if g.has_signal("explosion"): pass
	var half: float = g.arena.half
	for kind in [26, 28]:
		for t in 2:
			var before = g.vehicles.duplicate()
			g._spawn_rts_vehicle(t, Vector3(0, 0, half - 60), kind, null)
			await get_tree().create_timer(1.0).timeout
			for v in g.vehicles:
				if before.has(v) or not is_instance_valid(v): continue
				var l = v.get("launcher")
				if l == null or not l.has_method("reach_max"): v.queue_free(); g.vehicles.erase(v); continue
				var mx: float = l.reach_max(); var here: Vector3 = v.global_position
				var out := []
				var far := 1.25 if kind == 28 else 0.95
				for k in [0.95, 1.05]:
					var at := here + Vector3(0, 0, -mx * k)
					out.append("%.0f m: '%s'" % [mx * k, l.refusal(at)])
				var at := here + Vector3(0, 0, -mx * far); at.y = 0
				print("FR target %s from %s" % [at, here]); seen.clear(); var r0 = l.rounds; var ok = l.fire_mission(at, 12.0, 3, false)
				var w := 0.0
				while w < 100 and is_instance_valid(v) and l.rounds > r0 - 3: await get_tree().physics_frame; w += get_physics_process_delta_time()
				await get_tree().create_timer(16.0).timeout
				var land := []
				for p in seen: land.append("%.0f/%.0f" % [Vector2(p.x - here.x, p.z - here.z).length(), Vector2(p.x - at.x, p.z - at.z).length()])
				print("FR t%d %s reach %.0f..%.0f %s mission %s fired %s in %.0fs landed (from gun/off target) %s" % [t, v.kind, l.reach_min(), mx, out, ok, r0 - l.rounds if is_instance_valid(l) else -1, w, land.slice(0, 6)])
				if is_instance_valid(v): v.queue_free(); g.vehicles.erase(v)
	print("FR DONE"); get_tree().quit()
var track := {}
var seen := []
var flying := {}
func _physics_process(_d):
	for id in flying.keys():
		if not is_instance_valid(flying[id][0]) or flying[id][0].is_queued_for_deletion(): seen.append(flying[id][1]); flying.erase(id)
		elif "scud" in flying[id][0].get_script().resource_path:
			var n = flying[id][0]; flying[id][1] = n.global_position
			if n.global_position.y > 1.0: track[id] = n.global_position
			else: if track.has(id): print("FR scud came down at %s" % track[id]); track.erase(id)
		else: flying[id][1] = flying[id][0].global_position
func _ready(): get_tree().node_added.connect(func(n): if n is Node3D and n.get_script() and n.get_script().resource_path.get_file() in ["heavy_artillery_shell.gd", "loft_rocket.gd", "grad_rocket.gd", "tos_rocket.gd", "mortar_bomb.gd", "artillery_shell.gd", "scud_missile.gd", "heavy_shell.gd", "rocket.gd"]: flying[n.get_instance_id()] = [n, Vector3.ZERO])
