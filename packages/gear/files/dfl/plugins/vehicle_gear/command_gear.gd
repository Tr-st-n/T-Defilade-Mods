extends "res://scripts/ui/command.gd"
# The player's buy panel: which switches are on, what that costs, and passing it on with the purchase.
# On the host there is one of these for every joiner too, whose mask comes with the order (see net_command_gear.gd).
var gear_ordered := -1       # >= 0 while the host carries out a joiner's order

func gear_kind(t: int) -> int: return tool_hull(t)

func gear_of(t: int) -> int:
	if not GEAR.open or not GEAR.KINDS.has(tool_hull(t)): return 0
	return gear_ordered if gear_ordered >= 0 else int(GEAR.on.get(t, 0))

func bare_price(t: int) -> float: return super.price_of(t)

func price_of(t: int) -> float:
	var base: float = super.price_of(t)
	return base + GEAR.price(base, gear_of(t))

func _buy_unit_now(t: int, play_ring_sound: bool, below: bool) -> bool:
	GEAR.facility_script.set("buying", gear_of(t))
	var ok: bool = super._buy_unit_now(t, play_ring_sound, below)
	GEAR.facility_script.set("buying", 0)
	return ok

const GEAR = preload("gear.gd")
