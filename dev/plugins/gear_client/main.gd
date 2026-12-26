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
func plug(): return get_node("/root").find_child("vehicle_gear", true, false)
func report(g, who):
	for v in g.vehicles:
		if is_instance_valid(v) and not seen.has(v.get_instance_id()):
			seen[v.get_instance_id()] = true
			core.say("NEW", "%s kind %d team %d force %d id %s gear %s" % [who, v.kind, v.team, v.force, g.net_game.id_of(v), plug().worn[v].pack() if plug().worn.has(v) else "-"])
func start(_c):
	var g = get_node("/root/Main")
	if not core._in_window:
		for k in 600: await wait(1); report(g, "host")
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
	await wait(15); get_tree().paused = false; await wait(5)
	var c = g.command; var sb = c._rts_sidebar
	core.say("ME", "client %s team %s force %s command %s orders %s sidebar %s visible %s cat %s" % [net.is_client(), c.team, c.force, c.get_script().resource_path.get_file(), g.net_game.command.get_script().resource_path.get_file(), sb.get_script().resource_path.get_file(), sb.visible, sb._category])
	for q in 5:
		sb.set("_category", q); sb._rebuild_cards(); sb._refresh_cards()
		core.say("CARDS", "%d: %s" % [q, sb._cards.keys().map(func(t): return "%d %s %s %s" % [t, sb._cards[t].label, sb._cards[t].cost, sb._cards[t].why])])
	var chain := []; var o = sb._grid
	while o != null and o != sb: chain.append("%s %s %s" % [o.get_class(), o.name, o.size if o is Control else ""]); o = o.get_parent()
	core.say("GRID", str(chain))
	for t in [34, 36]: core.say("TOOL", "%d available %s locked '%s' price %s" % [t, c.tool_available(t), c.tool_locked(t), c.price_of(t)])
	for m in [3, 0, 1]:
		c.gear_on[34] = m; core.say("BUY", "mask %d price %s -> %s" % [m, c.price_of(34), c._buy_unit(34, false, false)]); await wait(2)
	for k in 90: await wait(1); report(g, "window")
	core.say("DONE", ""); get_tree().quit()
