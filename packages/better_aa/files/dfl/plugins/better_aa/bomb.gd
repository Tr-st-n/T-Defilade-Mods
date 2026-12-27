extends "res://scripts/vehicles/bomber.gd"
# A guided bomb on its way down, in the shape of an aircraft, so that the game's own anti-air can lay on it. It is never
# launched, drawn or put among the game's aircraft: nothing but our anti-air knows about it.
var bomb: Node3D
func carry(g, b) -> void:
	bomb = b; game = g; team = b.team; hp = 1.0; live = true; dead = false
func _ready() -> void: set_process(false); set_physics_process(false)
func _process(_delta: float) -> void: pass
func _physics_process(_delta: float) -> void: pass
func _exit_tree() -> void: pass
func falling() -> bool: return not dead and is_instance_valid(bomb) and bomb.live
func follow() -> void: if is_instance_valid(bomb): global_position = bomb.global_position
func air_alive() -> bool: return falling()
func air_centre() -> Vector3: return global_position
func ir_point() -> Vector3: return global_position
func air_velocity() -> Vector3: return bomb.velocity_now() if falling() else Vector3.ZERO
func max_hp() -> float: return 1.0
func airframe_distance(p: Vector3) -> float: return p.distance_to(global_position)
func airframe_strike(_from_w: Vector3, _to_w: Vector3) -> Vector3: return Vector3.INF
func take_fire(_amount: float, _from := Vector3.INF) -> void: pass
func take_warhead(_through: float, _from: Vector3, _by: Node3D = null) -> void: pass
