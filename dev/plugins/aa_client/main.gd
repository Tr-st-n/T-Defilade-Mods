extends Node
# Development only. A Frontlines battle runs in its own process and the window is a client of it, as a friend would be.
# Buys tanks with gear from the window and reports what both sides make of it.
var core
var seen := {}
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func wait(s): await get_tree().create_timer(s, true, false, true).timeout
func B(): return core.plugins.better_aa.node
func watch(g, who):
	var JB = load("res://scripts/weapons/jdam_bomb.gd"); var SM = load("res://scripts/weapons/sam_missile.gd")
	get_tree().node_added.connect(func(n):
		if n.get_script() == JB: bomb(n, who)
		if n.get_script() == SM: await wait(0.4); if is_instance_valid(n): core.say("J", "%s missile type %d cosmetic %s v_max %s life %s" % [who, n.type, n.net_cosmetic, n._s.v_max, n._s.life]))
func bomb(n, who):
	await wait(0.3); if not is_instance_valid(n): return
	core.say("J", "%s sees guided bomb, cosmetic %s" % [who, n.net_cosmetic]); var y: float = n.global_position.y
	if who == "host" and randf() < 0.75:
		await wait(1.0)
		var g = get_node("/root/Main"); var CP = load("res://scripts/weapons/cram_prey.gd")
		if is_instance_valid(n) and n.live:
			var nr = CP.near(g, 1 - n.team, AABB(n.global_position - Vector3.ONE * 6, Vector3.ONE * 12), 0.02)
			if nr == null: core.say("J", "NR null")
			else: core.say("J", "NR %s" % [nr.get_script().get_script_property_list().filter(func(q): return not q.name.ends_with(".gd")).map(func(q): return [q.name, str(nr.get(q.name)).left(80)])])
			for x in B()._bombs: if x.bomb == n: B()._down(x); core.say("J", "host shot one down at height %d" % n.global_position.y)
	while is_instance_valid(n) and n.live: y = n.global_position.y; await get_tree().physics_frame
	core.say("J", "%s guided bomb ended at height %d" % [who, y])
func report(g, who):
	core.say("J", "%s RANGES tank %s grad %s gun %s tos %s mortar %s rules %s/%s" % [who, load("res://scripts/vehicles/vehicle.gd").tank_hull_reach(), load("res://scripts/vehicles/grad_launcher.gd").max_range(), load("res://scripts/vehicles/heavy_artillery_launcher.gd").heavy_max_range(), load("res://scripts/vehicles/tos_launcher.gd").tos_max_range(), load("res://scripts/weapons/mortar_bomb.gd").max_range(), load("res://scripts/modes/skirmish_balance.gd").on, load("res://scripts/modes/skirmish_balance.gd").economy])
	for v in g.vehicles:
		if is_instance_valid(v) and v.get("aad") != null: core.say("J", "%s %s dead %s rounds %d reach %s lay %.2f/%.2f turret %.2f fired %d" % [who, v.aad.spec.name, v.dead, v.aad.rounds, v.aad.spec.reach, v.aad._yaw, v.aad._pitch, v.aad._turret.rotation.y if v.aad._turret else -9.0, v.aad.fired + (v.aad.rounds_fired + v.aad.cosmetic_rounds() if "rounds_fired" in v.aad else 0)])
func fight(g):
	var net = load("res://scripts/core/net.gd").get("session")
	for k in 200: await wait(1); if net.has_live_clients() and g.vehicles.size() > 1: break
	await wait(25)
	var at = g.vehicles[0].global_position; var out := []
	for t in 2: g._spawn_rts_vehicle(t, at + Vector3(40 * t + 15, 0, 30), 13, null)
	await wait(4); report(g, "host")
	for r in 8:
		for t in 2:
			for v in g.vehicles: if v.get("aad") != null and not v.dead: v.hp = 99999
			var J = g.spawn_jet(t, at + Vector3(20, 0, 60) + (at - Vector3.ZERO).normalized() * 90.0, r + 1)
			if J != null and r % 2 == 0: J.bomb_run(r + 1)
		await wait(14); report(g, "host"); core.say("J", "host stopped %d" % B().stopped)
func start(_c):
	var g = get_node("/root/Main")
	if not core._in_window:
		watch(g, "host"); fight(g)
		return
	await wait(5)
	var net = load("res://scripts/core/net.gd").get("session")
	var MS = load("res://scripts/core/match_seats.gd"); var cfg = load("res://scripts/core/match_config.gd").new(); var bots := {}
	for s in MS.seats(2, 2): if s != "w1": bots[s] = "experimental_frontal"
	cfg.mode = 10; cfg.page_sides = 2; cfg.page_seats = 2; cfg.side_seats = 2; cfg.seat_fill = true; cfg.seat_bots = bots
	cfg.mapgen = "W2-1C4T-R1H1W1-F-QJV20"; cfg.campaign_continue = false; cfg.backdrop = false
	MS.seat_session(net, MS.book(2, 2, {"w1": 1}, true, bots, true), "w1")
	var MP = load("res://scripts/core/mp_split.gd"); var one = MP.ensure(g)
	if one == null: one = MP.i
	one.begin_test(g, cfg, 24877, 0)
	for k in 200:
		await wait(1)
		if net.is_client() and g.vehicles.size() > 1 and g.command != null: break
	await wait(5); get_tree().paused = false; watch(g, "window")
	core.say("J", "window is client %s" % net.is_client())
	for k in 16: await wait(10); report(g, "window")
	core.say("J", "DONE"); get_tree().quit()
