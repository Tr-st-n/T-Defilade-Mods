extends "res://scripts/ui/team_roster.gd"
## The list of players in a match. The game finds a word for each colour from the colour itself, and has none for brown: it says ORANGE.

static func colour_word(c) -> String:
	return "BROWN" if c.v < 0.6 and c.h < 0.12 and c.s > 0.5 else super(c)
