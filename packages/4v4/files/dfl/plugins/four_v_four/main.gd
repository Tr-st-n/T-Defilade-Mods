extends Node
## Adds 4v4, 5v5 and 6v6 to Skirmish RTS (match_seats.gd) and to Frontlines (front_lobby.gd, front_economy.gd), and gives
## each side its own range of colours (player_colour.gd).

const ID := "four_v_four"
const MATCH_SEATS := "res://scripts/core/match_seats.gd"
const USERS := ["res://scripts/core/net_lobby.gd", "res://scripts/ui/lobby_page.gd", "res://scripts/ui/seats_page.gd", "res://scripts/core/game.gd"]

var _core


const COLOUR := "res://scripts/core/player_colour.gd"

func early(core) -> void:
	_core = core
	# Loading the game's own colours loads its match_seats.gd too, and the other way round. So our colours hold their place
	# while the seats are replaced, and then get replaced properly themselves.
	var colour_file: String = core.dir_of(ID).path_join("player_colour.gd")
	var colours := load(colour_file) as Script
	if colours != null:
		colours.take_over_path(COLOUR)
	var word_file: String = core.dir_of(ID).path_join("colour_word.gd")
	var words := load(word_file) as Script
	if words != null:
		words.take_over_path(ROSTER)
	var why: String = core.override(ID, MATCH_SEATS, core.dir_of(ID).path_join("match_seats.gd"), USERS)
	if why != "":
		core.problem(ID, "not working: " + why)
	if colours != null:
		colours.take_over_path(colour_file)
	why = core.override(ID, COLOUR, colour_file, [])
	if why != "":
		core.problem(ID, "the team colours are not working: " + why)
	if words != null:
		words.take_over_path(word_file)
	why = core.override(ID, ROSTER, word_file, [])
	if why != "":
		core.say(ID, "brown is still called orange: " + why)
		return
	# roster.gd extends the game's own list, so that one has to be in its place while it loads.
	words.real.take_over_path(ROSTER)
	_roster = load(core.dir_of(ID).path_join("roster.gd"))
	words.take_over_path(ROSTER)
	_words = words
	if _roster == null or _roster.get_base_script() != words.real:
		_roster = words.real


const ROSTER := "res://scripts/ui/team_roster.gd"
var _words: Script                 # colour_word.gd, once it is in
var _roster: Script

func start(_core_again) -> void:
	get_tree().node_added.connect(_name_brown)


func _name_brown(n: Node) -> void:
	if _words != null and n.get_script() == _words:
		var game = n.game
		n.set_script(_roster)
		n.game = game


# While this player hosts a lobby for four a side or more: out of the public list, because without this plugin the game
# can't seat them, and room for all the others in the match. Friends come in by invitation. Any other format gets the game's own values back.
const NET_LOBBY := "res://scripts/core/net_lobby.gd"
const RTS_LOBBY := "res://scripts/modes/rts_lobby.gd"
const NET := "res://scripts/core/net.gd"
const LISTED := "defilade"
const UNLISTED := "defilade_4v4_plugin"

var _left := 0.0
var _peers_before := -1


func _process(delta: float) -> void:
	if not _core._in_window:
		make_room()
	fit_war(get_node_or_null("/root/Main"))
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.25
	var lobby = load(NET_LOBBY).get("i")
	if lobby != null and is_instance_valid(lobby):
		_fit(lobby, "front_lobby.gd")
		watch(lobby, load(NET).get("session"))
		if lobby.in_lobby() and lobby.i_am_owner() and big_side(lobby) > 4:
			more_links(get_node_or_null("/root/Main"))


# Matches with more than eight people. Their battle runs in a process of its own, which everybody reaches through the host's
# window: both ends have a limit of eight.
const SPLIT := "res://scripts/core/mp_split.gd"

## In the window, while still in the lobby: fitting it later would cut off what it is in the middle of.
func more_links(game) -> void:
	var split := load(SPLIT)
	if game == null or split == null:
		return
	if split.get("i") == null:
		split.ensure(game)
	var one = split.get("i")
	if one != null and is_instance_valid(one) and not one.active and one.get_script() == split:
		if not _fit(one, "more_links.gd"):
			_core.problem(ID, "no more than eight people can join a match")


## In the battle's process, before it opens for the others.
func make_room() -> void:
	var session = load(NET).get("session")
	if session != null and is_instance_valid(session) and session.get_script() == load(NET) and session.clients.is_empty():
		_fit(session, "more_room.gd")


func _fit(object, file: String) -> bool:
	return _core.refit(object, load(_core.dir_of(ID).path_join(file)))


## Only four a side or more needs everybody to have this plugin.
func needs_match(lobby) -> bool:
	return big_side(lobby) > 0


## How many a side, if it is more than the game has itself, else 0.
func big_side(lobby) -> int:
	var lay := Vector2i.ZERO
	if lobby.rts():
		lay = load(RTS_LOBBY).layout(lobby)
	elif lobby.front_game():
		lay = Vector2i(2, lobby.front_seats())
	return lay.y if lay.x == 2 and lay.y > 3 else 0


func watch(lobby, session) -> void:
	var ours: bool = lobby.in_lobby() and lobby.i_am_owner() and big_side(lobby) > 0
	if lobby.in_lobby() and lobby.i_am_owner():
		var now: String = lobby.link.lobby_data(lobby.lobby, "game")
		if ours and now == LISTED:
			lobby.link.set_lobby_data(lobby.lobby, "game", UNLISTED)
		elif not ours and now == UNLISTED:
			lobby.link.set_lobby_data(lobby.lobby, "game", LISTED)
	if session == null:
		return
	var joiners := big_side(lobby) * 2 - 1
	if ours and session.max_peers != joiners:
		if _peers_before < 0:
			_peers_before = session.max_peers
		session.max_peers = joiners
	elif not ours and _peers_before >= 0 and not lobby.in_lobby():
		session.max_peers = _peers_before
		_peers_before = -1


const ECONOMY := "res://scripts/logistics/campaign_economy.gd"
var _war = null                    # weak: the war whose economy has been looked at

## Called every frame, so that a Frontlines war with four armies or more on a side is fitted before anything in it is counted.
func fit_war(game) -> void:
	var campaign = game.get("campaign") if game != null else null
	var war = campaign.get("war") if campaign != null else null
	if war == null or _war != null and _war.get_ref() == war:
		return
	_war = weakref(war)
	var session = load(NET).get("session")
	if session == null or session.side_forces.max() < 4:
		return
	for system in war.systems:
		if system.get_script() != null and system.get_script().resource_path == ECONOMY:
			if _fit(system, "front_economy.gd"):
				system.open_more()
				_opening_kit(war, system)
				print("[dfl:four_v_four] a Frontlines war with armies a side: %s" % [session.side_forces])
			else:
				push_warning("[dfl:four_v_four] the Frontlines economy could not be fitted")
			return


## The game gives each army its first vehicles, up to the third. This has it give the first army's again for each army past
## that, one row further along each time.
func _opening_kit(war, economy) -> void:
	for force in range(3, 6):
		_kit_for(war, economy, force)


func _kit_for(war, economy, force: int) -> void:
	var rows := {}
	for unit in war.units:
		rows.get_or_add(Vector2i(unit.side, unit.force), []).append(unit.pos)
	var sides := [0, 1].filter(func(s): return economy.purses(s) > force and rows.has(Vector2i(s, 2)) and not rows.has(Vector2i(s, force)))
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
		unit.force = force
		if n < second.size() and n < third.size():
			unit.pos = war._clamp(third[n] + (third[n] - second[n]) * (force - 2))
