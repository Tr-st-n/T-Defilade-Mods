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
	print("DR half %s" % g.arena.half)
	var before = g.soldiers.duplicate()
	for q in g.squads: print("DR squad ", q.get("team"), " ", q.members.map(func(x): return x.get("kind") if is_instance_valid(x) else -1) if q.get("members") != null else "?")
	var op = null
	for s in g.soldiers:
		for q in s.get_property_list(): if q.usage & 4096 and "drone" in q.name and s.get(q.name) is Object and is_instance_valid(s.get(q.name)): op = s.get(q.name)
	var at0 := Vector3(0, 0, -g.arena.half * 0.8)
	g._spawn_rts_man(0, at0, 6)
	for k in 20:
		await get_tree().create_timer(0.5).timeout
		for x in g.soldiers: if is_instance_valid(x) and x.drone_op != null: op = x.drone_op
		if op: break
	var n := {}
	for x in g.soldiers: if is_instance_valid(x): n[x.get("cls").kind if x.get("cls") else x.name] = 1
	print("DR ask men %d %s op %s" % [g.soldiers.size(), n, op])
	if op == null: print("DR no operator"); get_tree().quit(); return
	var from: Vector3 = op.body.global_position
	await get_tree().create_timer(4).timeout
	print("DR ask left ", op.drones_left, " state ", op.state)
	for v in g.vehicles.duplicate(): if is_instance_valid(v): print("DR ask cleared t%d k%d jam %s" % [v.team, v.kind, v.get("jammer")]); g.vehicles.erase(v); v.queue_free()
	for x in g.soldiers.duplicate(): if is_instance_valid(x) and x.team == 1: g.soldiers.erase(x); x.queue_free()
	await get_tree().create_timer(2).timeout
	var drones := []
	get_tree().node_added.connect(func(n): if n.get_script() and n.get_script().resource_path.get_file() == "fpv_drone.gd": drones.append(n))
	for far in [int(OS.get_environment("DF"))]:
		drones.clear(); op.drones_left = 4
		var ok = op.launch_at(from + Vector3(0, 0, far), 15.0, false); var w := 0.0; var best := 0.0; var last := 0.0; var log := []; var gone := 0.0; var ended := false; var air := 0.0
		while w < 230 and gone < 3 and is_instance_valid(op):
			for v in g.vehicles.duplicate(): if is_instance_valid(v): g.vehicles.erase(v); v.queue_free()
			await get_tree().physics_frame; w += get_physics_process_delta_time()
			var d = drones[0] if not drones.is_empty() else null
			if d == null: continue
			if not is_instance_valid(d): gone += get_physics_process_delta_time(); continue
			if d.live: air += get_physics_process_delta_time()
			last = d._life; best = maxf(best, Vector2(d.global_position.x - from.x, d.global_position.z - from.z).length())
			if log.size() < 8 and ((not d.live and not ended) or (d.live and Engine.get_physics_frames() % 300 == 0)):
				if not d.live:
					ended = true
					log.append("ended at %s, from %s" % [d.global_position, from])
				log.append("st%s h%.1f end[%s] note[%s] crash %s cause %s live %s opdead %s" % [d.state, d.global_position.y, d.ended_by, d.strike_note, d._crash, d.crash_cause, d.live, op.body.dead if is_instance_valid(op) else "gone"])
		print("DR ask AIR %.0fs %d ok %s made %d clock %.0f took %.0fs furthest %.0f m op state %s %s" % [air, far, ok, drones.size(), last, w, best, op.state if is_instance_valid(op) else -1, log])
		if is_instance_valid(op): op.stand_down(); await get_tree().create_timer(3).timeout
	print("DR DONE"); get_tree().quit()
