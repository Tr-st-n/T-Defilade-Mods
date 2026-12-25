extends Node
## Checks that everybody in a lobby has the plugins its match needs, in the same version and with the same files.
## Every player's game puts its list in the lobby. The host's game compares, and won't start while one doesn't fit.
##
## A plugin counts for every match, unless it has  func needs_match(lobby) -> bool  and that says no.

const NET_LOBBY := "res://scripts/core/net_lobby.gd"
const KEY := "dfl"
const LONGEST := 4000              # more text than this from another player isn't read

var core
var _mine := {}                    # plugin id -> "version hash"
var _left := 0.0
var _told := 0                     # the lobby our list is in


func setup(the_core) -> void:
	core = the_core
	for id in core.plugins:
		_mine[id] = "%s %s" % [core.plugins[id].info.get("version", "?"), _hash(core.plugins[id].dir)]


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.25
	var lobby = load(NET_LOBBY).get("i")
	if lobby != null and is_instance_valid(lobby):
		fit(lobby)
		tell(lobby)


func fit(lobby) -> void:
	if not "dfl_matching" in lobby:
		core.refit(lobby, load(get_script().resource_path.get_base_dir().path_join("lobby.gd")))
	if "dfl_matching" in lobby:
		lobby.dfl_matching = self


func tell(lobby) -> void:
	if not lobby.in_lobby():
		_told = 0
	elif _told != lobby.lobby:
		_told = lobby.lobby
		lobby.link.set_member_data(lobby.lobby, KEY, JSON.stringify(_mine))


## "" if everybody fits, otherwise who doesn't and what to do.
func mismatch(lobby) -> String:
	var needed := _mine.keys().filter(func(id):
		var node = core.plugins[id].node
		return not node.has_method("needs_match") or node.needs_match(lobby))
	if needed.is_empty():
		return ""
	for member in lobby.link.members_of(lobby.lobby):
		if member == lobby.link.my_id:
			continue
		var theirs := _read(lobby.link.member_data(lobby.lobby, member, KEY))
		for id in needed:
			var has = theirs.get(id)
			if has is String and has == _mine[id]:
				continue
			var info: Dictionary = core.plugins[id].info
			return "%s %s the %s mod, version %s." % [lobby.link.name_of(member), "needs" if has == null else "has different files for",
				info.get("name", id), info.get("version", "?")]
	return ""


func _read(text) -> Dictionary:
	if not text is String or text.is_empty() or text.length() > LONGEST:
		return {}
	var json := JSON.new()
	return json.data if json.parse(text) == OK and json.data is Dictionary else {}


# One short number for all of a plugin's files and their names.
func _hash(dir: String) -> String:
	var all := HashingContext.new()
	all.start(HashingContext.HASH_SHA256)
	_add(all, dir, "")
	return all.finish().hex_encode().left(12)


func _add(all: HashingContext, root: String, sub: String) -> void:
	var dir := root.path_join(sub)
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for f in files:
		var bytes := FileAccess.get_file_as_bytes(dir.path_join(f))
		all.update(("%s %d\n" % [sub.path_join(f), bytes.size()]).to_utf8_buffer())
		if not bytes.is_empty():
			all.update(bytes)
	var folders := Array(DirAccess.get_directories_at(dir))
	folders.sort()
	for d in folders:
		_add(all, root, sub.path_join(d))
