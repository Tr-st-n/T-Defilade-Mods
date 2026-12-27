extends Node
# Shoulder-fired missiles alone against each helicopter, at set distances.
var core; var g; var used := {}; var ends := []; var shots := 0
const NAME := {6: "HIND", 31: "KA-52", 15: "APACHE", 16: "BLACKHAWK"}
const END := ["none", "hit", "near", "flare", "lost", "ground", "self"]
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func wait(s): await get_tree().create_timer(s).timeout
func gunner(team, at):
	for k in 6:
		for x in g.soldiers:
			if is_instance_valid(x) and not x.dead and x.team == team and x.manpads != null and not used.has(x): used[x] = true; return x
		g._spawn_rts_man(team, at, 13); await wait(0.6)
	return null
func start(_c):
	await get_tree().create_timer(5).timeout
	g = get_node("/root/Main")
	var cfg = load("res://scripts/core/match_config.gd").new(); cfg.backdrop = false; cfg.mode = 4
	g._start_match(cfg)
	for k in 90:
		await get_tree().create_timer(1, true, false, true).timeout
		if g.vehicles.size() > 0: break
	await get_tree().create_timer(6, true, false, true).timeout
	get_tree().paused = false
	Engine.physics_ticks_per_second *= 3; Engine.max_physics_steps_per_frame = 24; Engine.time_scale = 3.0
	var SM = load("res://scripts/weapons/sam_missile.gd")
	get_tree().node_added.connect(func(n):
		if n.get_script() == SM: shots += 1; n.ended.connect(func(_a = null, _b = null, _c2 = null): ends.append(END[n.end])))
	var home := {}
	for v in g.vehicles: if not home.has(v.team): home[v.team] = v.global_position
	var sam: bool = OS.get_environment("HDEF") == "sam"
	for far in [150, 220, 300]:
		for kind in NAME:
			for r in 4:
				var foe = 1 if kind in [6, 31] else 0; var team = 1 - foe
				var to = (home[foe] - home[team]).normalized(); var mid = home[team].lerp(home[foe], 0.15)
				var men := []
				for i in (0 if sam else 2):
					var m = await gunner(team, mid)
					if m: m.global_position = mid + Vector3(i * 5, 0.5, 0); men.append(m)
				if men.size() < 2 and not sam: print("HM no gunners"); continue
				# nobody else on their side has a launcher
				for x in g.soldiers: if is_instance_valid(x) and x.team == team and x.manpads != null and not x in men: x.global_position = home[team] - to * 400
				for x in g.soldiers: if is_instance_valid(x) and x.team == team and not x in men: x.global_position = home[team] - to * 400
				for v in g.vehicles: if is_instance_valid(v) and v.team == team: v.global_position = home[team] - to * 420
				var aa = null
				if sam:
					var before = g.vehicles.duplicate(); g._spawn_rts_vehicle(team, mid, 13, null); await get_tree().physics_frame
					for v in g.vehicles: if not before.has(v): aa = v
				await wait(2.5)
				var h = g.spawn_helicopter(foe, mid + to * (far + 50), -to, kind)
				if h == null: print("HM no heli"); continue
				h.global_position = mid + to * (far + 50)
				h.order_to(mid + to * far); var up := 0.0
				while up < 25 and is_instance_valid(h) and h.global_position.y < 12: await get_tree().physics_frame; up += get_physics_process_delta_time()
				if up >= 25: print("HM never took off"); h.queue_free(); g.vehicles.erase(h); continue
				h.order_to(mid + to * far)
				shots = 0; ends = []; var hp0 = h.hp; var t := 0.0; var first := -1.0; var first_d := -1; var near := 9999.0; var dead_t := -1.0; var drops := []; var was: float = h.hp
				while t < 35 and is_instance_valid(h):
					await get_tree().physics_frame; t += get_physics_process_delta_time()
					var d = h.global_position.distance_to(mid); near = minf(near, d)
					if aa and "rounds_fired" in aa.aad: shots = aa.aad.rounds_fired
					if first < 0 and shots > 0: first = t; first_d = roundi(d)
					if h.hp < was - 1.0:
						var close := []
						for x in g.vehicles + g.soldiers: if is_instance_valid(x) and x.team == team and not x.get("dead") and x.global_position.distance_to(h.global_position) < 260: close.append("%s@%d" % [x.name, x.global_position.distance_to(h.global_position)])
						if drops.size() < 4: drops.append("%.1fs -%d %s near %s" % [t, was - h.hp, h.get("hit_by"), close.slice(0, 5)])
						was = h.hp
					if h.dead: dead_t = t; break
				await wait(2)
				print("HM %s at %d | first shot %.1fs %dm | shots %d ends %s | hp %d>%d | dead %.1fs | nearest %d gunners left %d high %d" % [NAME[kind], far, first, first_d, shots, ",".join(ends), hp0, h.hp if is_instance_valid(h) else -1, dead_t, near, men.filter(func(m): return is_instance_valid(m) and not m.dead).size(), h.global_position.y if is_instance_valid(h) else -1])
				if not drops.is_empty(): print("HM   hurt: %s" % [drops])
				if is_instance_valid(h): g.vehicles.erase(h); h.queue_free()
				if is_instance_valid(aa): g.vehicles.erase(aa); aa.queue_free()
				for m in men: if is_instance_valid(m): m.global_position = home[team] - to * 400
	print("HM DONE"); get_tree().quit()
