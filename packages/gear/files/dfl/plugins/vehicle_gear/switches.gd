extends CanvasLayer
# The CAGE and APS switches, in free room of the buy panel while its vehicles tab is open. One pair for each vehicle that can
# have them. They stay as set. The vehicle's own card shows the price with them: in Skirmish the game asks price_of() for it
# (command_gear.gd), in Frontlines the card gets a copy of its unit's sheet with the price raised.
const GEAR = preload("gear.gd")
const AMBER := Color(0.93, 0.72, 0.33)
const INK := Color(0.93, 0.93, 0.90)
const VEHICLES := 3                         # the tab's number in rts_sidebar.gd
const W := 300.0
var box := PanelContainer.new()
var rows := HBoxContainer.new()
var shown := []                             # what the rows are for: [key, name, price]
var _parts := {}
var _left := 0.0

func _ready() -> void:
	layer = 40; name = "GearSwitches"
	var look := StyleBoxFlat.new(); look.bg_color = Color(0.06, 0.065, 0.06, 0.92); look.border_color = Color(1, 1, 1, 0.10)
	look.set_border_width_all(1); look.set_corner_radius_all(3); look.content_margin_left = 10; look.content_margin_right = 10; look.content_margin_top = 4; look.content_margin_bottom = 4
	box.add_theme_stylebox_override("panel", look); box.custom_minimum_size.x = W; box.mouse_filter = Control.MOUSE_FILTER_STOP
	rows.add_theme_constant_override("separation", 12); box.add_child(rows); add_child(box); box.hide()
	get_tree().process_frame.connect(_follow)

func _follow() -> void:
	_left -= get_process_delta_time()
	if _left > 0.0: return
	_left = 0.1
	var g := get_node_or_null("/root/Main"); var cmd = g.get("command") if g != null else null
	var bar = cmd.get("_rts_sidebar") if cmd != null and is_instance_valid(cmd) else null
	var up: bool = GEAR.open and bar != null and is_instance_valid(bar) and bar.visible and bar._ui_root != null and bar._ui_root.is_visible_in_tree() and bar._category == VEHICLES
	var now := (_front(g) if bar._train_bay() else _base(cmd, bar)) if up else []
	if g != null: _cards(g)
	box.visible = not now.is_empty()
	if now.is_empty(): return
	if now != shown: shown = now; _build()
	var at := _room(bar); box.position = at.position; box.size = at.size
	_figures()

# Frontlines: the gap above the first heading of the list, CARRIERS. Skirmish: under the list. Beside the panel if there is none.
func _room(bar) -> Rect2:
	var bay: Rect2 = bar._bay.get_global_rect(); var need := box.get_combined_minimum_size()
	if bar._train_bay():
		var list = _panel._drawer if _panel != null and is_instance_valid(_panel) else null
		if list != null and list.is_visible_in_tree() and not list._heads.is_empty():
			var all: Rect2 = list.get_global_rect(); var gap := float(list._heads[0][1]) - 13.0      # up to the top of the heading's letters
			if gap >= need.y: return Rect2(all.position.x, all.position.y + (gap - need.y) / 2.0, all.size.x, need.y)
	else:
		var foot := Rect2(bay.position.x, bay.end.y + 6.0, bay.size.x, need.y)
		if foot.end.y <= get_viewport().get_visible_rect().size.y - 2.0: return foot
	return Rect2(Vector2(bay.position.x - need.x - 10.0, bay.position.y), need)

# Frontlines: the price on the cards.
var _sheets := {}                           # card -> [its own sheet, the mask that is on it]
func _cards(g) -> void:
	var camp = g.get("campaign")
	if camp == null: _sheets.clear(); return
	if _panel == null or not is_instance_valid(_panel):
		_panel = null
		for n in camp.find_children("CampaignBasePanel", "Control", true, false): _panel = n
	if _panel == null or _panel.get("_drawer") == null: return
	for c in _sheets.keys(): if not is_instance_valid(c): _sheets.erase(c)
	for c in _panel._drawer.cards:
		if not GEAR.FRONT.has(str(c.d.get("id"))): continue
		if not _sheets.has(c): _sheets[c] = [c.d, 0]; GEAR.COST[c.d.id] = float(c.d.cost.supply)
		var had: Array = _sheets[c]; var m := mask_of(had[0].id) if GEAR.open else 0
		if m == had[1]: continue
		var sheet: Dictionary = had[0]
		if m: sheet = sheet.duplicate(); sheet.cost = sheet.cost.duplicate(); sheet.cost.supply += GEAR.price(had[0].cost.supply, m)
		had[1] = m; c.d = sheet; c.queue_redraw()
var _panel

# Skirmish: the tank and IFV cards that are there.
func _base(cmd, bar) -> Array:
	var out := []
	if not cmd.has_method("bare_price"): return out
	for t in bar._cards:
		if GEAR.KINDS.has(cmd.tool_hull(t)): out.append([t, load("res://scripts/vehicles/vehicle.gd").KIND_NAME_BASE[cmd.tool_hull(t)], cmd.bare_price(t)])
	return out

# Frontlines: a tank and an IFV, for whichever side.
func _front(g) -> Array:
	var out := []; var camp = g.get("campaign")
	if camp == null or camp.get("war") == null: return out
	for d in GEAR.FRONT: out.append([d, GEAR.FRONT_NAMES[d], GEAR.front_price(d)])
	return out

func mask_of(key) -> int: return int(GEAR.on.get(key, 0))

func flip(key, what: int) -> void:
	GEAR.on[key] = mask_of(key) ^ what; _left = 0.0

func _build() -> void:
	for c in rows.get_children(): rows.remove_child(c); c.queue_free()
	_parts.clear()
	for r in shown:
		var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 5); line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var who := _word(str(r[1]), 12, INK); line.add_child(who)
		var parts := {}
		for what: int in GEAR.ALL:
			var b := Button.new(); b.text = GEAR.NAMES[what]; b.toggle_mode = true; b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(38, 24); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_font_size_override("font_size", 11); b.tooltip_text = "+%d supply. %s" % [GEAR.price(r[2], what), GEAR.TELLS[what]]
			b.pressed.connect(flip.bind(r[0], what)); line.add_child(b); parts[what] = b
		rows.add_child(line); _parts[r[0]] = parts

func _figures() -> void:
	for key in _parts:
		var m := mask_of(key)
		for what in _parts[key]:
			var on: bool = m & what != 0; var b: Button = _parts[key][what]; b.set_pressed_no_signal(on)
			for look in ["normal", "hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(look, _face(on, look.begins_with("hover")))
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(c, Color(0.08, 0.07, 0.05) if on else INK)

var _faces := {}
func _face(on: bool, over: bool) -> StyleBoxFlat:
	var k := [on, over]
	if not _faces.has(k):
		var f := StyleBoxFlat.new(); f.set_corner_radius_all(2); f.set_border_width_all(1); f.border_color = AMBER if on else Color(1, 1, 1, 0.22)
		f.bg_color = (AMBER if on else Color(1, 1, 1, 0.05)).lightened(0.12 if over else 0.0); f.set_content_margin_all(3); _faces[k] = f
	return _faces[k]

func _word(text: String, size: int, ink: Color) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", ink); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
