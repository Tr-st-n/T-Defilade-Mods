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
	for kind in [5, 13, 21, 22]:
		for t in 2:
			var before = g.vehicles.duplicate()
			g._spawn_rts_vehicle(t, Vector3(kind * 9 - 140, 0, 60 - 120 * t), kind, null)
			for v in g.vehicles:
				if before.has(v): continue
				if v.get("aad"): 
					for f in ["reach", "reach_at", "range_of", "max_range"]: if v.aad.has_method(f) and v.aad.get_method_argument_count(f) == 0: print("MD t%d k%d aad.%s=%s" % [t, v.kind, f, v.aad.call(f)])
					print("MD t%d k%d spec reach %s lock %s" % [t, v.kind, v.aad.spec.get("reach"), v.aad.spec.get("lock")])
				for q in v.get_script().get_script_method_list():
					if ("range" in q.name or "reach" in q.name) and q.args.is_empty(): print("MD t%d k%d %s=%s" % [t, v.kind, q.name, v.call(q.name)])
				break
	for s in g.soldiers:
		if is_instance_valid(s) and s.get("manpads"): print("MD manpads reach %s" % s.manpads.reach()); break
	for p in ["vehicles/vehicle", "weapons/tank_gun", "vehicles/turret"]:
		if ResourceLoader.exists("res://scripts/%s.gd" % p):
			var c = load("res://scripts/%s.gd" % p)
			for q in c.get_property_list(): if q.usage & 4096 and (c.get(q.name) is float or c.get(q.name) is bool): print("MD static %s.%s=%s" % [p, q.name, c.get(q.name)])
	var SB = load("res://scripts/modes/skirmish_balance.gd")
	for n in ["gun_damage_k","gun_blast_k","grad_rearm_k","grad_spread_k","grad_reach_k","tos_reach_k","tos_damage_k","tow_reach_k","men_start_k","hull_build_k","rifle_build_k","fob_apart_k","supply_k","list_on","list3_on","economy_on"]: print("MD rule %s=%s" % [n, SB.call(n)])
	for v in g.vehicles: if is_instance_valid(v) and v.kind in [3, 13]: print("MD rule sight_k kind %d=%s" % [v.kind, SB.sight_k(v)])
	print("MD rule atgm=%s armour_k=%s" % [load("res://scripts/units/atgm_team.gd").hit_chance(), load("res://scripts/vehicles/front_reach.gd").armour_k()])
	for f in ["vehicles/grad_launcher.max_range","vehicles/bm13_launcher.bm_max_range","vehicles/tos_launcher.tos_max_range","vehicles/tos_launcher.tos_min_range","vehicles/heavy_artillery_launcher.heavy_max_range","vehicles/heavy_artillery_launcher.heavy_min_range","vehicles/howitzer_launcher.heavy_max_range","vehicles/scud_launcher.scud_max_range","weapons/mortar_bomb.max_range"]: print("MD reach %s=%s" % [f, load("res://scripts/%s.gd" % f.get_slice(".", 0)).call(f.get_slice(".", 1))])
	print("MD DONE"); get_tree().quit()
