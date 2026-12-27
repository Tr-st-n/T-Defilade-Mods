extends "res://scripts/weapons/fpv_pilot.gd"
# A drone flown by hand: the picture is lost at 820 m in the game, at twice that here.
func _range(pos) -> float: return super._range(pos) * 0.5
