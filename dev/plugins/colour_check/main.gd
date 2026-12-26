extends Node
# Development only. The six a side lobby and its colours, on a fake Steam link.
var core
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func tick(): await get_tree().create_timer(0.3).timeout
func start(_c):
	await get_tree().create_timer(4).timeout
	var PC = load("res://scripts/core/player_colour.gd"); var MS = load("res://scripts/core/match_seats.gd")
	core.say("C", "ours in place: colours %s seats %s" % [PC.get("real") != null, MS.get("real") != null])
	for s in 2: core.say("C", str(range(6).map(func(f): return "%s %s %s" % [PC.seat_of(s, f), PC.word(s, f), PC.of(s, f).to_html(false)])))
	core.say("C", "game accent %s tape %s" % [load("res://scripts/core/game.gd").force_accent(0, 5).to_html(), PC.tape(1, 5, Color.BLACK).to_html()])
	var link = load(core.dir_of("colour_check").path_join("fake_link.gd")).new(); add_child(link)
	var NL = load("res://scripts/core/net_lobby.gd"); var lb = NL.get("i")
	if lb == null: lb = NL.new(); NL.set("i", lb)
	lb.setup(link)
	if lb.get_parent() == null: add_child(lb)
	await tick(); lb.host(false); await tick(); await tick()
	if not core.plugins.has("four_v_four"):
		lb.step_front_seats(); await tick(); await tick()
		core.say("C", "unmodded: seats %s colour_at %s offered %s mine %s" % [lb.seats_now(), lb.seats_now().map(func(s): return lb.colour_at(s)), lb.colours_offered(), lb.my_colour()]); get_tree().quit(); return
	var plug = core.plugins["four_v_four"].node; core.get_node("matching").fit(lb); core.say("C", "lobby fitted %s" % plug._fit(lb, "front_lobby.gd"))
	var sess = load("res://scripts/core/net.gd").get("session"); var fr := []
	for k in 6: await tick(); plug.watch(lb, sess); fr.append("%d a side limit %s peers %s %s" % [lb.front_seats(), link.limit, sess.max_peers, link.data["game"]]); lb.step_front_seats()
	core.say("C", "frontlines %s" % [fr])
	while lb.front_seats() != 6: lb.step_front_seats(); await tick()
	core.say("C", "signals %s" % [link.get_signal_list().map(func(g): return [g.name, link.get_signal_connection_list(g.name).size()]).filter(func(g): return g[1] > 0)])
	core.say("C", "seats %s" % [lb.seats_now()])
	for seat in ["w1", "w6", "e1", "e6"]:
		lb.take_seat(seat); await get_tree().create_timer(1.5).timeout; var row := []
		await tick()
		for k in 8: row.append("%s/%s" % [PC.palette_word(lb.my_colour()), PC.palette_word(lb.colour_at(seat))]); lb.step_my_colour(1); await tick()
		core.say("C", "in %s (%s), stepping: %s colours %s" % [seat, lb.my_seat(), row, link.data.get("colours")])
	for n in ["9", "10", "11"]: link.set_member_data(lb.lobby, "colour", n); await tick(); await tick(); core.say("C", "says %s in %s: colour_at %s my %s worn_but w2 %s colours %s" % [n, lb.my_seat(), lb.colour_at(lb.my_seat()), lb.my_colour(), lb._worn_but("w2"), lb.colours])
	lb.take_seat("w1"); await get_tree().create_timer(1.5).timeout; core.say("C", "moved west: my %s shown %s" % [PC.palette_word(lb.my_colour()), PC.palette_word(lb.colour_at("w1"))])
	link.friend = 76561190000000002; lb.members = {}; link.friend_data = {"want": "w3", "colour": "2"}; link.set_member_data(0, "colour", "1"); link.lobby_data_update.emit(1, link.ID, link.friend); await get_tree().create_timer(1.5).timeout
	core.say("C", "me w1 green, friend: seats %s colours %s" % [lb.seats.keys().filter(func(k): return lb.seats[k]).map(func(k): return k), link.data["colours"]])
	link.friend_data["colour"] = "1"; link.lobby_data_update.emit(1, link.ID, link.friend); await get_tree().create_timer(1.0).timeout
	core.say("C", "friend wants green too: %s" % link.data["colours"]); PC.picked = lb.colours; core.say("C", "in a match: %s" % [range(6).map(func(f): return PC.word(0, f))]); PC.picked = {}
	lb.step_my_colour(1); await tick(); core.say("C", "I step on: %s" % link.data["colours"])
	core.say("C", "all seats: %s" % [lb.seats_now().map(func(s): return PC.palette_word(lb.colour_at(s)))])
	var R = load("res://scripts/modes/rts_lobby.gd"); lb.set_map_word("SKIRMISH RTS", true); await tick(); var lays := []
	for k in 9: lays.append("%s limit %s" % [MS.word(R.layout(lb).x, R.layout(lb).y), link.limit]); R.step_layout(lb); await tick()
	core.say("C", "skirmish %s" % [lays])
	core.say("DONE", ""); get_tree().quit()
