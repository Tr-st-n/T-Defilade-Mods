extends "../../lobby.gd"
## The game's lobby, with four a side after three for Frontlines. main.gd puts it on the game's lobby object.

func front_seats() -> int:
	if link != null and in_lobby() and str(link.lobby_data(lobby, KEY_FRONT_SEATS)) == "4":
		return 4
	return super.front_seats()

func step_front_seats() -> void:
	var now := front_seats()
	if now == 3 and i_am_owner():
		link.set_lobby_data(lobby, KEY_FRONT_SEATS, "4")
		fit_members()
		return
	if now == 4:
		if i_am_owner():
			link.set_lobby_data(lobby, KEY_FRONT_SEATS, "2")
			fit_members()
		return
	super.step_front_seats()
