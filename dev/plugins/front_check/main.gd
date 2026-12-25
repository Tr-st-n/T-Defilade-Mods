extends Node
var core
var link
var lb
func t(s) -> String: return var_to_str(s).replace("\n", " ")
func early(c): core = c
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
func start(c):
	await get_tree().create_timer(5).timeout
	var per := int(FileAccess.get_file_as_string(core.dir_of("front_check").path_join("PER")))
	var MS = load("res://scripts/core/match_seats.gd")
	var MC = load("res://scripts/core/match_config.gd")
	var g = get_node("/root/Main")
	var net = load("res://scripts/core/net.gd").get("session")
	core.say("P", "modes %s" % t(MC.get_script_constant_map().Mode))
	var cfg = MC.new()
	var bots := {}
	for s in MS.seats(2, per): if s != "w1": bots[s] = "experimental_frontal"
	cfg.mode = 10; cfg.page_sides = 2; cfg.page_seats = per; cfg.side_seats = per; cfg.seat_fill = true; cfg.seat_bots = bots
	cfg.mapgen = "W2-1C4T-R1H1W1-F-QJV20"; cfg.campaign_continue = false
	for v in cfg.get_script().get_script_property_list():
		if v.name.begins_with("campaign") or v.name in ["style", "teams", "third_side", "backdrop"]: core.say("CFG", "%s=%s" % [v.name, cfg.get(v.name)])
	cfg.backdrop = false
	if net: MS.seat_session(net, MS.book(2, per, {"w1": 1}, true, bots, true), "w1")
	core.say("P", "starting %d a side" % per)
	g._start_match(cfg)
	for k in 18:
		await get_tree().create_timer(10).timeout
		if k == 5: get_tree().paused = false
		core.say("T", "%ds mode %s paused %s forces %s ai %s" % [k * 10 + 10, g.cfg.mode, get_tree().paused, net.side_forces, net.ai_forces])
		if k in [4, 9, 13, 17]:
			census(g, "game")
			for v in g.get_script().get_script_property_list():
				var o = g.get(v.name)
				if o is Object and is_instance_valid(o) and o.get_script() != null and RegEx.create_from_string("(?i)campaign|front|war|econ").search(str(o.get_script().resource_path)):
					census(o, "%s (%s)" % [v.name, o.get_script().resource_path.get_file()])
	core.say("P", "done"); get_tree().quit()
