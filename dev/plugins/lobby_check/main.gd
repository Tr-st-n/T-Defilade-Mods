extends Node
# Development only. Runs the game's lobby code on a fake Steam link.
var core
var lb
var link
var MS
var bad := 0
const G := "experimental_frontal"
func t(s) -> String: return var_to_str(s).replace("\n", " ")
func early(c) -> void:
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func tick(): await get_tree().create_timer(0.3).timeout
func check(what, ok):
	if not ok: bad += 1
	core.say("CHECK", "%s %s" % ["PASS" if ok else "FAIL", what])
func same(a, b) -> bool:
	return a.keys().all(func(k): return b.has(k) and str(a[k]) == str(b[k]) or (a[k] is Dictionary and a[k] == b.get(k))) and a.size() == b.size()
func start(c) -> void:
	await get_tree().create_timer(5).timeout
	MS = load("res://scripts/core/match_seats.gd")
	var R = load("res://scripts/modes/rts_lobby.gd")
	# our rules against the game's own, on 3v3 inputs: play them with ours on four seats, with the fourth left empty
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var six = ["w1", "w2", "w3", "e1", "e2", "e3"]
	var diff := 0
	for i in 400:
		var people := {}; var bots := {}
		for s in six:
			var r := rng.randi_range(0, 3)
			if r == 1: people[s] = 100 + i
			if r == 2 or (r == 1 and rng.randf() < 0.3): bots[s] = G
		var hand := rng.randf() < 0.5
		if people.is_empty() and bots.is_empty() and not hand: continue
		var a = MS.real.book(2, 3, people, rng.randf() < 0.5, bots, hand)
		var b = MS.book(2, 4, people, false, bots, hand)
		if not same(a, b):
			diff += 1
			if diff < 4: core.say("DIFF", "people %s bots %s hand %s\n  game %s\n  ours %s" % [people, bots, hand, t(a), t(b)])
	check("book agrees with the game's own on 400 random 3v3 lobbies (%d differ)" % diff, diff == 0)
	link = load(core.dir_of("lobby_check").path_join("fake_link.gd")).new(); add_child(link)
	lb = load("res://scripts/core/net_lobby.gd").new(); lb.setup(link); if lb.get_parent() == null: add_child(lb)
	await tick(); lb.host(false); await tick(); await tick()
	var plug = core.plugins["four_v_four"].node
	var sess = load("res://scripts/core/net.gd").get("session")
	var matching = core.get_node("matching")
	matching.fit(lb); matching.tell(lb)
	check("lobby fitted", plug._fit(lb, "front_lobby.gd") and lb.dfl_matching == matching)
	check("our list is in the lobby: %s" % link.mdata.get("dfl"), '"four_v_four"' in str(link.mdata.get("dfl")))
	var fr := []
	for k in 6:
		plug.watch(lb, sess); await tick()
		fr.append("%d:%d:%s" % [lb.front_seats(), link.limit, link.data["game"]]); lb.step_front_seats(); await tick()
	check("Frontlines goes 2 to 6 a side and back: %s" % t(fr), fr == ["2:4:defilade", "3:6:defilade", "4:8:defilade_4v4_plugin", "5:10:defilade_4v4_plugin", "6:12:defilade_4v4_plugin", "2:4:defilade"])
	while lb.front_seats() != 4: lb.step_front_seats(); await tick()
	var FB = load("res://scripts/logistics/front_bots.gd")
	for side in 2:
		for k in 6:
			if FB.bots_on(lb, side) < 3 + side: FB.step_bots(lb, side); await tick()
	lb.set_ready(true); await tick()
	var good = JSON.parse_string(link.mdata["dfl"]); link.friend = 76561190000000002
	var other = good.duplicate(); other["four_v_four"] = "0.0.1 abc"
	for c2 in [["no list", "", "needs the"], ["garbage", "[1,{", "needs the"], ["wrong type", '{"four_v_four":5}', "different files"], ["too long", "x".repeat(9000), "needs the"], ["old version", JSON.stringify(other), "different files"], ["same", link.mdata["dfl"], ""]]:
		link.friend_data = {"dfl": c2[1]}
		var why: String = matching.mismatch(lb)
		check("friend with %s: '%s'" % [c2[0], why], (c2[2] in why and why != "") if c2[2] != "" else why == "")
	link.friend_data = {}
	check("the lobby itself refuses: '%s'" % lb.can_start(), lb.can_start() != "")
	while lb.front_seats() != 2: lb.step_front_seats(); await tick()
	check("2v2 doesn't ask for it", matching.mismatch(lb) == "")
	link.friend = 0; while lb.front_seats() != 4: lb.step_front_seats(); await tick()
	check("Frontlines with seven bots can start '%s'" % lb.can_start(), lb.can_start() == "" and str(FB.book(lb).forces) == "[4, 4]")
	plug.watch(lb, sess)
	lb.set_map_word("SKIRMISH RTS", true); await tick()
	var lays := []
	for k in 10: lays.append("%s:%s" % [link.data.get("slay", "-"), link.limit]); R.step_layout(lb); await tick()
	core.say("RTS", t(lays))
	R.set_layout(lb, Vector2i(2, 4)); await tick()
	check("lobby takes 4v4", R.layout(lb) == Vector2i(2, 4))
	check("eight seats: %s" % t(lb.seats_now()), lb.seats_now().size() == 8)
	check("Steam lobby for eight: %s" % link.limit, link.limit == 8)
	check("won't start with an empty side: %s" % lb.can_start(), lb.can_start() != "")
	for side in [0, 1]:
		for k in 12:
			if R.bots_on(lb, side) == 3 + side: break
			R.step_bots(lb, side); await tick()
	core.say("RTS", "sbot=%s limit=%s" % [link.data.get("sbot"), link.limit])
	var b = R.book(lb)
	core.say("RTS", t(b))
	check("seven bots, four armies a side", str(b.forces) == "[4, 4]" and str(b.ai) == "[14, 15]")
	lb.set_ready(true); await tick()
	check("can start: '%s'" % lb.can_start(), lb.can_start() == "")
	core.say("NET", "max_peers before %s" % sess.max_peers)
	plug.watch(lb, sess); await tick()
	check("4v4 lobby is unlisted, for 7 joiners", link.data["game"] == "defilade_4v4_plugin" and sess.max_peers == 7)
	check("still a working lobby: %s" % lb.can_start(), lb.in_lobby() and lb.can_start() == "" and R.layout(lb) == Vector2i(2, 4))
	if not FileAccess.file_exists(core.dir_of("lobby_check").path_join("MATCH")):
		R.set_layout(lb, Vector2i(2, 3)); await tick(); plug.watch(lb, sess); await tick()
		check("3v3 is listed again, limit %s" % link.limit, link.data["game"] == "defilade" and link.limit == 6)
	core.say("RTS", "rows %s" % t(R.rows(lb).map(func(r): return r[0])))
	if OS.get_cmdline_user_args().has("match") or FileAccess.file_exists(core.dir_of("lobby_check").path_join("MATCH")):
		await play(R); return
	lb.take_seat("e4"); await tick(); core.say("RTS", "seat now %s" % lb.my_seat())
	core.say("research", "done, %d failed" % bad)
	get_tree().quit()

