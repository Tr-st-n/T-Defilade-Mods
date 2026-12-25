extends RefCounted
## Stands in for the game's core/match_seats.gd, with 4v4 after 3v3. Everything else is passed on to the game's own.
## Nothing here may preload or name a script of the game: that would load the original before this one is in place.

const MOST_SIDES := 6
const MOST_SEATS := 4
const MOST_PLAYERS := 8
const LAYOUTS: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 1), Vector2i(2, 3), Vector2i(2, 4), Vector2i(3, 1), Vector2i(3, 2), Vector2i(6, 1)]
const FIRST := Vector2i(2, 2)
const THREE := Vector2i(2, 3)
const FOUR := Vector2i(2, 4)

static var real                    # the game's own script, set by the core
static var generals := {}          # side -> army -> its general, in a match with four armies on a side
static var RTS_SEAT                # a constant in the original, filled in by the core
# The game's own switches live in its own script. Both sides have to see the same value.
static var on:
	get: return real.on
	set(v): real.on = v
static var allies_on:
	get: return real.allies_on
	set(v): real.allies_on = v
static var _stood_in:
	get: return real._stood_in
	set(v): real._stood_in = v


static func valid(sides: int, seats_: int) -> bool:
	return Vector2i(sides, seats_) == FOUR or real.valid(sides, seats_)

static func fit(sides: int, seats_: int) -> Vector2i:
	return FOUR if Vector2i(sides, seats_) == FOUR else real.fit(sides, seats_)

static func word(sides: int, seats_: int) -> String:
	return real.word(sides, seats_)

static func next(now: Vector2i) -> Vector2i:
	return FOUR if now == THREE else real.next(THREE if now == FOUR else now)

static func from_text(text: String) -> Vector2i:
	return FOUR if text == "2x4" else real.from_text(text)

static func to_text(lay: Vector2i) -> String:
	return real.to_text(lay)

static func seat_name(side: int, place: int) -> String:
	return real.seat_name(side, place)

static func seat_side(seat: String) -> int:
	if not generals.is_empty():
		_keep_generals()
	return real.seat_side(seat)

static func seat_place(seat: String) -> int:
	return real.seat_place(seat)

static func picks_by_place(picks: Dictionary, place: Dictionary) -> Dictionary:
	return real.picks_by_place(picks, place)

static func seats(sides: int, per_side: int) -> Array:
	if Vector2i(sides, per_side) != FOUR:
		return real.seats(sides, per_side)
	var out: Array[String] = []
	for side in 2:
		for place in 4:
			out.append(seat_name(side, place))
	return out

static func armies(sides: int, ours: int, theirs: int) -> Array:
	return real.armies(sides, ours, theirs)

## Who plays, for a lobby or a match:
##   forces   armies on each side, at least 1            humans   whether a side has people
##   place    seat -> its army's number on that side: people first, then bots, each in seat order
##   bots     seat -> its general, without seats taken by people
##   general  the seats bots play                        ai       for each side, one bit for every army a bot plays
##   nobody   sides without anybody
static func book(sides: int, per_side: int, people: Dictionary, fill: bool, bots = null, by_hand: bool = false) -> Dictionary:
	if Vector2i(sides, per_side) != FOUR:
		return real.book(sides, per_side, people, fill, bots if bots is Dictionary else {}, by_hand)
	var given: Dictionary = bots if bots is Dictionary else {}
	if by_hand or not given.is_empty():
		return _by_hand(sides, per_side, people, given)
	# Without bots picked by hand: a side that has nobody gets as many as there are people on the other, or all its seats if
	# nobody plays at all.
	var out := _empty_book()
	for side in 2:
		var there: Array = _side_seats(side).filter(func(s): return people.has(s))
		out.humans[side] = not there.is_empty()
		var ai: Array = []
		if there.is_empty():
			ai = _side_seats(side)
			if not people.is_empty():
				ai = ai.slice(0, _side_seats(1 - side).filter(func(s): return people.has(s)).size())
		_seat(out, side, there, ai)
	return out

static func _by_hand(n: int, k: int, people: Dictionary, bots: Dictionary) -> Dictionary:
	if Vector2i(n, k) != FOUR:
		return real._by_hand(n, k, people, bots)
	var out := _empty_book()
	for side in 2:
		var there: Array = _side_seats(side).filter(func(s): return people.has(s))
		var ai: Array = _side_seats(side).filter(func(s): return bots.has(s) and not people.has(s))
		out.humans[side] = not there.is_empty()
		for s in ai:
			out.bots[s] = bots[s]
		if there.is_empty() and ai.is_empty():
			out.nobody.append(side)
		_seat(out, side, there, ai)
	return out

static func _side_seats(side: int) -> Array:
	return seats(2, 4).slice(side * 4, side * 4 + 4)

static func _empty_book() -> Dictionary:
	var general: Array[String] = []
	return {"forces": [1, 1], "humans": [false, false], "ai": [0, 0], "place": {}, "bots": {}, "general": general, "nobody": []}

static func _seat(out: Dictionary, side: int, there: Array, ai: Array) -> void:
	var at := 0
	for s in there + ai:
		out.place[s] = at
		if s in ai:
			out.ai[side] |= 1 << at
			out.general.append(s)
		at += 1
	out.forces[side] = maxi(at, 1)

static func nobody_word(b: Dictionary, side_names = null) -> String:
	return real.nobody_word(b, side_names)

static func seat_session(s, b: Dictionary, my_seat: String) -> void:
	real.seat_session(s, b, my_seat)
	generals = {}
	if b.get("forces", [0]).max() == 4:
		for seat in b.get("bots", {}):
			generals.get_or_add(seat_side(seat), {})[b.place[seat]] = b.bots[seat]

## While a match starts, rts_seat.gd's `read` writes down which general plays which army, and leaves out every fourth one.
## It asks `seat_side` about each seat as it goes, and makes the generals right after, so that is where the missing ones go in.
static func _keep_generals() -> void:
	var noted: Dictionary = RTS_SEAT.bots
	if generals.is_empty() or noted.is_empty():
		return
	for side in generals:
		if noted.has(side) and generals[side].has(3) and not noted[side].has(3):
			noted[side][3] = generals[side][3]

static func seat_offline(g) -> void:
	real.seat_offline(g)
	# The original seats at most three a side here, so 4v4 is seated once more, by our own book.
	var cfg = g.cfg
	if cfg == null or Vector2i(cfg.page_sides, cfg.page_seats) != FOUR and Vector2i(2, cfg.side_seats) != FOUR:
		return
	var session = load("res://scripts/core/net.gd").get("session")
	if session != null:
		seat_session(session, book(2, 4, {"w1": 1}, cfg.seat_fill, cfg.seat_bots, not cfg.seat_bots.is_empty()), "w1")

static func general_holds(g, team: int, force: int) -> bool:
	return real.general_holds(g, team, force)

static func ai_mask(team: int) -> int:
	return real.ai_mask(team)

static func shared_with_general(g, team: int) -> bool:
	return real.shared_with_general(g, team)

static func shell_joiners(lay: Vector2i) -> Array:
	return real.shell_joiners(lay)

static func shell_bots(lay: Vector2i) -> Dictionary:
	return real.shell_bots(lay)

static func shell_layout() -> Vector2i:
	return real.shell_layout()
