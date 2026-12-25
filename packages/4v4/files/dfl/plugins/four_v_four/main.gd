extends Node
## Adds 4v4 to Skirmish RTS (match_seats.gd) and to Frontlines (front_lobby.gd, front_economy.gd).

const ID := "four_v_four"
const MATCH_SEATS := "res://scripts/core/match_seats.gd"
const USERS := ["res://scripts/core/net_lobby.gd", "res://scripts/ui/lobby_page.gd", "res://scripts/ui/seats_page.gd", "res://scripts/core/game.gd"]

var _core


func early(core) -> void:
	_core = core
	var why: String = core.override(ID, MATCH_SEATS, core.dir_of(ID).path_join("match_seats.gd"), USERS)
	if why != "":
		core.problem(ID, "not working: " + why)


# While this player hosts a 4v4 lobby: out of the public list, because without this plugin the game can't seat eight, and
# room for seven others in the match. Friends come in by invitation. Any other format gets the game's own values back.
const NET_LOBBY := "res://scripts/core/net_lobby.gd"
const RTS_LOBBY := "res://scripts/modes/rts_lobby.gd"
const NET := "res://scripts/core/net.gd"
const LISTED := "defilade"
const UNLISTED := "defilade_4v4_plugin"
const JOINERS := 7

var _left := 0.0
var _peers_before := -1


func _process(delta: float) -> void:
	fit_war(get_node_or_null("/root/Main"))
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.25
	var lobby = load(NET_LOBBY).get("i")
	if lobby != null and is_instance_valid(lobby):
		_fit(lobby, "front_lobby.gd")
		watch(lobby, load(NET).get("session"))


func _fit(object, file: String) -> bool:
	return _core.refit(object, load(_core.dir_of(ID).path_join(file)))


## Only a 4v4 needs everybody to have this plugin.
func needs_match(lobby) -> bool:
	return four_a_side(lobby)


func four_a_side(lobby) -> bool:
	if lobby.rts():
		return load(RTS_LOBBY).layout(lobby) == Vector2i(2, 4)
	return lobby.front_game() and lobby.front_seats() == 4


func watch(lobby, session) -> void:
	var ours: bool = lobby.in_lobby() and lobby.i_am_owner() and four_a_side(lobby)
	if lobby.in_lobby() and lobby.i_am_owner():
		var now: String = lobby.link.lobby_data(lobby.lobby, "game")
		if ours and now == LISTED:
			lobby.link.set_lobby_data(lobby.lobby, "game", UNLISTED)
		elif not ours and now == UNLISTED:
			lobby.link.set_lobby_data(lobby.lobby, "game", LISTED)
	if session == null:
		return
	if ours and session.max_peers < JOINERS:
		_peers_before = session.max_peers
		session.max_peers = JOINERS
	elif not ours and _peers_before >= 0 and not lobby.in_lobby():
		session.max_peers = _peers_before
		_peers_before = -1


const ECONOMY := "res://scripts/logistics/campaign_economy.gd"
var _war = null                    # weak: the war whose economy has been looked at

## Called every frame, so that a Frontlines war with four armies on a side is fitted before anything in it is counted.
func fit_war(game) -> void:
	var campaign = game.get("campaign") if game != null else null
	var war = campaign.get("war") if campaign != null else null
	if war == null or _war != null and _war.get_ref() == war:
		return
	_war = weakref(war)
	var session = load(NET).get("session")
	if session == null or not session.side_forces.has(4):
		return
	for system in war.systems:
		if system.get_script() != null and system.get_script().resource_path == ECONOMY:
			if _fit(system, "front_economy.gd"):
				system.open_fourth()
				_opening_kit(war, system)
				print("[dfl:four_v_four] a Frontlines war with four armies a side")
			else:
				push_warning("[dfl:four_v_four] the Frontlines economy could not be fitted")
			return


## The game gives each army its first vehicles, up to the third. This has it give the first army's once more, and hands
## those to the fourth, one row further along than the third's.
func _opening_kit(war, economy) -> void:
	var rows := {}
	for unit in war.units:
		rows.get_or_add(Vector2i(unit.side, unit.force), []).append(unit.pos)
	var sides := [0, 1].filter(func(s): return economy.purses(s) == 4 and rows.has(Vector2i(s, 2)) and not rows.has(Vector2i(s, 3)))
	if sides.is_empty():
		return
	var had: Array = war.units.duplicate()
	load("res://scripts/logistics/front_start.gd").give(war, [1, 1])
	var at := {}
	for unit in war.units.duplicate():
		if had.has(unit):
			continue
		if not unit.side in sides:
			war.units.erase(unit)
			war._by_id.erase(unit.id)
			continue
		var n: int = at.get(unit.side, 0)
		at[unit.side] = n + 1
		var second: Array = rows[Vector2i(unit.side, 1)]
		var third: Array = rows[Vector2i(unit.side, 2)]
		unit.force = 3
		if n < second.size() and n < third.size():
			unit.pos = third[n] * 2.0 - second[n]
