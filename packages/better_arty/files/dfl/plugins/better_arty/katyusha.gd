extends "res://scripts/vehicles/bm13_launcher.gd"
# The game gives it 0.8 of the Grad's reach.
const MOST := 355.0
func reach_max() -> float: return minf(super.reach_max(), MOST)
func _too_far(at: Vector3) -> bool: return Vector2(at.x - global_position.x, at.z - global_position.z).length() > MOST
func refusal(at) -> String: return "OUT OF RANGE" if _too_far(at) else super.refusal(at)
func fire_mission(at, radius, count, standing) -> bool: return false if _too_far(at) else super.fire_mission(at, radius, count, standing)
