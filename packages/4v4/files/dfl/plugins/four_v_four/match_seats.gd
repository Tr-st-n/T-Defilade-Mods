extends RefCounted
## Stands in for the game's core/match_seats.gd, with 4v4, 5v5 and 6v6 after 3v3. Everything else is passed on to the game's own.
## Nothing here may preload or name a script of the game: that would load the original before this one is in place.

const MOST_SIDES := 6
const MOST_SEATS := 6
const MOST_PLAYERS := 12
const LAYOUTS: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 1), Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5), Vector2i(2, 6), Vector2i(3, 1), Vector2i(3, 2), Vector2i(6, 1)]
const FIRST := Vector2i(2, 2)
const THREE := Vector2i(2, 3)
const MOST := Vector2i(2, 6)

static var real                    # the game's own script, set by the core
static var generals := {}          # side -> army -> its general, in a match with four or more armies on a side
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


## Four, five or six a side: ours. Everything else is the game's.
static func big(lay: Vector2i) -> bool:
	return lay.x == 2 and lay.y > 3 and lay.y <= MOST_SEATS

static func valid(sides: int, seats_: int) -> bool:
	return big(Vector2i(sides, seats_)) or real.valid(sides, seats_)

static func fit(sides: int, seats_: int) -> Vector2i:
	return Vector2i(sides, seats_) if big(Vector2i(sides, seats_)) else real.fit(sides, seats_)

static func word(sides: int, seats_: int) -> String:
	return real.word(sides, seats_)

static func next(now: Vector2i) -> Vector2i:
	if now == THREE or big(now) and now != MOST:
		return now + Vector2i(0, 1)
	return real.next(THREE if now == MOST else now)

static func from_text(text: String) -> Vector2i:
	for k in range(4, MOST_SEATS + 1):
		if text == "2x%d" % k:
			return Vector2i(2, k)
	return real.from_text(text)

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
	if not big(Vector2i(sides, per_side)):
		return real.seats(sides, per_side)
	var out: Array[String] = []
	for side in 2:
		for place in per_side:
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
	if not big(Vector2i(sides, per_side)):
		return real.book(sides, per_side, people, fill, bots if bots is Dictionary else {}, by_hand)
	var given: Dictionary = bots if bots is Dictionary else {}
	if by_hand or not given.is_empty():
		return _by_hand(sides, per_side, people, given)
	# Without bots picked by hand: a side that has nobody gets as many as there are people on the other, or all its seats if
	# nobody plays at all.
	var out := _empty_book()
	for side in 2:
		var there: Array = _side_seats(side, per_side).filter(func(s): return people.has(s))
		out.humans[side] = not there.is_empty()
		var ai: Array = []
		if there.is_empty():
			ai = _side_seats(side, per_side)
			if not people.is_empty():
				ai = ai.slice(0, _side_seats(1 - side, per_side).filter(func(s): return people.has(s)).size())
		_seat(out, side, there, ai)
	return out

static func _by_hand(n: int, k: int, people: Dictionary, bots: Dictionary) -> Dictionary:
	if not big(Vector2i(n, k)):
		return real._by_hand(n, k, people, bots)
	var out := _empty_book()
	for side in 2:
		var there: Array = _side_seats(side, k).filter(func(s): return people.has(s))
		var ai: Array = _side_seats(side, k).filter(func(s): return bots.has(s) and not people.has(s))
		out.humans[side] = not there.is_empty()
		for s in ai:
			out.bots[s] = bots[s]
		if there.is_empty() and ai.is_empty():
			out.nobody.append(side)
		_seat(out, side, there, ai)
	return out

static func _side_seats(side: int, k: int) -> Array:
	return seats(2, k).slice(side * k, side * k + k)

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
	_note_generals(b.get("forces", [0]), b.get("bots", {}), b.place)

static func _note_generals(forces: Array, bots: Dictionary, place: Dictionary) -> void:
	generals = {}
	if forces.max() > 3:
		for seat in bots:
			if place.has(seat):
				generals.get_or_add(seat_side(seat), {})[place[seat]] = bots[seat]

## While a match starts, rts_seat.gd's `read` writes down which general plays which army, and leaves out those past the third.
## It asks `seat_side` about each seat as it goes, and makes the generals right after, so that is where the missing ones go in.
static func _keep_generals() -> void:
	var noted: Dictionary = RTS_SEAT.bots
	if generals.is_empty() or noted.is_empty():
		return
	for side in generals:
		for place in generals[side]:
			if place > 2 and noted.has(side) and not noted[side].has(place):
				noted[side][place] = generals[side][place]

static func seat_offline(g) -> void:
	real.seat_offline(g)
	var session = load("res://scripts/core/net.gd").get("session")
	if session == null or session.is_client():           # a window that joined a battle got its seat from there
		return
	# A lobby's battle runs in its own process, and has its seats from the lobby by now. The original (up to v0.1.277) seats it
	# again as a match without a lobby, with the host in the first seat of the west. So here the lobby's seats go back in.
	var split = load("res://scripts/core/mp_split.gd")
	var given = split.get("_mp")
	if split.get("child") == true and given is Dictionary and not given.is_empty():
		split._seats_on(session, given)
		_note_generals(given.get("forces", [0]), given.get("bots", {}), given.get("place", {}))
		return
	# The original seats at most three a side here, so more are seated once more, by our own book.
	var cfg = g.cfg
	if cfg == null:
		return
	var k: int = cfg.page_seats if big(Vector2i(cfg.page_sides, cfg.page_seats)) else cfg.side_seats
	if big(Vector2i(2, k)):
		seat_session(session, book(2, k, {"w1": 1}, cfg.seat_fill, cfg.seat_bots, not cfg.seat_bots.is_empty()), "w1")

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
