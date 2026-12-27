extends Node
var core
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func wait(s): await get_tree().create_timer(s, true, false, true).timeout
var was := ""
var fixes := 0
var adds := 0
func fix(n):
	if core._in_window: return
	var g = get_node_or_null("/root/Main"); var N = load("res://scripts/core/net.gd").get("session")
	if g == null or N == null or N.my_team < 0: return
	adds += 1
	if adds == 1: core.say("R", "first node after seating: %s player %s mode %s host %s" % [n.get_path(), g.player_team, g.cfg.mode if g.cfg else null, N.is_host()])
	if g.player_team != N.my_team and OS.get_environment("FIX") == "1":
		fixes += 1; core.say("R", "fix %d at node %d %s, units %d vehicles %d host %s" % [fixes, adds, n.get_path(), g.units.size() if "units" in g else -1, g.vehicles.size(), N.is_host()]); g.player_team = N.my_team; g.player_force = N.my_force
func _process(_d):
	var g = get_node_or_null("/root/Main"); var N = load("res://scripts/core/net.gd").get("session")
	if g == null or N == null: return
	var now := "player %s/%s net %s/%s team_of %s host %s live %s vehicles %s command %s seat %s" % [g.player_team, g.player_force, N.my_team, N.my_force, N.team_of, N.is_host(), N.has_live_clients(), g.vehicles.size() > 0, g.command != null, g.command.seat_team if g.command != null and "seat_team" in g.command else "-"]
	if now != was: was = now; core.say("R", "%s f%d %s" % ["w" if core._in_window else "B", Engine.get_process_frames(), now])
func who(net): return "my_team %s my_force %s humans %s forces %s ai %s place %s" % [net.my_team, net.my_force, net.human_sides, net.side_forces, net.ai_forces, net.seat_place]
func seatinfo(net):
	var out := []
	for q in net.get_property_list():
		if q.name in ["clients","seat_of","names","peers","seats_stand_in","seat_people","people"] or "seat" in q.name: out.append([q.name, net.get(q.name)])
	return out
func start(_c):
	get_tree().node_added.connect(fix)
	var g = get_node("/root/Main"); var net = load("res://scripts/core/net.gd").get("session")
	if not core._in_window:
		for k in 60: await wait(1); if net.has_live_clients(): break
		await wait(3); core.say("R", "INFO %s" % [seatinfo(net)]); core.say("R", "GENERALS %s seat_team %s refused_sides %s" % [load("res://scripts/logistics/rts_seat.gd").get("bots"), load("res://scripts/core/solo_split.gd").seat_team, range(2).map(func(t): return g.human_team(t))]); core.say("R", "BATTLE " + who(net) + " player_team %s" % g.player_team); return
	await wait(4)
	var per := int(OS.get_environment("PER")); var seat := OS.get_environment("SEAT"); var mode := int(OS.get_environment("MODE"))
	var MS = load("res://scripts/core/match_seats.gd"); var cfg = load("res://scripts/core/match_config.gd").new(); var bots := {}
	var gen := ["experimental_frontal", "experimental_gambit", "experimental_v2", "experimental_dem", "experimental_player1", "experimental"]; var n := 0
	for s in MS.seats(2, per): if s != seat: bots[s] = gen[n % 6]; n += 1
	cfg.mode = mode; cfg.page_sides = 2; cfg.page_seats = per; cfg.side_seats = per; cfg.seat_fill = true; cfg.seat_bots = bots; cfg.backdrop = false
	if mode == 10: cfg.mapgen = "W2-1C4T-R1H1W1-F-QJV20"; cfg.campaign_continue = false
	var bk = MS.book(2, per, {seat: 1}, true, bots, true); MS.seat_session(net, bk, seat)
	net.seat_place = bk.place; net.seat_bots = bk.bots          # the lobby does this
	core.say("R", "SEATED " + who(net))
	var MP = load("res://scripts/core/mp_split.gd"); var one = MP.ensure(g)
	if one == null: one = MP.i
	one.begin_test(g, cfg, 24877, 0); core.say("R", "BEGUN " + who(net))
	for k in 150:
		await wait(1)
		if net.is_client() and g.command != null and g.vehicles.size() > 0: break
	await wait(6); core.say("R", "WINDOW " + who(net) + " player_team %s client %s" % [g.player_team, net.is_client()])
	core.say("R", "DONE"); get_tree().quit()
