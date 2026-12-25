extends "res://scripts/logistics/campaign_economy.gd"
## The game's Frontlines economy, with a fourth wallet on a side of four armies. main.gd puts it on the game's own object.

static var net = load("res://scripts/core/net.gd")

func purses(side: int) -> int:
	var session = net.get("session")
	if session != null and side < session.side_forces.size() and session.side_forces[side] == 4:
		return 4
	return super.purses(side)

## Called once, right after this script is put on: shares what each side of four has over four wallets.
func open_fourth() -> void:
	for side in fstock.size():
		if purses(side) != 4 or fstock[side].size() != 3:
			continue
		var each := {}
		for res in stock[side]:
			each[res] = stock[side][res] / 4.0
		fstock[side].append({})
		for purse in fstock[side]:
			for res in each:
				purse[res] = each[res]
		if side < lorry_income_f.size() and lorry_income_f[side].size() == 3:
			lorry_income_f[side].append(Vector2.ZERO)
			for f in 4:
				lorry_income_f[side][f] = lorry_income[side] / 4.0

## The game's list of caps has room for three armies a side. The fourth gets what the third has: it is the same for all.
func cap_of(side: int, force: int) -> int:
	return super.cap_of(side, 2 if force == 3 and purses(side) == 4 else force)
