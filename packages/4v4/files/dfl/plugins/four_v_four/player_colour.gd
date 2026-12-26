extends RefCounted
## Stands in for the game's core/player_colour.gd: six colours a side, green to dark blue in the west and yellow to magenta
## and brown in the east, so that a colour tells the side. Everything else is passed on to the game's own.
## Nothing here may preload or name a script of the game (see match_seats.gd).
##
## A colour is known by its number: 0 to 5 west, 6 to 11 east. The game's own go 0 to 4 and 5 to 9.

const SEATS := 6
const PALETTE := 12
const TEAM_KEYS := ["w", "e", "x", "y", "z", "v"]
const WORDS := [["BLUE", "GREEN", "CYAN", "NAVY", "MINT", "TEAL"], ["RED", "YELLOW", "MAGENTA", "ORANGE", "PINK", "BROWN"]]
const COLOURS := [
	[Color("2966f5"), Color("30950f"), Color("2ad3ea"), Color("2b3991"), Color("8affa7"), Color("007878")],
	[Color("e01421"), Color("ffe01a"), Color("ed29d1"), Color("fa8514"), Color("ff9ead"), Color("73401c")]]
const MASKS := {"res://Assets/West/mc_1.gltf": "res://Assets/West/west_mc_squad_tape.png", "res://Assets/East/ru_1.gltf": "res://Assets/East/east_ru_squad_tape.png", "res://Assets/East/ru_ratnik.gltf": "res://Assets/East/east_ratnik_squad_tape.png", "res://Assets/East/ru_naval.gltf": "res://Assets/East/east_naval_squad_tape.png"}
const OLD_SECOND := [Color(0.4, 0.92, 0.72), Color(1.0, 0.58, 0.8)]
const ARMY_COLOURS := [[[0, 1, 2], [3, 4, 9]], [[5, 6, 7], [7, 8, 9]], [[2, 3, 4], [1, 9, 8]]]
const TAPE := 0.88                 # the game wears its colours this much darker on the men
# With three sides or more the game deals its own ten numbers. Each becomes the nearest of ours, no two the same.
const FROM_GAME := [0, 7, 1, 2, 3, 6, 4, 9, 8, 11]

static var real                    # the game's own script, set by the core
# The game's switches live in its own script. Both have to see the same value.
static var worn_tape:
	get: return real.worn_tape
	set(v): real.worn_tape = v
static var enabled:
	get: return real.enabled
	set(v): real.enabled = v
static var old_tape_red:
	get: return real.old_tape_red
	set(v): real.old_tape_red = v
static var _loads:
	get: return real._loads
	set(v): real._loads = v
static var teams_on:
	get: return real.teams_on
	set(v): real.teams_on = v
static var old_row:
	get: return real.old_row
	set(v): real.old_row = v
static var rebel_row_on:            # from v0.1.277 on
	get: return real.rebel_row_on
	set(v): real.rebel_row_on = v
static var per_team:
	get: return real.per_team
	set(v): real.per_team = v
static var pick_on:
	get: return real.pick_on
	set(v): real.pick_on = v
static var _pick_src:
	get: return real._pick_src
	set(v): real._pick_src = v
static var _pick_ix:
	get: return real._pick_ix
	set(v): real._pick_ix = v
static var seats_deal:
	get: return real.seats_deal
	set(v): real.seats_deal = v
static var picked := {}            # seat -> number, ours

static func deal_seats(armies: Array, sides: int, per_side: int) -> void:
	real.deal_seats(armies, sides, per_side)

static func _staged() -> Array:
	return real._staged()

static func _slot(team: int, force: int):
	return real._slot(team, force)

static func _row(team: int) -> int:
	return real._row(team)

static func seat_side(seat: String) -> int:
	return real.seat_side(seat)

static func seat_force(seat: String) -> int:
	return clampi(seat.substr(1).to_int() - 1, 0, SEATS - 1) if seat.left(1) in ["w", "e"] else real.seat_force(seat)

static func seat_of(side: int, force: int) -> String:
	return "%s%d" % [TEAM_KEYS[side], force + 1] if side in [0, 1] and force >= 0 and force < SEATS else real.seat_of(side, force)

static func side_has(side: int, number: int) -> bool:
	return number >= side * SEATS and number < side * SEATS + SEATS

static func dealt(side: int, force: int) -> int:
	if side in [0, 1] and real.seats_deal.is_empty() and real.teams_on == 0:
		return side * SEATS + clampi(force, 0, SEATS - 1)
	var n: int = real.dealt(side, force)
	return FROM_GAME[n] if n >= 0 and n < FROM_GAME.size() else n

## The colour a player chose, or -1. One of the other side's, left over from changing seats, doesn't count.
static func pick_of(side: int, force: int) -> int:
	if not real.pick_on:
		return -1
	var n: int = picked.get(seat_of(side, force), -1)
	if n < 0 or n >= PALETTE or side in [0, 1] and real.seats_deal.is_empty() and not side_has(side, n):
		return -1
	return n

static func _number(side: int, force: int) -> int:
	var n := pick_of(side, force)
	return n if n >= 0 else dealt(side, force)

static func of(side: int, force: int) -> Color:
	return palette(_number(side, force))

static func word(side: int, force: int) -> String:
	return palette_word(_number(side, force))

static func tape(side: int, force: int, fallback: Color) -> Color:
	if real.tape(side, force, Color(0.123, 0.456, 0.789)) == Color(0.123, 0.456, 0.789):
		return fallback
	var c := of(side, force)
	return Color(c.r * TAPE, c.g * TAPE, c.b * TAPE)

static func mask(f: int, look: int, side_mask: String) -> String:
	return real.mask(f, look, side_mask)

static func palette(p: int) -> Color:
	p = clampi(p, 0, PALETTE - 1)
	return COLOURS[p / SEATS][p % SEATS]

static func palette_word(p: int) -> String:
	p = clampi(p, 0, PALETTE - 1)
	return WORDS[p / SEATS][p % SEATS]

static func picks_text(d: Dictionary) -> String:
	return real.picks_text(d)

static func picks_from(text: String) -> Dictionary:
	var out := {}
	for part in text.split(",", false):
		var two := part.split(":")
		if two.size() == 2 and two[0].length() in [2, 3] and two[0][0] in TEAM_KEYS and two[1].is_valid_int() and two[1].to_int() >= 0 and two[1].to_int() < PALETTE:
			out[two[0]] = two[1].to_int()
	return out
