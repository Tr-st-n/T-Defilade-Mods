extends "res://scripts/logistics/facility.gd"
# A factory that remembers what each vehicle in its queue was ordered with. Host only.
const GEAR = preload("gear.gd")
static var buying := 0       # the mask of the purchase going on right now
static var fit: Callable     # (vehicle, mask)
var gear := []
var _next := 0

func order(unit := -1, paid := -1.0, men := -1, by_force := -1) -> void:
	_even(); super.order(unit, paid, men, by_force)
	while gear.size() < queue.size(): gear.append(buying)
	GEAR.core.say("vehicle_gear", "factory queue %s gear %s paid %s" % [queue, gear, queue_paid])

func cancel_at(i: int) -> Vector2:
	_even()
	var had := queue.size(); var back: Vector2 = super.cancel_at(i)
	if queue.size() < had and i >= 0 and i < gear.size(): gear.remove_at(i)
	return back

func tick(delta: float) -> void:
	_even(); _next = gear[0] if gear.size() else 0
	var had := queue.size(); super.tick(delta)
	if queue.size() < had: gear = gear.slice(had - queue.size())

func register_departure(vehicle: Vehicle) -> void:
	super.register_departure(vehicle)
	if _next and fit.is_valid(): fit.call(vehicle, _next)

func _even() -> void:
	while gear.size() < queue.size(): gear.append(0)
	if gear.size() > queue.size(): gear.resize(queue.size())
