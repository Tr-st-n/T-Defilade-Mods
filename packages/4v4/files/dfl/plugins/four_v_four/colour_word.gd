extends CanvasLayer
## Stands in for the game's ui/team_roster.gd, the list of players in a match, which also has the word for each colour.
## The game finds that word from the colour itself and has none for brown: it says ORANGE. The list itself stays the
## game's: main.gd gives every new one its own script (roster.gd) as it enters the tree.
## Nothing here may preload or name a script of the game (see match_seats.gd).

const LAYER := 45
const AT := Vector2(12.0, 12.0)
const CHIP_H := 24.0
const PANEL_W := 300.0
const HEAD_H := 30.0
const ROW_H := 26.0
const PAD := 14.0
const INTRO_S := 10.0
const GAP := 6.0
const SEATS := ["w1", "w2", "e1", "e2"]

static var real                    # the game's own script, set by the core
static var _Chip                   # its constants, filled in by the core
static var _Panel
# The game's switches live in its own script. Both have to see the same value.
static var on:
	get: return real.on
	set(v): real.on = v
static var old_seat_accent:
	get: return real.old_seat_accent
	set(v): real.old_seat_accent = v
static var test_rows:
	get: return real.test_rows
	set(v): real.test_rows = v

var game

static func colour_word(c) -> String:
	return "BROWN" if c.v < 0.6 and c.h < 0.12 and c.s > 0.5 else real.colour_word(c)

static func seat_colour(lob, seat): return real.seat_colour(lob, seat)
static func _colour(side, force, two): return real._colour(side, force, two)
static func side_name(side): return real.side_name(side)
