extends "res://scripts/core/steam_link.gd"
# A Steam connection that exists only in memory: one lobby, one member. Nothing reaches Steam.
const ID := 109775240000000001
var data := {}
var mdata := {}
var limit := 0
func _init(): on = true; my_id = 76561190000000001; my_name = "Tester"
func _ready(): pass
func _process(_d): pass
func start(): return true
func name_of(i): return my_name if i == my_id else crowd[i][0] if crowd.has(i) else "Friend"
func create_lobby(_p, n): _make(n)
func create_room(n): _make(n)
func _make(n):
	limit = n
	(func(): lobby_created.emit(1, ID); lobby_joined.emit(ID, 0, false, 1)).call_deferred()
func set_member_limit(_l, n): limit = n; return true
func member_limit(_l): return limit
func member_count(_l): return 1 + crowd.size()
var crowd := {}                    # id -> [name, member data]
var friend := 0                    # a second member, if any
var friend_data := {}
func members_of(_l): return [my_id] + crowd.keys() if not crowd.is_empty() else [my_id] if friend == 0 else [my_id, friend]
func owner_of(_l): return my_id
func lobby_data(_l, k): return data.get(k, "")
func set_lobby_data(_l, k, v): 
	if data.get(k) == str(v): return true
	data[k] = str(v)
	for g in get_signal_list(): if g.name in ["lobby_data_update", "lobby_data_updated", "data_update"]: emit_signal.call_deferred(g.name, 1, ID, ID)
	return true
func member_data(_l, m, k): return (mdata if m == my_id else crowd[m][1] if crowd.has(m) else friend_data).get(k, "")
func set_member_data(_l, k, v): 
	if mdata.get(k) == str(v): return
	mdata[k] = str(v)
	for g in get_signal_list(): if g.name in ["lobby_data_update", "lobby_data_updated", "data_update"]: emit_signal.call_deferred(g.name, 1, ID, my_id)
func set_joinable(_l, _j): return true
func leave_lobby(_l): pass
func say_in_lobby(_l, _t): return true
func request_lobbies(_f): pass
func ask_lobbies(_w, _f, _d): pass
func blocked(_i): return false