func play(R):
	var g = get_node("/root/Main")
	core.say("GAMEVARS", ", ".join(g.get_script().get_script_property_list().filter(func(v): return RegEx.create_from_string("(?i)^(soldiers|men|squads|vehicles|hulls|fobs?|bases|posts|team|commander|generals|units|net|session|state|rts|match|alive|hq|sup|econ|supply)").search(v.name)).map(func(v): return v.name)))
	var net = load("res://scripts/core/net.gd").get("session")
	core.say("MATCH", "session there %s, begin_lobby args %s" % [net != null, R.get_script_method_list().filter(func(m): return m.name in ["begin_lobby", "lobby_config"]).map(func(m): return [m.name, m.args.map(func(a): return a.name), m.return.type])])
	if net: MS.seat_session(net, R.book(lb), "w1"); core.say("MATCH", "forces %s ai %s my %s/%s bots %s" % [net.side_forces, net.ai_forces, net.my_team, net.my_force, t(load("res://scripts/logistics/rts_seat.gd").bots)])
	R.begin_lobby(g, lb, false)
	var RS = load("res://scripts/logistics/rts_seat.gd")
	var was := {}
	for k in 20:
		await get_tree().create_timer(10).timeout
		if g.get("soldiers") == null or g.soldiers.is_empty(): continue
		if k == 2:
			core.say("MATCH", "session forces=%s ai=%s bots=%s" % [net.side_forces, net.ai_forces, t(RS.bots)])
			for v in g.get_script().get_script_property_list():
				if RegEx.create_from_string("(?i)pause|hold|wait|freeze|prep|started|running").search(v.name) and v.type in [TYPE_BOOL, TYPE_FLOAT, TYPE_INT]: core.say("STATE", "%s=%s" % [v.name, g.get(v.name)])
		var moved := {}
		for u in g.soldiers + g.vehicles:
			if not is_instance_valid(u): continue
			var key := "%s/%s" % [u.team, u.force]
			var id = u.get_instance_id()
			moved.get_or_add(key, [0, 0]); moved[key][0] += 1
			if was.has(id) and was[id].distance_to(u.global_position) > 1.0: moved[key][1] += 1
			was[id] = u.global_position
		var keys = moved.keys(); keys.sort()
		core.say("MATCH", "%ds paused=%s scale=%s  army: units/moved  %s" % [k * 10 + 10, get_tree().paused, Engine.time_scale, "  ".join(keys.map(func(x): return "%s: %d/%d" % [x, moved[x][0], moved[x][1]]))])
		if k == 5: core.say("MATCH", "unpausing"); get_tree().paused = false
	core.say("research", "done"); get_tree().quit()

func census(g) -> String:
	var out := []
	for v in g.get_script().get_script_property_list():
		if v.type != TYPE_ARRAY: continue
		var a = g.get(v.name)
		if a.is_empty() or a.size() < 2: continue
		var n := {}
		for x in a:
			if not is_instance_valid(x) if x is Object else true: continue
			var tm = x.get("team"); var fo = x.get("force")
			if tm == null: continue
			var key = "%s/%s" % [tm, fo]; n[key] = n.get(key, 0) + 1
		if not n.is_empty(): out.append("%s %s" % [v.name, n])
	return " | ".join(out).left(800)
