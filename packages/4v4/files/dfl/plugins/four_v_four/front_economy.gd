extends "res://scripts/logistics/campaign_economy.gd"
## The game's Frontlines economy, with a wallet for each army of a side of four to six. main.gd puts it on the game's own object.

static var net = load("res://scripts/core/net.gd")

func purses(side: int) -> int:
	var session = net.get("session")
	if session != null and side < session.side_forces.size() and session.side_forces[side] > 3:
		return session.side_forces[side]
	return super.purses(side)

## Called once, right after this script is put on: shares what each big side has over all its wallets.
func open_more() -> void:
	for side in fstock.size():
		var n := purses(side)
		if n < 4 or fstock[side].size() != 3:
			continue
		var each := {}
		for res in stock[side]:
			each[res] = stock[side][res] / float(n)
		while fstock[side].size() < n:
			fstock[side].append({})
		for purse in fstock[side]:
			for res in each:
				purse[res] = each[res]
		if side < lorry_income_f.size() and lorry_income_f[side].size() == 3:
			while lorry_income_f[side].size() < n:
				lorry_income_f[side].append(Vector2.ZERO)
			for f in n:
				lorry_income_f[side][f] = lorry_income[side] / float(n)

## The game's list of caps has room for three armies a side. The others get what the third has: it is the same for all.
func cap_of(side: int, force: int) -> int:
	return super.cap_of(side, 2 if force > 2 and purses(side) > 3 else force)
