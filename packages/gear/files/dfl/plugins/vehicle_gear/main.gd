extends Node
# Cope cages and APS, bought with a tank. The host runs the rules; the others are told what every vehicle wears.
const ID := "vehicle_gear"
const MSG := 101               # our message among the game's own kinds (net.gd Msg, all below 30). From 128 up they never arrive
const AGAIN := 2.0             # everything is sent again this often, for whoever joined late, and to say that the host has this
const SILENT := 15000          # ms without word from the host after which a joiner takes it that the host doesn't
var core
var GEAR
var MODEL
var Worn
var Kit
var flying
var worn := {}                 # vehicle -> its Worn
var _net_script: Script
var _again := 0.0
var _said := 0
var _word_at := -SILENT        # when the host was last heard
var _front := {}               # our scripts for the Frontlines war and its reserve

func early(c) -> void: core = c

func start(_c) -> void:
	var here: String = core.dir_of(ID)
	GEAR = load(here.path_join("gear.gd")); GEAR.core = core
	MODEL = load(here.path_join("gear_model.gd")); Worn = load(here.path_join("worn.gd"))
	await get_tree().process_frame
	Kit = load(here.path_join("kit_gear.gd")); flying = load(here.path_join("flying.gd")).new()
	GEAR.command_script = load(here.path_join("command_gear.gd"))
	GEAR.facility_script = load(here.path_join("facility_gear.gd"))
	_net_script = load(here.path_join("net_command_gear.gd"))
	for s in [["command", GEAR.command_script], ["facility", GEAR.facility_script], ["net_command", _net_script], ["kit_hull", Kit]]:
		if s[1] == null or not s[1].can_instantiate(): core.problem(ID, "%s doesn't load on this version of the game" % s[0]); return
	add_child(load(here.path_join("switches.gd")).new())
	for f in ["war", "reserve", "net_campaign"]:
		var fs = load(here.path_join(f + "_gear.gd"))
		if fs == null or not fs.can_instantiate(): core.problem(ID, "%s doesn't load on this version of the game" % f)
		else: _front[f] = fs
	GEAR.facility_script.set("fit", fit)
	get_tree().process_frame.connect(_watch)
	get_tree().physics_frame.connect(_tick)
	get_tree().node_added.connect(flying.added)

func game() -> Node: return get_node_or_null("/root/Main")
func session(): return load("res://scripts/core/net.gd").get("session")
func is_guest() -> bool: var s = session(); return s != null and s.is_client()

# Puts our versions on the panel, the order network and the factories as they appear.
func _watch() -> void:
	if Engine.get_process_frames() % 20: return
	var g := game()
	if g == null: return
	_put(g.get("command"), GEAR.command_script, "panel")
	if g.get("net_game") != null: _put(g.net_game.get("command"), _net_script, "orders")
	if g.get("supply") != null: for f in g.supply.facilities: _put(f, GEAR.facility_script, "factory")
	_front_war(g)
	var s = session()
	if s != null and s.handlers.get(MSG) != _heard: s.handlers[MSG] = _heard; core.say(ID, "listening (handlers %s)" % [s.handlers.keys()])

## Frontlines: fits the war and its reserve, and puts the gear on units as they turn into vehicles on the map.
func _front_war(g) -> void:
	var camp = g.get("campaign")
	if camp == null or _front.size() < 3: return
	if g.get("net_game") != null and g.net_game.get("campaign_part") != null: _put(g.net_game.campaign_part, _front.net_campaign, "front orders")
	if camp.get("war") == null or is_guest(): return
	var war = camp.war
	_put(war, _front.war, "war")
	for y in war.systems: if y.get("held") is Array and y.has_method("gate"): _put(y, _front.reserve, "reserve")
	if not war.has_method("trained"): return
	for id in war.unit_gear:
		for v in camp._hulls_of.get(id, []):
			if not (v is Object and is_instance_valid(v)): continue
			if worn.has(v): war.unit_worn[id] = worn[v].pack(); continue
			fit(v, war.unit_gear[id])
			if worn.has(v) and war.unit_worn.has(id): worn[v].unpack(war.unit_worn[id])   # the same unit, set up again

func _put(o, script: Script, what: String) -> void:
	if o == null or not is_instance_valid(o) or o.get_script() == script: return
	if core.refit(o, script): core.say(ID, "%s fitted" % what)

# ---- host

