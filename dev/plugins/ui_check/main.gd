extends Node
# Development only. Do six rows a side fit the lobby page?
var core
func early(c):
	core = c
	if Engine.has_singleton("Steam"): Engine.unregister_singleton("Steam")
func needs_match(_l): return false
func tick(): await get_tree().create_timer(0.3).timeout
func measure(root, what):
	var size = root.get_viewport_rect().size; var low := 0.0; var right := 0.0; var words := {}; var bad := []
	for n in root.find_children("*", "Control", true, false):
		if not n.is_visible_in_tree() or n.size.y < 2: continue
		var r = n.get_global_rect()
		var clip := false; var p = n.get_parent()
		while p != null and p is Control:
			if p is ScrollContainer: clip = true
			p = p.get_parent()
		if n is ScrollContainer: core.say("UI", "  scroll %s %s content %s" % [n.name, r, n.get_children().filter(func(x): return x is Control and not x is ScrollBar).map(func(x): return x.size)])
		if not clip: low = maxf(low, r.end.y); right = maxf(right, r.end.x)
		if (n is Label or n is Button) and n.text != "": words[n.text.left(26)] = r
		if r.end.x > size.x + 1 or r.end.y > size.y + 1: bad.append("%s %s%s" % [n.get_class(), r, " (in scroll)" if clip else ""])
	core.say("UI", "%s: screen %s lowest %d rightmost %d, %d off screen %s" % [what, size, low, right, bad.size(), bad.slice(0, 4)])
	return words
func start(_c):
	await get_tree().create_timer(4).timeout
	var link = load(core.dir_of("ui_check").path_join("fake_link.gd")).new(); add_child(link)
	var NL = load("res://scripts/core/net_lobby.gd"); var lb = NL.get("i")
	if lb == null: lb = NL.new(); NL.set("i", lb)
	lb.setup(link)
	if lb.get_parent() == null: add_child(lb)
	await tick(); lb.host(false); await tick(); await tick()
	core.plugins["four_v_four"].node._fit(lb, "front_lobby.gd")
	var LP = load("res://scripts/ui/lobby_page.gd"); core.say("UI", "init args %s, seats_page offered %s" % [LP.get_script_method_list().filter(func(m): return m.name in ["_init", "fit"]).map(func(m): return [m.name, m.args.map(func(a): return [a.name, a.type, a.class_name])]), load("res://scripts/ui/seats_page.gd").offered()])
	var menu = get_node("/root/Main").tester_menu
	core.say("UI", "menu vars %s" % [menu.get_script().get_script_property_list().filter(func(v): return RegEx.create_from_string("(?i)lobby|page|multi|net").search(v.name)).map(func(v): return "%s=%s" % [v.name, str(menu.get(v.name)).left(60)])])
	for m in ["_on_lobby_btn"]: if menu.has_method(m): core.say("UI", "menu has %s" % m); menu.callv(m, []); await tick()
	core.say("UI", "lobby page %s on %s" % [menu._lobby_page, menu._on_lobby])
	if menu._lobby_page == null:
		var made = LP.new(lb, Callable()); menu.add_child(made)
	var pages = get_tree().root.find_children("*", "", true, false).filter(func(n): return n.get_script() != null and n.get_script().resource_path.ends_with("lobby_page.gd"))
	core.say("UI", "pages in the menu: %s" % [pages.map(func(n): return n.get_path())])
	var FB = load("res://scripts/logistics/front_bots.gd")
	for shape in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		get_tree().root.size = shape; await tick()
		for k in [3, 4, 6]:
			while lb.front_seats() != k: lb.step_front_seats(); await tick()
			for side in 2:
				for q in 8: if FB.bots_on(lb, side) < k - 1 + side: FB.step_bots(lb, side); await tick()
			for p in pages:
				var up = p
				while up != null and up != get_tree().root:
					if up is CanvasItem or up is CanvasLayer: up.visible = true
					up = up.get_parent()
				p.set_open(true); p.rebuild(); await tick(); await tick()
				var w = measure(p, "%s %dv%d" % [shape, k, k])
				if k == 6: core.say("UI", "  words %s" % str(w).left(3500))
	core.say("DONE", ""); get_tree().quit()
