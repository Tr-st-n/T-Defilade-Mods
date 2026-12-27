extends Node
# One set of fighting rules for Skirmish and Frontlines: Skirmish's, with tanks and IFVs reaching as far at soldiers as in Frontlines. Prices, men, building times and how to win stay each mode's own.
# Other plugins may change `ranges` in their start(), before a match.
const ID := "even_ground"
const FRONTLINES := 10         # match_config.gd Mode.CAMPAIGN
# Frontlines keeps its artillery in a book of units, in metres. These are what the same weapons reach in Skirmish.
var ranges := {"mortar": 250.0, "tos": 187.85, "grad": 340.0, "scud": 364.0, "artillery": 520.0}
var core
var _reach: Script             # the game's 1.6 times further for tanks and fighting vehicles in Frontlines
var _rules: Script             # the game's changes for Skirmish
var _book: Script
var _was := {}                 # the switches of _rules that we turn, as the game had them
var _ours := false

const REACH := "res://scripts/vehicles/front_reach.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
var _stand: Script             # ours in place of the first
var _hull: Script

# Other plugins replace scripts too, and all of the game's use each other. So ours only holds its place until every plugin is
# loaded, and then goes in properly.
func early(c) -> void:
	core = c
	_stand = load(core.dir_of(ID).path_join("front_reach.gd"))
	if _stand == null or ResourceLoader.has_cached(REACH): _stand = null; core.problem(ID, "tanks reach no further at soldiers")
	else: _stand.take_over_path(REACH)

func _ready() -> void:
	if _stand == null: return
	var file: String = core.dir_of(ID).path_join("front_reach.gd")
	_stand.take_over_path(file)
	var why: String = core.override(ID, REACH, file, [])
	if why != "": _stand = null; core.problem(ID, "tanks reach no further at soldiers: " + why)

func start(_c) -> void:
	_reach = load("res://scripts/vehicles/front_reach.gd"); _rules = load("res://scripts/modes/skirmish_balance.gd"); _book = load("res://scripts/modes/campaign_book.gd")
	if not (_has(_reach, ["allowed", "on"]) and _has(_rules, ["on", "economy", "list2"]) and _book != null and _book.i() != null):
		core.problem(ID, "the rules of the two modes have moved in this version of the game"); return
	_reach.allowed = false
	if _stand != null:
		_hull = load(core.dir_of(ID).path_join("hull.gd"))
		if _hull == null or not _hull.can_instantiate(): core.problem(ID, "tanks reach no further at soldiers on this version of the game")
		else: _hull.REACH = _stand; get_tree().node_added.connect(_added)
	get_tree().process_frame.connect(_tick)

# Before it gets ready, a vehicle doesn't know its kind yet, so all of them. It changes nothing for a truck.
func _added(n: Node) -> void:
	if n is CharacterBody3D and n.get_script() == _hull.get_base_script(): core.refit(n, _hull)

func _has(s: Script, names: Array) -> bool:
	if s == null: return false
	var have := s.get_property_list().map(func(p): return p.name)
	return names.all(func(n): return n in have)

# The game may read its book again, and sets its switches at the start of every match.
func _tick() -> void:
	for u in _book.i().units:
		var i = u.get("indirect")
		if not (i is Dictionary) or not ranges.has(u.id): continue
		for k in ["range", "long_range"]: if i.has(k) and i[k] != ranges[u.id]: i[k] = ranges[u.id]
	var g := get_node_or_null("/root/Main")
	var front: bool = g != null and g.cfg != null and g.cfg.mode == FRONTLINES
	if _reach.on: _reach.on = false
	if front and not _rules.on:
		if not _ours: _was = {"economy": _rules.economy, "list2": _rules.list2}
		_ours = true; _rules.economy = false; _rules.list2 = false; _rules.on = true
		core.say(ID, "Frontlines fights by the rules of Skirmish")
	elif _ours and not front:
		_ours = false; _rules.economy = _was.economy; _rules.list2 = _was.list2
