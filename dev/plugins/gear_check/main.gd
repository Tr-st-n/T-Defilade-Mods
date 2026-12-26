extends Node
# Development only. Finds where the panel, orders and factories live in a running match.
var core
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func where(o, name):
	var out := []
	for v in o.get_script().get_script_property_list():
		if v.name.ends_with(".gd"): continue
		var x = o.get(v.name)
		if x is Object and is_instance_valid(x) and x.get_script() != null: out.append("%s=%s" % [v.name, x.get_script().resource_path.get_file()])
		elif x is Array and x.size() and x[0] is Object and is_instance_valid(x[0]) and x[0].get_script() != null: out.append("%s[%d]=%s" % [v.name, x.size(), x[0].get_script().resource_path.get_file()])
		elif x is Dictionary and x.size() and x.values()[0] is Object and is_instance_valid(x.values()[0]) and x.values()[0].get_script() != null: out.append("%s{%d}=%s" % [v.name, x.size(), x.values()[0].get_script().resource_path.get_file()])
	core.say("WHERE", "%s: %s" % [name, " ".join(out)])
func hull(g, kind, at, mask):
	var before = g.vehicles.duplicate()
	g._spawn_rts_vehicle(1 if kind == 12 else 0, at, kind, null); await get_tree().physics_frame
	for x in g.vehicles: if not before.has(x):
		if mask: get_node("/root").find_child("vehicle_gear", true, false).fit(x, mask)
		return x
func shoot(g, v, what, side):
	var D = {"fpv": "fpv_drone", "rpg": "rocket", "atgm": "hull_atgm", "shell": "shell", "mortar": "mortar_bomb", "arty": "heavy_artillery_shell"}
	var P = load("res://scripts/weapons/%s.gd" % D[what]).new(); g.add_child(P)
	var mid = v.global_position + Vector3(0, 1.9, 0)
	var from = mid + side * (30.0 if what != "fpv" else 14.0)
	var dir = (mid - from).normalized(); var foe = 1 - v.team
	match what:
		"fpv": P.launch(g, null, foe, from + Vector3(0, 10, 0), v.global_position, 40.0, v)
		"rpg", "atgm": P.launch(g, null, foe, from, dir, 30.0)
		"shell": P.launch(g, null, foe, from, dir)
		"mortar", "arty": P.launch(g, null, foe, v.global_position + Vector3(0, 30, 0), Vector3(0, -60, 0))
	for w in 80:
		await get_tree().create_timer(0.05).timeout
		if not is_instance_valid(P) or v.dead: break
	await get_tree().create_timer(0.1).timeout
func start(_c):
	await get_tree().create_timer(5).timeout
	var g = get_node("/root/Main"); var V = get_node("/root").find_child("vehicle_gear", true, false)
	var cfg = load("res://scripts/core/match_config.gd").new(); cfg.backdrop = false; cfg.mode = 4
	g._start_match(cfg)
	for k in 90:
		await get_tree().create_timer(1, true, false, true).timeout
		if g.vehicles.size() > 0: break
	await get_tree().create_timer(6, true, false, true).timeout
	get_tree().paused = false
	var base = g.vehicles[0].global_position; var n := 0
	for kind in [12, 7]:
		for what in ["fpv", "rpg", "atgm", "shell", "mortar", "arty"]:
			for mask in ([0, 1, 2] if what in ["fpv", "rpg", "atgm"] else [0, 3]):
				var v = await hull(g, kind, base + Vector3(16 * (n % 6) - 40, 0, 18 * (n / 6 % 5)), mask); n += 1
				if v == null: core.say("R", "no hull"); continue
				v.set_physics_process(false)
				var hp := [v.hp]; var side = v.global_transform.basis.x
				for i in 12:
					if v.dead: break
					await shoot(g, v, what, side); hp.append(roundi(v.hp))
					if V.worn.has(v): V.worn[v].cool = 0.0
				core.say("R", "kind %d %s gear %d: %s %s" % [v.kind, what, mask, hp, ("lives %s charges %d" % [V.worn[v].lives, V.worn[v].charges]) if V.worn.has(v) else ""])
				if is_instance_valid(v): g.vehicles.erase(v); v.queue_free()
	core.say("DONE", ""); get_tree().quit()
