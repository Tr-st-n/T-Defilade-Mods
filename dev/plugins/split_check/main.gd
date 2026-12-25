extends Node
# Development only. Starts a 4v4 Frontlines lobby and reports from the window and, if there is one, the battle's own process.
var core
var link
var lb
var was := {}
const SPLITS := ["res://scripts/core/mp_split.gd", "res://scripts/core/solo_split.gd"]
func t(s) -> String: return var_to_str(s).replace("\n", " ")
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func tick(): await get_tree().create_timer(0.3, true, false, true).timeout
func statics(when):
	for p in SPLITS:
		var s = load(p); var out := []
		for v in s.get_property_list():
			if v.name in ["script", "source_code"] or v.usage & PROPERTY_USAGE_CATEGORY or v.usage & PROPERTY_USAGE_GROUP: continue
			out.append("%s=%s" % [v.name, str(s.get(v.name)).left(60)])
		core.say("STAT", "%s %s: %s" % [when, p.get_file(), ", ".join(out)])
func hunt(v, path, depth, want, seen, out):
	if out.size() > 25: return
	if v is float or v is int:
		if want.has(int(v)): out.append("%s=%s" % [path, v])
	elif v is String:
		for w in want:
			if v.replace(",", "").replace(" ", "").contains(str(w)): out.append("%s='%s'" % [path, v.left(60)]); break
	elif v is Array or v is PackedFloat32Array or v is PackedFloat64Array or v is PackedInt32Array:
		if v.size() < 40 and depth < 8:
			for i in v.size(): hunt(v[i], "%s[%d]" % [path, i], depth + 1, want, seen, out)
	elif v is Dictionary:
		if v.size() < 60 and depth < 8:
			for key in v: hunt(v[key], "%s.%s" % [path, str(key).left(20)], depth + 1, want, seen, out)
	elif v is Object and is_instance_valid(v) and depth < 6 and v.get_script() != null and v != self and v != core:
		if seen.has(v.get_instance_id()): return
		seen[v.get_instance_id()] = true
		for q in v.get_script().get_script_property_list():
			if q.name.ends_with(".gd"): continue
			hunt(v.get(q.name), "%s/%s" % [path, q.name], depth + 1, want, seen, out)
func search(when):
	var text := FileAccess.get_file_as_string("user://dfl_battle.log")
	var rows = Array(text.split("\n")).filter(func(l): return l.contains("] child ") and l.contains(" money ["))
	if rows.is_empty(): return
	var want := []
	for w in rows[-1].get_slice(" money [", 1).get_slice("]", 0).split(","): want.append(int(w))
	var own := [want[0]]
	for item in [["own", own], ["fourth", [want[3]]]]:
		var out := []; var seen := {}
		var todo := [get_tree().root]
		while not todo.is_empty():
			var n = todo.pop_back(); todo.append_array(n.get_children())
			if n is Label and n.text != "": hunt(n.text, "LABEL " + str(n.get_path()).right(60), 0, item[1], seen, out)
			if n.get_script() != null: hunt(n, str(n.get_path()).right(40), 0, item[1], seen, out)
		for st in ["res://scripts/core/net.gd"]: hunt(load(st).get("session"), "session", 0, item[1], seen, out)
		core.say("HUNT", "%s %s wants %s: %s" % [when, item[0], item[1], out])
func look(g, when):
	if core._in_window and when.get_slice(" ", 1).to_int() in [130, 160, 190]: search(when)
	var net = load("res://scripts/core/net.gd").get("session")
	var war = g.campaign.war if g.get("campaign") != null else null
	var mv := {}
	for u in g.soldiers + g.vehicles:
		if not is_instance_valid(u): continue
		var key := "%s/%s" % [u.team, u.force]; mv.get_or_add(key, [0, 0]); mv[key][0] += 1
		var id = u.get_instance_id()
		if was.has(id) and was[id].distance_to(u.global_position) > 5: mv[key][1] += 1
		was[id] = u.global_position
	var eco = war.systems[0] if war != null and not war.systems.is_empty() else null
	var money := []
	if eco != null:
		for side in 2:
			for f in eco.purses(side): money.append(int(eco.amount(side, "supply", f)))
	core.say("LOOK", "%s pid %d mode %s paused %s host/client %s/%s forces %s ai %s eco %s money %s caps %s units %s" % [when, OS.get_process_id(), g.cfg.mode if g.cfg else "-", get_tree().paused, net.is_host(), net.is_client(), net.side_forces, net.ai_forces, eco.get_script().resource_path.get_file() if eco != null else "-", money, [0, 1].map(func(x): return range(4).map(func(f): return eco.cap_of(x, f) if eco.has_method("cap_of") else "-")) if eco != null and eco.purses(0) == 4 else "-", t(mv)])
func start(c):
	var g = get_node("/root/Main")
	if not core._in_window:
		core.say("CHILD", "args %s" % [OS.get_cmdline_args() + OS.get_cmdline_user_args()])
		statics("child")
		for k in 60:
			await get_tree().create_timer(10, true, false, true).timeout
			look(g, "child %ds" % (k * 10 + 10))
		return
	await get_tree().create_timer(5).timeout
	statics("before")
	var net = load("res://scripts/core/net.gd").get("session")
	var MS = load("res://scripts/core/match_seats.gd")
	var cfg = load("res://scripts/core/match_config.gd").new()
	var bots := {}
	for s in MS.seats(2, 4): if s != "w1": bots[s] = "experimental_frontal"
	cfg.mode = 10; cfg.page_sides = 2; cfg.page_seats = 4; cfg.side_seats = 4; cfg.seat_fill = true; cfg.seat_bots = bots
	cfg.mapgen = "W2-1C4T-R1H1W1-F-QJV20"; cfg.campaign_continue = false; cfg.backdrop = false
	MS.seat_session(net, MS.book(2, 4, {"w1": 1}, true, bots, true), "w1")
	var MP = load(SPLITS[0])
	var one = MP.ensure(g)
	if one == null: one = MP.i
	core.say("SPLIT", "forces %s; splitter %s; begin_test %s" % [net.side_forces, one, MP.get_script_method_list().filter(func(m): return m.name == "begin_test").map(func(m): return m.args.map(func(a): return [a.name, a.type]))])
	core.say("SPLIT", "-> %s" % one.begin_test(g, cfg, 24877, 0))
	for k in 20:
		await get_tree().create_timer(10, true, false, true).timeout
		look(g, "window %ds" % (k * 10 + 10))
		if k in [1, 8]: statics("running"); core.say("SPLIT", "_mp %s" % t(load(SPLITS[0])._mp).left(1500))
		if k >= 3: get_tree().paused = false
	core.say("SPLIT", "done"); get_tree().quit()
