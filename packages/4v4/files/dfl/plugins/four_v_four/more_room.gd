extends "res://scripts/core/net.gd"
## In the battle's own process: room for the host's window and eleven others. The game opens it for eight.

const MOST := 12

func host(port = null, upnp = null, stun = null):
	max_peers = maxi(max_peers, MOST)
	return super.host(port, upnp, stun)
