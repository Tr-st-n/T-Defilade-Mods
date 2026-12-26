extends Node
var core
func t(s) -> String: return var_to_str(s).replace("\n", " ")
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func sig(p, pat := "."):
	var s = load(p)
	if s == null: core.say("SIG", p + " missing"); return
	core.say("SIG", p.get_file() + ": " + "; ".join(s.get_script_method_list().filter(func(m): return RegEx.create_from_string(pat).search(m.name)).map(func(m): return "%s%s(%s)" % ["static " if m.flags & METHOD_FLAG_STATIC else "", m.name, ", ".join(m.args.map(func(a): return "%s:%d%s" % [a.name, a.type, (" " + str(a.class_name)) if a.class_name != &"" else ""]))])))
var KH
var g
func kitvars(k) -> String:
	if k == null: return "null"
	return "%s {%s}" % [k.get_script().resource_path.get_file(), ", ".join(k.get_script().get_script_property_list().filter(func(v): return not v.name.ends_with(".gd")).map(func(v): return "%s=%s" % [v.name, str(k.get(v.name)).left(80)]))]
func hull(kind, at):
	var v = null
	for how in ["_spawn_rts_vehicle", "spawn_rts_vehicle"]:
		var before = g.vehicles.duplicate()
		var r = g.call(how, 1 if kind in [29, 27, 12, 8] else 0, at, kind, null)
		await get_tree().process_frame
		for x in g.vehicles: if not before.has(x): v = x
		if v != null: break
	return v
func hits(v, what: String, n: int):
	var out := []
	for i in n:
		if not is_instance_valid(v) or v.dead: break
		var up = v.global_position + Vector3(0, 12, 0.5); var side = v.global_position + v.global_transform.basis.x * 15 + Vector3(0, 1.5, 0)
		var was = v.hp
		match what:
			"drone roof": v.take_warhead(70.0, up, null)
			"rocket side": v.take_warhead(100.0, side, null)
			"missile side": v.take_warhead(200.0, side, null)
			"mortar roof": v.take_blast(60.0, up, false, Vector3.DOWN, Vector3.ZERO)
		out.append("%.0f>%.0f" % [was, v.hp])
		await get_tree().physics_frame
	core.say("HIT", "kind %s kit %s %s: %s dead %s" % [v.kind, v.kit != null, what, out, v.dead])
func start(_c):
	await get_tree().create_timer(5).timeout
	g = get_node("/root/Main"); KH = load("res://scripts/vehicles/kit_hull.gd")
	var MC = load("res://scripts/core/match_config.gd"); var modes = MC.get_script_constant_map().Mode
	core.say("MODES", t(modes))
	var cfg = MC.new(); cfg.backdrop = false
	for m in modes: if "RTS" in m or m == "SKIRMISH": cfg.mode = modes[m]
	core.say("MODE", str(cfg.mode)); g._start_match(cfg)
	for k in 90:
		await get_tree().create_timer(1, true, false, true).timeout
		if g.vehicles.size() > 0 or k > 80: break
	await get_tree().create_timer(8, true, false, true).timeout
	core.say("UP", "mode %s soldiers %d vehicles %s" % [g.cfg.mode, g.soldiers.size(), g.vehicles.map(func(v): return v.kind)])
	get_tree().paused = false
	var base = g.vehicles[0].global_position if g.vehicles.size() else Vector3.ZERO
	var Spy = load(core.dir_of("cage_probe").path_join("spy_kit.gd"))
	print("SPY loads ", Spy != null and Spy.can_instantiate(), " meet ret ", KH.get_script_method_list().filter(func(m): return m.name in ["meet", "put", "threat_of", "place_of", "before_setup"]).map(func(m): return [m.name, m.return.type, m.return.class_name]))
	var typed: Array[StringName] = [&"cage"]
	var none: Array[StringName] = []
	var HK = load("res://scripts/vehicles/hull_kit.gd"); var KA = load("res://scripts/vehicles/kit_armour.gd")
	core.say("FIG", "%s lives %s" % [t(HK.figures(29, typed)), KA.lives_of(&"cage")])
	var n := 0
	get_tree().paused = false
	var jobs := []
	for kind in [12, 7]:
		for what in ["fpv", "rpg", "mortar60", "side fpv"]:
			for made in ["bare", "cage"]: jobs.append([kind, what, made])
	for job in jobs:
		var counts := []
		for r in (3 if job[2] == "bare" else 8):
			var v = await hull(job[0], base + Vector3(14 * (n % 9) - 40, 0, 16 * (n / 9 % 6))); n += 1
			if v == null: continue
			if job[2] == "cage":
				var K = KH.new(); K.kind = 29; K.parts = typed; K.fig = HK.figures(29, typed); v.kit = K
			var shots := 0
			while not v.dead and shots < 25:
				shots += 1
				var P = null
				if job[1] == "mortar60":
					v.take_blast(60.0, v.global_position + Vector3(0, 3, 0.5), false, Vector3.ZERO, Vector3.ZERO); await get_tree().physics_frame; continue
				P = load("res://scripts/weapons/%s.gd" % ("rocket" if job[1] == "rpg" else "fpv_drone")).new(); g.add_child(P)
				var out = v.global_transform.basis.x
				var from = v.global_position + out * (4.0 if job[1] == "fpv" else 18.0) + Vector3(0, {"fpv": 16.0, "side fpv": 2.5, "rpg": 2.2}[job[1]], 0)
				if job[1] == "rpg": P.launch(g, null, 1 - v.team, from, (v.global_position + Vector3(0, 2.0, 0) - from).normalized(), 18.0)
				else: P.launch(g, null, 1 - v.team, from, v.global_position, 40.0, v)
				for w in 60:
					await get_tree().create_timer(0.1).timeout
					if not is_instance_valid(P) or v.dead: break
			counts.append(shots)
			if job[2] == "cage" and r == 0: print("SPY   first cage after: lives ", v.kit.lives if is_instance_valid(v) and v.kit else "-")
			if is_instance_valid(v): v.queue_free(); g.vehicles.erase(v)
		var sum := 0.0
		for x in counts: sum += x
		print("SPY RESULT kind ", job[0], " ", job[1], " ", job[2], ": ", counts, " average ", snapped(sum / maxf(1, counts.size()), 0.1))
	core.say("DONE", ""); get_tree().quit()
func tree(n, root, depth, most):
	if n == null: return
	var extra := ""
	if n is Node3D: extra = " at %s" % (root.global_transform.affine_inverse() * n.global_position).snapped(Vector3.ONE * 0.01)
	if n is MeshInstance3D and n.mesh:
		var b = (root.global_transform.affine_inverse() * n.global_transform) * n.mesh.get_aabb()
		extra += " box %s..%s surfaces %d" % [b.position.snapped(Vector3.ONE * 0.01), b.end.snapped(Vector3.ONE * 0.01), n.mesh.get_surface_count()]
	core.say("TREE", "  ".repeat(depth) + "%s (%s)%s" % [n.name, n.get_class(), extra])
	if depth < most: for c in n.get_children(): tree(c, root, depth + 1, most)
