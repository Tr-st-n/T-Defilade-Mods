extends CanvasLayer
## Says in the main menu which mods are on, and in a banner when something needs attention. Uses nothing of the game but
## the menu's place, so it also works on a version of the game it doesn't know.

const MENU := "/root/Main/TesterMenu"
const AMBER := Color(0.93, 0.72, 0.33)
const NO_MENU_S := 60.0            # without a menu to go by, the text shows this long

var _line := Label.new()
var _banner := PanelContainer.new()
var _text := Label.new()
var _since := Time.get_ticks_msec()
var _small: Label                  # the game's own version line


func setup(line: String, warning: String) -> void:
	layer = 60
	_line.text = line
	_line.add_theme_color_override("font_color", AMBER)
	_line.add_theme_font_size_override("font_size", 11)
	add_child(_line)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.09, 0.08, 0.06, 0.94)
	box.border_color = AMBER
	box.border_width_left = 4
	box.set_content_margin_all(14)
	_banner.add_theme_stylebox_override("panel", box)
	_text.text = warning
	_text.add_theme_font_size_override("font_size", 18)
	_text.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	_banner.add_child(_text)
	add_child(_banner)
	_banner.visible = warning != ""
	for c in [_line, _banner, _text]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# Not _process: the game stops that at times.
	get_tree().process_frame.connect(_place)


func _place() -> void:
	var menu := get_node_or_null(MENU)
	visible = menu.visible if menu is CanvasLayer else Time.get_ticks_msec() - _since < NO_MENU_S * 1000.0
	if not visible:
		return
	var size := get_viewport().get_visible_rect().size
	var k := maxf(size.y / 900.0, 0.5)
	if menu != null and not is_instance_valid(_small):
		_small = menu.find_child("Expiry", true, false) as Label
	if is_instance_valid(_small) and _small.is_visible_in_tree():
		var at := _small.get_global_transform_with_canvas()
		_line.scale = at.get_scale()
		_line.position = at * Vector2(0.0, _small.size.y + 3.0)
	else:
		_line.scale = Vector2(k, k)
		_line.position = Vector2(size.x * 0.045, size.y - 30.0 * k)
	_banner.scale = Vector2(k, k)
	_banner.position = Vector2((size.x - _banner.size.x * k) / 2.0, 24.0 * k)
