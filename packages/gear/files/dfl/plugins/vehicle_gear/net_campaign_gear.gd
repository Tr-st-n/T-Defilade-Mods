extends "res://scripts/core/net_campaign.gd"
# Frontlines: a joiner's order to train a vehicle takes the switches with it to the host.
const GEAR = preload("gear.gd")

func send_submit(kind: String, args: Dictionary) -> void:
	super.send_submit(kind, GEAR.with_gear(kind, args))