func fit(v, mask: int) -> void:
	if not GEAR.KINDS.has(v.kind) or mask == 0: return
	var w = Worn.new(v, mask, flying); worn[v] = w
	if mask & GEAR.CAGE:
		var k = Kit.new(); k.kind = 29; k.worn = w; k.fig = load("res://scripts/vehicles/hull_kit.gd").figures(29, k.parts)
		v.kit = k; v.kit_pace = GEAR.DRIVE; v.kit_turret = GEAR.TURN
	core.say(ID, "vehicle kind %d team %d leaves the factory with gear %d" % [v.kind, v.team, mask])

func _tick() -> void:
	flying.tick()
	var g := game()
	if g == null: worn.clear(); return
	var dt := get_physics_process_delta_time(); var guest := is_guest(); var any := false; var prey := {}
	GEAR.open = not guest or Time.get_ticks_msec() - _word_at < SILENT
	if not guest:
		_again -= dt
		if _again <= 0.0: _again = AGAIN; _tell(g)
	if worn.is_empty() or get_tree().paused: return
	for v in worn.keys():
		if not is_instance_valid(v) or v.dead: worn.erase(v); any = true; continue
		var w = worn[v]
		if not guest and w.mask & GEAR.APS: _aps(v, w, dt, prey)
		if w.pack() != w.drawn: _draw(v, w)
		any = any or w.changed; w.changed = false
	if any and not guest: _again = AGAIN; _tell(g)

func _aps(v, w, dt: float, prey: Dictionary) -> void:
	w.cool = maxf(0.0, w.cool - dt)
	if w.charges < GEAR.CHARGES:
		w.reload += dt
		if w.reload >= GEAR.RELOAD:
			w.reload = 0.0
			if v.hull_ammo != null and v.hull_ammo._supply_near() != null: w.charges += 1; w.changed = true
	if w.charges <= 0 or w.cool > 0.0: return
	if not prey.has(v.team): prey[v.team] = flying.against(v.team)
	var mid: Vector3 = v.global_position + Vector3(0, 1.4, 0)
	for p in prey[v.team]:
		var to: Vector3 = mid - p.global_position; var far := to.length()
		if far > GEAR.REACH or far < GEAR.TOO_CLOSE: continue
		var vel: Vector3 = p._vel; var speed := vel.length()
		if speed < 1.0 or vel.dot(to) <= 0.0: continue
		if (to - vel * (vel.dot(to) / (speed * speed))).length() > GEAR.PASS: continue
		if far - speed * dt > GEAR.FROM: continue
		_shoot(v, w, p); prey[v.team].erase(p); return

func _shoot(v, w, p) -> void:
	var at: Vector3 = p.global_position; var what: String = GEAR.THREAT[flying.kind(p)]
	w.charges -= 1; w.cool = GEAR.COOLDOWN; w.reload = 0.0; w.changed = true
	if p.has_method("intercepted"): p.intercepted(at)
	else: p.shoot_down(null, randi()); p.set("_crash_armed", false)
	core.say(ID, "APS of a kind %d stopped a %s at %.1f m, %d left" % [v.kind, what, at.distance_to(v.global_position), w.charges])

# ---- telling the others

func _tell(g) -> void:
	var s = session()
	if s == null or not s.is_host() or not s.has_live_clients(): return
	var b: StreamPeerBuffer = s.packet(MSG); b.put_u16(worn.size())
	for v in worn: b.put_u32(g.net_game.id_of(v)); b.put_u32(worn[v].pack())
	s.send(b, 0, false)
	if _said == 0: _said = 1; core.say(ID, "telling %s about %d vehicles" % [s.clients.keys(), worn.size()])

func _heard(_from, b: StreamPeerBuffer) -> void:
	if not is_guest(): return
	_word_at = Time.get_ticks_msec()
	if _said == 0: _said = 1; core.say(ID, "heard the first")
	var g := game(); var now := {}
	for i in b.get_u16():
		var v = g.net_game.obj(b.get_u32()); var n := b.get_u32()
		if v == null or not is_instance_valid(v) or not v.has_method("take_blast"): continue
		now[v] = worn[v] if worn.has(v) else Worn.new(v, 0, flying); now[v].unpack(n)
	worn = now

# ---- drawing, on every machine

func _draw(v, w) -> void:
	if w.turret() == v: return
	w.drawn = w.pack()
	for what in [[GEAR.CAGE, &"cage"], [GEAR.APS, &"aps"]]:
		if w.mask & what[0]: MODEL.hang(w.turret(), v.kind, what[1], w.mask == 3, w.gone(what[1]))
