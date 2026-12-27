extends Node
# Anti-air that can stop an attack before the bombs are gone. Every player's game changes its own copies: the host's decide,
# the others' draw the same missiles and shells.
const ID := "better_aa"
const MSG := 103               # our message among the game's own kinds: a guided bomb was shot down here (101 and 102 are taken)
var core
var FIG
var _gunner: Script
var _missile: Script
var _specs := {}               # name -> the changed figures, one copy for every hull or missile of a kind
var _said := {}
var _bomb_script: Script       # the game's guided bomb
var _prey                      # the game's rules for what its base gun shoots out of the air
var Bomb
var _bombs := []               # our Bomb for every guided bomb in the air
var _count := {}               # anti-air vehicle -> the rounds it had fired when last looked at
var _shots := []               # [when it gets there, Bomb, chance, shooter]: rounds on their way to a bomb
var stopped := 0
var _falling := []             # a guest's copies of guided bombs

func early(c) -> void: core = c

func start(_c) -> void:
	var here: String = core.dir_of(ID)
	await get_tree().process_frame
	FIG = load(here.path_join("figures.gd"))
	_gunner = load(here.path_join("gunner.gd")); _missile = load("res://scripts/weapons/sam_missile.gd")
	if _missile == null: core.problem(ID, "the game's missiles have moved"); return
	if _gunner == null or not _gunner.can_instantiate(): core.problem(ID, "shoulder-fired missiles don't load on this version of the game"); _gunner = null
	_bomb_script = load("res://scripts/weapons/jdam_bomb.gd"); _prey = load("res://scripts/weapons/cram_prey.gd"); Bomb = load(here.path_join("bomb.gd"))
	if _bomb_script == null or _prey == null or Bomb == null or not Bomb.can_instantiate(): _bomb_script = null; core.problem(ID, "guided bombs can't be shot down on this version of the game")
	get_tree().node_added.connect(_added)
	get_tree().physics_frame.connect(_tick)

func _changed(key, was: Dictionary, by: Dictionary) -> Dictionary:
	if not _specs.has(key): _specs[key] = FIG.changed(was, by); _specs[key].make_read_only()
	return _specs[key]

func _say(what: String) -> void:
	if not _said.has(what): _said[what] = true; core.say(ID, what)

func _guest() -> bool:
	var s = load("res://scripts/core/net.gd").get("session")
	return s != null and s.is_client()

# The game tells the others only about bombs its base gun shoots down, so this tells them about ours.
func _tell(at: Vector3, vel: Vector3) -> void:
	var s = load("res://scripts/core/net.gd").get("session")
	if s == null or not s.is_host(): return
	var b: StreamPeerBuffer = s.packet(MSG)
	for x in [at.x, at.y, at.z, vel.x, vel.y, vel.z]: b.put_float(x)
	s.send(b, 0, false)

func _heard(_from, b: StreamPeerBuffer) -> void:
	if not _guest() or _bomb_script == null: return
	var at := Vector3(b.get_float(), b.get_float(), b.get_float()); var vel := Vector3(b.get_float(), b.get_float(), b.get_float())
	var g := get_node("/root/Main"); var best = null; var best_d := 150.0
	for n in _falling:
		if not is_instance_valid(n) or not n.live: continue
		var d: float = n.global_position.distance_to(at)
		if d < best_d: best = n; best_d = d
	if best != null: _prey.shot_down(g, best, _prey.What.JDAM, best.global_position, vel, 0, false); _say("saw a guided bomb shot down")

func _tick() -> void:
	if not _bombs.is_empty(): _bombs_down()
	if Engine.get_physics_frames() % 15: return
	var net = load("res://scripts/core/net.gd").get("session")
	if net != null and net.handlers.get(MSG) != _heard: net.handlers[MSG] = _heard
	_falling = _falling.filter(func(n): return is_instance_valid(n))
	var g := get_node_or_null("/root/Main")
	if g == null: return
	for v in g.vehicles:
		if not is_instance_valid(v) or v.get("aad") == null: continue
		var spec: Dictionary = v.aad.spec
		if not FIG.HULL.has(spec.name) or is_same(spec, _specs.get(spec.name)): continue
		v.aad.spec = _changed(spec.name, spec, FIG.HULL[spec.name]); _say("%s changed" % spec.name)
	if _gunner == null: return
	for s in g.soldiers:
		if is_instance_valid(s) and s.manpads != null and s.manpads.get_script() != _gunner:
			if core.refit(s.manpads, _gunner): _say("gunners changed")

# A missile gets its figures as it is launched, which may be before or after it joins the tree.
func _added(n: Node) -> void:
	if n.get_script() == _missile: _fit.call_deferred(n)
	elif _bomb_script != null and n.get_script() == _bomb_script: _bomb.call_deferred(n)

func _fit(m) -> void:
	if not is_instance_valid(m) or m._s == null or m._s.is_empty() or not FIG.MISSILE.has(m.type): return
	var what = "heli" if m.type == 0 and is_instance_valid(m.target) and "kind" in m.target else m.type
	m._s = _changed(what, m._s, FIG.MISSILE[what]); _say("missile %s changed (%s)" % [m._s.name, what])

# Guided bombs. The game lets only the gun on a base shoot them down. Here a Flakpanzer with nothing better to do
# lays on them too; whether a round gets the bomb is decided here, on the host, and the game tells the others.
func _bomb(n) -> void:
	if not is_instance_valid(n) or _prey == null: return
	if n.net_cosmetic or _guest(): _falling.append(n); return
	var b = Bomb.new(); b.carry(get_node("/root/Main"), n); get_node("/root/Main").add_child(b); b.follow(); _bombs.append(b)

func _bombs_down() -> void:
	var g := get_node_or_null("/root/Main"); var now := Time.get_ticks_msec()
	for b in _bombs.duplicate():
		if g != null and is_instance_valid(b) and b.falling(): b.follow(); continue
		_bombs.erase(b)
		for v in (g.vehicles if g != null else []): if is_instance_valid(v) and v.get("aad") != null and is_same(v.aad.target, b): v.aad.target = null
		if is_instance_valid(b): b.queue_free()
	if _bombs.is_empty(): _count.clear(); _shots.clear(); return
	for v in g.vehicles:
		if not is_instance_valid(v) or v.dead or v.get("aad") == null or not FIG.BOMB.has(v.aad.spec.name): continue
		var a = v.aad; var chance: float = FIG.BOMB[a.spec.name]
		if not a.target in _bombs:
			if a.target != null and a.lock_k > 0.3: continue
			for b in _bombs:
				if b.team != v.team and b.global_position.distance_to(v.global_position) < a.spec.reach: a.target = b; break
		if not a.target in _bombs: _count.erase(v); continue
		var n: int = a.rounds_fired if "rounds_fired" in a else 0
		var far: float = a.target.global_position.distance_to(v.global_position)
		for i in n - int(_count.get(v, n)): _shots.append([now + far / a.spec.v0 * 1200.0 / Engine.time_scale, a.target, chance * (1.0 - far / 600.0)])
		_count[v] = n
	for s in _shots.duplicate():
		if now < s[0]: continue
		_shots.erase(s)
		if is_instance_valid(s[1]) and s[1].falling() and randf() < s[2]: _down(s[1])

func _down(b) -> void:
	b.dead = true; stopped += 1; _say("a guided bomb was shot down"); _tell(b.global_position, b.bomb.velocity_now())
	_prey.shot_down(get_node("/root/Main"), b.bomb, _prey.What.JDAM, b.global_position, b.bomb.velocity_now(), 0, true)
