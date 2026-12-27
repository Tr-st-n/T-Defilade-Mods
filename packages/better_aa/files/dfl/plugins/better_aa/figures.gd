extends RefCounted
# What changes, against the game's own figures (in the comments). Metres, seconds, metres a second.
# `x` multiplies the game's figure, `to` replaces it.
const HULL := {
	# reach 230, lock 1.0, a round's hit 0.075, sd = when a shell bursts by itself (1.0-1.3)
	"FLAKPANZER": {"to": {"reach": 440.0, "lock": 0.35, "sd": Vector2(2.0, 2.3)},
		"x": {"hit": 2.6, "heli_hit": 3.4, "spread": 0.7, "aim_err": 0.6, "air_spread": 0.7, "air_err": 0.6, "track_lag": 0.6, "traverse": 1.3, "elev_rate": 1.4}},
	# reach 260, search 370, lock 1.6
	"KUB": {"to": {"reach": 440.0, "search": 600.0, "lock": 1.2, "salvo_gap": 1.8, "follow_up": 2.5}, "x": {"traverse": 1.5, "elev_rate": 1.5}},
}
const MISSILE := {
	# shoulder-fired at a helicopter: near and slow, where the fast missile below overshoots. Flares fool it less (seduce 0.33)
	"heli": {"to": {"reach": 300.0, "life": 8.0}, "x": {"v_max": 1.2, "boost_a": 1.2, "sustain_a": 1.2, "g_lim": 1.8, "nav": 1.1, "seduce": 0.65, "sigma": 0.8}},
	# shoulder-fired at anything else: reach 190, life 8, v_max 96
	0: {"to": {"reach": 400.0, "life": 8.0}, "x": {"v_max": 2.2, "boost_a": 2.2, "sustain_a": 2.2, "g_lim": 2.8}},
	# KUB: reach 260, life 9.5, v_max 128
	1: {"to": {"reach": 440.0, "life": 10.0}, "x": {"v_max": 1.6, "boost_a": 1.6, "sustain_a": 1.6, "g_lim": 1.7, "sigma": 1.0}},
}
# Guided bombs: the chance that one round brings it down, less the further away it is. The KUB is too slow for them.
const BOMB := {"FLAKPANZER": 0.045}

static func changed(was: Dictionary, by: Dictionary) -> Dictionary:
	var out := was.duplicate()
	for k in by.to: if out.has(k): out[k] = by.to[k]
	for k in by.x: if out.has(k): out[k] = out[k] * by.x[k]
	return out
