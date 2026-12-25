extends Node
var core
var link
var lb
func t(s) -> String: return var_to_str(s).replace("\n", " ")
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
	print("steam gone: ", not Engine.has_singleton("Steam"))
func needs_match(_l): return false
func tick(): await get_tree().create_timer(0.3).timeout
func show(what):
	core.say("P", "%s: flay=%s front_seats=%s seats=%s limit=%s ai_seats=%s can_start='%s'" % [what, link.data.get("flay"), lb.front_seats(), t(lb.seats_now()), link.limit, t(lb.ai_seats()), lb.can_start()])
func per_army(a) -> Dictionary:
	var n := {}
	for x in a:
		if x is Object and not is_instance_valid(x): continue
		var tm = null; var fo = null
		if x is Object: tm = x.get("team") if x.get("team") != null else x.get("side"); fo = x.get("force")
		elif x is Dictionary: tm = x.get("team", x.get("side")); fo = x.get("force")
		if tm == null or fo == null: continue
		var key = "%s/%s" % [tm, fo]; n[key] = n.get(key, 0) + 1
	return n
func census(o, name):
	var out := []
	for v in o.get_script().get_script_property_list():
		if v.type != TYPE_ARRAY and v.type != TYPE_DICTIONARY: continue
		var a = o.get(v.name)
		if a == null or a.is_empty(): continue
		var n = per_army(a if a is Array else a.values())
		if not n.is_empty(): out.append("%s %s" % [v.name, t(n)])
	core.say("CENSUS", "%s: %s" % [name, " | ".join(out).left(1500)])
func look(g, net, when):
	var c2 = g.get("campaign")
	var w = c2.get("war") if c2 != null else null
	var FB = load("res://scripts/logistics/front_bots.gd")
	var a = "session %s forces %s ai %s humans %s seat_bots %s place %s max %s" % [[net.is_host(), net.is_client()], net.side_forces, net.ai_forces, net.human_sides, t(net.seat_bots), t(net.seat_place), net.max_peers]
	var b = "" if w == null else " | war humans %s mask %s/%s beside %s/%s bot01 %s buys01 %s buys10 %s %s" % [w.human_sides, FB.mask(0), FB.mask(1), FB.beside(0), FB.beside(1), FB.is_bot(0, 1), w.ai_buys_for(0, 1), w.ai_buys_for(1, 0), t(per_army(w.units))]
	core.say("S", "%s: mode %s paused %s %s%s" % [when, g.cfg.mode if g.cfg else "-", get_tree().paused, a, b])
var was := {}
func start(c):
	await get_tree().create_timer(5).timeout
	var g = get_node("/root/Main")
	var net = load("res://scripts/core/net.gd").get("session")
	var NL = load("res://scripts/core/net_lobby.gd")
	link = load(core.dir_of("ally_check").path_join("fake_link.gd")).new(); add_child(link)
	core.say("P", "i before: %s" % NL.get("i"))
	lb = NL.get("i")
	if lb == null: lb = NL.new(); NL.set("i", lb)
	lb.setup(link)
	if lb.get_parent() == null: add_child(lb)
	await tick(); lb.host(false); await tick(); await tick()
	while lb.front_seats() != 3: lb.step_front_seats(); await tick()
	var FB = load("res://scripts/logistics/front_bots.gd")
	for side in 2:
		for k in 6:
			if FB.bots_on(lb, side) < 3 - 1 + side: FB.step_bots(lb, side); await tick()
	lb.set_ready(true); await tick()
	core.say("P", "signals %s" % t(lb.get_script().get_script_signal_list().map(func(x): return x.name)))
	core.say("P", "can start '%s', connected %s" % [lb.can_start(), t(lb.get_signal_list().filter(func(x): return not lb.get_signal_connection_list(x.name).is_empty()).map(func(x): return x.name))])
	look(g, net, "before")
	core.say("P", "start -> '%s'" % lb.start())
	for k in 40:
		await get_tree().create_timer(5).timeout
		if k == 1 and (g.cfg == null or g.cfg.mode != 10): core.say("P", "calling _lobby_starting"); g.net_game._lobby_starting()
		if k < 8 or k % 5 == 0 or k == 39: look(g, net, "%ds" % (k * 5 + 5))
		if k > 5 and k % 6 == 0:
			var mv := {}
			for u in g.soldiers + g.vehicles:
				if not is_instance_valid(u): continue
				var key := "%s/%s" % [u.team, u.force]; mv.get_or_add(key, [0, 0]); mv[key][0] += 1
				var id = u.get_instance_id()
				if was.has(id) and was[id].distance_to(u.global_position) > 5: mv[key][1] += 1
				was[id] = u.global_position
			var wr = g.campaign.war
			core.say("MINE", "money %s, buys 0/0 %s, units %s" % [wr.systems[0].amount(0, "supply", 0), wr.ai_buys_for(0, 0), wr.units.filter(func(u): return u.side == 0 and u.force == 0).map(func(u): return "%s order %s by player %s full %s op %s" % [u.label, u.order, u.player_order, u.full_control, u.op_role])])
			core.say("MOVE", "%ds units/moved %s" % [k * 5 + 5, t(mv)])
		if k == 8:
			var wq = g.campaign.war
			var mine = wq.units.filter(func(u): return u.side == 0 and u.force == 0)[0]
			var bot = wq.units.filter(func(u): return u.side == 0 and u.force == 1)[0]
			for f in 2:
				var nu = wq.add_unit_def(0, 0, mine.pos + Vector2(20, 20), 0.0); 
				if nu == null: nu = wq.units[-1]
				if nu is int: nu = wq.unit(nu)
				nu.force = f; nu.label = "NEW%d" % f
			await get_tree().create_timer(0.5).timeout
			for u in wq.units: if str(u.label).begins_with("NEW") or u == mine or u == bot: core.say("MARK", "%s army %d: player's %s" % [u.label, u.force, u.full_control])
			core.say("MARK", "enemy marks %s" % t(wq.units.filter(func(u): return u.side == 1).map(func(u): return u.full_control)))
		if k >= 3: get_tree().paused = false
	for f in 3: core.say("ECO", "0/%d supply %s" % [f, g.campaign.war.systems[0].amount(0, "supply", f)])
	core.say("P", "done"); get_tree().quit()
