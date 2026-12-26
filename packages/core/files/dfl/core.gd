extends Node
## Defilade plugin loader. Started by the hook DLL before any of the game's own scripts.
##
## It knows nothing about any one plugin. A plugin is a folder dfl/plugins/<id>/ with:
##   plugin.json  {"id", "name", "version", "api": 2, "main": "main.gd" (optional), "requires": ["other_id"] (optional)}
##   main.gd      extends Node, with any of these:
##                  func early(core): before the game's scripts load. The place for core.override().
##                  func start(core): once the game's own autoloads are up and this node is in the tree.
##                  func needs_match(lobby): false if this match is fine without it. See matching.gd.
## core.gd offers: say(id, text), problem(id, text) (also shown in the menu), override(id, path, by, users), refit(object, script), dir_of(id).
##
## Off switches: a file dfl/OFF turns everything off, dfl/plugins/<id>/OFF one plugin.
## If the game died while starting, the next start leaves all plugins out once.
## On a version of the game that isn't in games.json all plugins stay off, unless there is a file dfl/ANY_VERSION, which is
## for testing a new one. The main menu says which plugins are on, and what is wrong if something is.
##
## The game runs the battle of an online match in a second process of its own. That one gets the same plugins as the
## window that started it, writes its own log (dfl_battle.log) and has no say in whether the next start is a safe one.

const API := 2                    # 2: refit(), lobby.gd, matching.gd
const LOG := "user://dfl.log"
const BATTLE_LOG := "user://dfl_battle.log"
const WINDOW := "DFL_WINDOW"        # set for processes this one starts: "plugins", or "safe" without them
const STARTING := "user://dfl_starting"
const SETTLED_S := 20.0

var plugins := {}                 # id -> {"info", "dir", "node"}
var safe_mode := false
var _wrong := []                  # what the menu should warn about
var _in_window := true            # not the battle's own process
var _log: FileAccess
var _overrides := {}              # game script path -> plugin id, and the scripts, so they stay loaded
var _kept := []
var _left := SETTLED_S
var _marked := false              # this process wrote STARTING


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var window := OS.get_environment(WINDOW)
	_log = FileAccess.open(LOG if window == "" else BATTLE_LOG, FileAccess.WRITE)
	say("core", "api %d, engine %s" % [API, Engine.get_version_info().string])
	_in_window = window == ""
	var here := (get_script() as Script).resource_path.get_base_dir()
	var versions = load(here.path_join("game_version.gd"))
	var game: String = versions.tested(here.path_join("games.json"))
	say("core", "game %s (%s)" % [game if game != "" else "of an untested version", versions.fingerprint()])
	if game == "" and not FileAccess.file_exists(here.path_join("ANY_VERSION")):
		say("core", "plugins stay off until they are tested on it")
		_wrong.append("The game was updated. Mods are off until they are checked on this version.\nYou can play as usual. A new version of the mods will turn them on again.")
		return
	if window == "":
		safe_mode = FileAccess.file_exists(STARTING)
		_settled()
		OS.set_environment(WINDOW, "safe" if safe_mode else "plugins")
	else:
		safe_mode = window == "safe"
	if safe_mode:
		say("core", "the last start didn't finish, so plugins are left out this time")
		_wrong.append("The game didn't finish starting last time, so mods are off for now.\nRestart the game to turn them on again.")
		return
	if window == "":
		_marked = true
		var mark := FileAccess.open(STARTING, FileAccess.WRITE)
		if mark:
			mark.close()
	var found := _find()
	for id in _in_order(found):
		_load(id, found[id])


func _ready() -> void:
	for id in plugins:
		var node: Node = plugins[id].node
		node.name = id
		add_child(node)
	_start.call_deferred()


func _start() -> void:
	if _in_window:
		var on := plugins.values().map(func(p): return "%s %s" % [p.info.get("name", p.info.id), p.info.get("version", "?")])
		var here := (get_script() as Script).resource_path.get_base_dir()
		var release := FileAccess.get_file_as_string(here.path_join("RELEASE")).strip_edges() if FileAccess.file_exists(here.path_join("RELEASE")) else ""
		say("core", "T Defilade Mods %s" % release)
		var title := ("T DEFILADE MODS " + release).strip_edges()
		var notice: Node = load((get_script() as Script).resource_path.get_base_dir().path_join("notice.gd")).new()
		notice.name = "notice"
		notice.setup("  \u00b7  ".join([title] + (on if not on.is_empty() else ["MODS OFF"])), "\n".join(_wrong))
		add_child(notice)
	if not plugins.is_empty():
		var matching: Node = load((get_script() as Script).resource_path.get_base_dir().path_join("matching.gd")).new()
		matching.name = "matching"
		matching.setup(self)
		add_child(matching)
	for id in plugins:
		if plugins[id].node.has_method("start"):
			plugins[id].node.start(self)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		if _marked:
			_settled()
		set_process(false)


func _exit_tree() -> void:
	if _marked:
		_settled()


func _settled() -> void:
	if FileAccess.file_exists(STARTING):
		DirAccess.remove_absolute(STARTING)


func say(id: String, text: String) -> void:
	print("[dfl:%s] %s" % [id, text])
	if _log:
		_log.store_line("[%s] %s" % [id, text])
		_log.flush()


