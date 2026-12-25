extends "res://scripts/core/net_lobby.gd"
## The game's lobby, which won't start while somebody lacks a plugin the match needs. matching.gd puts it in place.
## A plugin that changes the lobby extends this file.

var dfl_matching = null

func can_start() -> String:
	var why: String = super.can_start()
	return why if why != "" or dfl_matching == null else dfl_matching.mismatch(self)
