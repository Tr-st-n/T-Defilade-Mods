extends "res://scripts/core/net_command.gd"
# Carries the switches from a joiner to the host, inside the order to buy.
const GEAR = preload("gear.gd")
var _gear_asked := 0

func send_order(cl, fn: String, args: Array) -> bool:
	if fn == "_buy_unit" and cl.has_method("gear_of"):
		args = args.duplicate(); args[0] = int(args[0]) | cl.gear_of(int(args[0])) << GEAR.SHIFT
	return super.send_order(cl, fn, args)

func _args_ok(fn: String, a: Array, team: int) -> bool:
	if fn == "_buy_unit" and a.size() > 0 and a[0] is int:
		_gear_asked = a[0] >> GEAR.SHIFT & 3
		a[0] &= (1 << GEAR.SHIFT) - 1
		GEAR.core.say("vehicle_gear", "order from team %d: tool %d gear %d" % [team, a[0], _gear_asked])
	return super._args_ok(fn, a, team)

func _apply_state(cl, st: Dictionary, from: int) -> String:
	GEAR.core.refit(cl, GEAR.command_script)
	if cl.has_method("gear_of"): cl.gear_ordered = _gear_asked
	return super._apply_state(cl, st, from)