## Like say(), and the main menu shows it. From early() or while loading.
func problem(id: String, text: String) -> void:
	say(id, text)
	_wrong.append("%s: %s" % [plugins[id].info.get("name", id) if plugins.has(id) else id, text])


func dir_of(id: String) -> String:
	return plugins[id].dir if plugins.has(id) else ""


## Puts the script `by` in the place of the game's script at `path`, for every script that uses it.
## `by` stands alone (it doesn't extend the game's script) and has `static var real`, which gets the game's own script to
## pass calls on to. It needs every function, constant and static variable that other scripts use from the original.
## The game's scripts use each other in circles, so loading the original first would tie the others to it. Hence the
## order: ours takes the path, `users` (scripts that use it) load and find ours, and only then the original loads.
## Only from early(). One plugin per game script. "" if it worked, otherwise why not.
func override(id: String, path: String, by: String, users: Array) -> String:
	if _overrides.has(path):
		return "%s is already replaced by %s" % [path, _overrides[path]]
	if ResourceLoader.has_cached(path):
		return "%s is already in use" % path
	var ours := load(by) as Script
	if ours == null or not ours.can_instantiate():
		return "%s doesn't load" % by
	if ResourceLoader.has_cached(path):
		return "%s preloads or names a script of the game, which loaded the original too early" % by
	ours.take_over_path(path)
	for u in users:
		if load(u) == null:
			say(id, "%s didn't load" % u)
	ours.take_over_path(path + ".dfl_aside")
	var original := load(path) as Script
	if original == null or original == ours:
		ours.take_over_path(path)
		return "the game's own %s didn't load" % path
	original.take_over_path(path + ".dfl_original")
	ours.take_over_path(path)
	ours.set("real", original)
	# Constants that hold another script can't be written down in ours (see above), so they are filled in here, for every
	# `static var` of the same name.
	var consts := original.get_script_constant_map()
	var filled := []
	for n in consts:
		if consts[n] is Script and not ours.get_script_constant_map().has(n):
			ours.set(n, consts[n])
			if ours.get(n) == consts[n]:
				filled.append(n)
	_overrides[path] = id
	_kept.append_array([original, ours])
	if load(path) != ours or ours.get("real") != original:
		return "%s was not replaced" % path
	# What the original has and ours lacks fails without a word when the game asks for it, so say it now.
	var have := _names(ours)
	var lacks := _names(original).filter(func(n): return not n in have and not n in filled)
	say(id, "replaced %s%s" % [path, "" if lacks.is_empty() else ", without %s" % [lacks]])
	return ""


## Puts `ours`, which directly extends the script the object has, on an object of the game's, keeping all it holds.
func refit(object: Object, ours: Script) -> bool:
	var now := object.get_script() as Script
	if ours == null or now == ours:
		return ours != null
	if ours.get_base_script() != now:
		return false
	var held := {}
	for v in now.get_script_property_list():
		if v.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			held[v.name] = object.get(v.name)
	object.set_script(ours)
	for n in held:
		object.set(n, held[n])
	return true


# Functions, constants and static variables.
func _names(s: Script) -> Array:
	return s.get_script_method_list().map(func(m): return m.name) + s.get_script_constant_map().keys() + s.get_property_list().filter(
		func(v): return v.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(v): return v.name)


func _find() -> Dictionary:
	var out := {}
	var root := (get_script() as Script).resource_path.get_base_dir().path_join("plugins")
	for folder in DirAccess.get_directories_at(root):
		var dir := root.path_join(folder)
		if FileAccess.file_exists(dir.path_join("OFF")):
			say("core", "%s is switched off" % folder)
			continue
		var info = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("plugin.json")))
		if not info is Dictionary or info.get("id") != folder:
			problem("core", "%s left out: plugin.json is missing, broken, or has another id" % folder)
		elif int(info.get("api", 0)) < 1 or int(info.get("api", 0)) > API:
			problem("core", "%s left out: made for api %s, this is %d" % [folder, info.get("api"), API])
		else:
			out[folder] = {"info": info, "dir": dir}
	return out


# Every plugin after the ones it requires. Those with something missing, or in a circle, are left out.
func _in_order(found: Dictionary) -> Array:
	var out := []
	var rest := found.keys()
	rest.sort()
	var moved := true
	while moved:
		moved = false
		for id in rest.duplicate():
			if found[id].info.get("requires", []).all(func(r): return r in out):
				out.append(id)
				rest.erase(id)
				moved = true
	for id in rest:
		problem("core", "%s left out: it needs %s" % [id, found[id].info.requires])
	return out


func _load(id: String, p: Dictionary) -> void:
	if not p.info.get("requires", []).all(func(r): return plugins.has(r)):
		problem("core", "%s left out: a plugin it needs didn't load" % id)
		return
	var script := load(p.dir.path_join(str(p.info.get("main", "main.gd")))) as Script
	var node = script.new() if script != null and script.can_instantiate() else null
	if not node is Node:
		problem("core", "%s left out: its main script doesn't load or isn't a Node" % id)
		return
	p.node = node
	plugins[id] = p
	say("core", "loaded %s %s" % [id, p.info.get("version", "?")])
	if node.has_method("early"):
		node.early(self)
