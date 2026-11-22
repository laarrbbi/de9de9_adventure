# The story's dialogue box, at the bottom of the screen: who speaks (a round
# avatar in the speaker's colour with their initial, or their picture, their
# name and who they are) and what they say, typed on quickly. A tap, Space or Enter shows the
# whole line, then the next one; Skip closes it. The city keeps living
# behind it. `lines` are [speaker id, text], speakers from StoryData.
class_name Dialogue
extends Control

signal finished

const SPEED := 75.0   # letters typed per second
const WIDTH := 640.0
const TEXT_LINES := 3

var _lines := []
var _index := 0
var _typed := 0.0
var _panel: PanelContainer
var _avatar: PanelContainer
var _initial: Label
var _face: TextureRect
var _name: Label
var _role: Label
var _text: Label
var _count: Label
var _more: Label
var _skip: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP  # a tap anywhere is "next"
	visible = false

	_panel = UI.card(Color(1, 1, 1, 0.97), 20, Vector4(14, 10, 14, 10), true)
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.grow_vertical = GROW_DIRECTION_BEGIN
	_panel.custom_minimum_size.x = WIDTH
	_panel.offset_top = -12
	_panel.offset_bottom = -12
	add_child(_panel)
	var row := UI.hbox(12)
	_panel.add_child(row)

	_avatar = UI.card(UI.TEAL, 999, Vector4.ZERO, false)
	_avatar.custom_minimum_size = Vector2(58, 58)
	_initial = UI.label("", 28, Color.WHITE, "display")
	_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_avatar.add_child(_initial)
	_face = UI.picture("res://assets/nemla-head.png", Vector2(46, 46))
	_avatar.add_child(UI.centered(_face))
	var left := UI.vbox(0)
	left.add_child(_avatar)
	row.add_child(left)

	var col := UI.vbox(3)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	var head := UI.hbox(8)
	_name = UI.label("", 17, UI.INK, "display")
	head.add_child(_name)
	_role = UI.label("", 11, UI.MUTED, "body700")
	_role.size_flags_vertical = SIZE_SHRINK_END
	head.add_child(_role)
	head.add_child(UI.spacer())
	_skip = UI.button(W.t("talk.skip"), UI.FAINT, UI.MUTED, 12, Vector4(12, 0, 12, 0), 10, 24)
	UI.on_tap(_skip, func():
		Sfx.tap()
		skip_all())
	head.add_child(_skip)
	col.add_child(head)
	_text = UI.wrapped(UI.label("", 15, UI.INK, "body700"))
	_text.add_theme_constant_override("line_spacing", 1)
	_text.custom_minimum_size.y = TEXT_LINES * (UI.font("body700").get_height(15) + 1)
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	col.add_child(_text)
	var foot := UI.hbox(8)
	_count = UI.label("", 11, UI.MUTED, "body700")
	foot.add_child(_count)
	foot.add_child(UI.spacer())
	_more = UI.label(W.t("talk.next"), 11, UI.TEAL_INK, "body800")
	foot.add_child(_more)
	col.add_child(foot)


func is_open() -> bool:
	return visible


# Which line is shown, counting from 0, and whether it is all typed.
func line() -> int:
	return _index


func typed() -> bool:
	return not _typing()


# Shows these lines one by one; `finished` when the last one is closed.
func open(lines: Array) -> void:
	_lines = lines
	_index = 0
	visible = true
	_show()


# The whole line if it is still being typed, else the next line.
func advance() -> void:
	if not visible:
		return
	if _typing():
		_typed = INF
		_text.visible_characters = -1
		_more.modulate.a = 1.0
		return
	_index += 1
	if _index >= _lines.size():
		skip_all()
	else:
		_show()


func skip_all() -> void:
	if not visible:
		return
	visible = false
	_lines = []
	finished.emit()


func _typing() -> bool:
	return _typed < _text.text.length()


func _show() -> void:
	var line: Array = _lines[_index]
	var who: Dictionary = StoryData.CHARACTERS.get(line[0], {"name": str(line[0]), "role": "", "color": "#65cbc4"})
	var color := Color(who.color)
	var picture: String = who.get("picture", "")
	UI.restyle(_avatar, color.lightened(0.72) if picture != "" else color, color if picture != "" else Color(1, 1, 1, 0.9), 3)
	_initial.visible = picture == ""
	_initial.text = who.name.get_slice(" ", who.name.get_slice_count(" ") - 1).substr(0, 1)  # Z for Khalti Zohra
	_face.get_parent().visible = picture != ""
	if picture != "":
		_face.texture = UI.tex(picture)
	_name.text = who.name
	_name.add_theme_color_override("font_color", color.darkened(0.35))
	_role.text = who.get("role", "")
	_text.text = line[1]
	_typed = 0.0
	_text.visible_characters = 0
	_count.text = "%d / %d" % [_index + 1, _lines.size()]
	_more.modulate.a = 0.0


func _process(delta: float) -> void:
	if not visible or not _typing():
		return
	_typed += SPEED * delta
	if _typing():
		_text.visible_characters = int(_typed)
	else:
		_text.visible_characters = -1
		_more.modulate.a = 1.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		Sfx.tap()
		advance()


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		Sfx.tap()
		advance()
	elif event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		skip_all()
