extends "res://scripts/logistics/campaign_war.gd"
# The Frontlines war: takes the gear with an order to train a vehicle, has it paid for, and keeps it with the vehicle
# through the queue and the reserve to the unit on the map. Host only.
const GEAR = preload("gear.gd")
const ECONOMY := "campaign_economy"
var orders := []             # {entry, side, mask}: entries of the training queue bought with gear
var unit_gear := {}          # unit id -> mask
var unit_worn := {}          # unit id -> what was left of it (worn.gd pack)
var sending := []            # the reserve's rows on their way to becoming units

func economy():
	for s in systems:
		var q = s.get("queue")
		if q is Array and s.has_method("purses"): return s
	return null

func order(side: int, kind: String, args) -> String:
	if kind != "train" or not args is Dictionary or not GEAR.FRONT.has(str(args.get("def"))): return super.order(side, kind, args)
	var eco = economy()
	var before: Array = eco.queue[side].duplicate()
	var said: String = super.order(side, kind, args)      # for bots this comes back here once more, inside
	for e in eco.queue[side]:
		if before.any(func(b): return is_same(b, e)) or e.has("gear"): continue
		var force := int(e.get("force", 0)); var paid: Dictionary = e.get("paid", {}); var base := float(paid.get("supply", 0))
		# A joiner's order brings the joiner's switches. The host's own comes without, like those of bots, whose army is another.
		var mask := int(args.gear) & 3 if args.has("gear") else GEAR.mine(side, force, str(args.def))
		e["gear"] = mask; GEAR.COST[str(args.def)] = base
		if mask == 0: continue
		var extra := {"supply": GEAR.price(base, mask)}
		if not eco.can_pay(side, extra, force) or not eco.pay(side, extra, force):
			_take_back(eco, side, e, force)
			return "Not enough supply for it with the cage or APS."
		paid["supply"] = base + extra.supply; e["paid"] = paid
		orders.append({"entry": e, "side": side, "mask": mask})
		GEAR.core.say("vehicle_gear", "training %s with gear %d for army %d/%d, paid %s" % [args.def, mask, side, force, paid])
	return said

func _take_back(eco, side: int, e: Dictionary, force: int) -> void:
	for i in eco.queue[side].size():
		if is_same(eco.queue[side][i], e): eco.queue[side].remove_at(i); break
	for what in e.get("paid", {}): eco._refund(side, force, what, e.paid[what])

## What the entry that has just come out of the queue was bought with.
func trained(side: int, def, force: int) -> int:
	var eco = economy()
	for o in orders:
		var e: Dictionary = o.entry
		if o.side != side or str(e.get("def")) != str(def) or int(e.get("force", 0)) != force: continue
		if float(e.get("left", 0.0)) > 0.0 and eco.queue[side].any(func(q): return is_same(q, e)): continue
		orders.erase(o); return o.mask
	return 0

func add_unit_def(side: int, def: int, at: Vector2, dug: float = 0.0):
	var u = super.add_unit_def(side, def, at, dug)
	for r in sending:
		if str(r.get("def")) == str(def): sending.erase(r); _keep(u, int(r.get("gear", 0))); break
	return u

func _keep(u, mask: int) -> void:
	if u == null or mask == 0: return
	unit_gear[u.id] = mask
	GEAR.core.say("vehicle_gear", "unit %d (%s) of side %d has gear %d" % [u.id, u.label, u.side, mask])
