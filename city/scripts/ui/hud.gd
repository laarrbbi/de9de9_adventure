# What is on screen over the city: coins, the city and time, the job and
# its timer, the minimap, the buttons, messages, and the touch controls.
class_name Hud
extends Control

var controls: Controls
var minimap: Minimap
var _coins: Label
var _time: Label
var _job: PanelContainer
var _job_text: Label
var _job_info: Label
var _hint: Label
var _toasts: VBoxContainer
var _buttons := {}
var _labels := {}
# The story (set by StoryRunner each frame): its objective takes the banner
# when no job is under way, and a small line under the job's when one is.
var story_text := ""
var story_info := ""
var quiet := false   # hides the round buttons, while the story is talking
var _story: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	controls = Controls.new()
	add_child(controls)

	var money := UI.card(Color(1, 1, 1, 0.92), 999, Vector4(6, 4, 12, 4), true)
	var row := UI.hbox(6)
	row.add_child(UI.coin(22))
	_coins = UI.label("", 18, UI.INK, "display")
	row.add_child(_coins)
	money.add_child(row)
	money.position = Vector2(14, 12)
	add_child(money)
	_time = UI.label("", 12, Color.WHITE, "body800")
	_time.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	_time.add_theme_constant_override("outline_size", 4)
	_time.position = Vector2(18, 48)
	add_child(_time)

	_job = UI.card(Color(0.184, 0.247, 0.278, 0.88), 14, Vector4(14, 8, 14, 8), false)
	var jb := UI.vbox(2)
	_job_text = UI.label("", 14, Color.WHITE, "body800")
	_job_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_job_info = UI.label("", 12, UI.GOLD, "body800")
	_job_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	jb.add_child(_job_text)
	jb.add_child(_job_info)
	_story = UI.label("", 11, UI.PINK_SOFT, "body700")
	_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story.visible = false
	jb.add_child(_story)
	_job.add_child(jb)
	_job.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_job.grow_horizontal = GROW_DIRECTION_BOTH
	_job.position.y = 10
	add_child(_job)

	minimap = Minimap.new()
	minimap.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	minimap.size = Vector2(124, 124)
	minimap.position = Vector2(-138, 10)
	add_child(minimap)

	_toasts = UI.vbox(6)
	_toasts.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_toasts.grow_horizontal = GROW_DIRECTION_BOTH
	_toasts.position.y = 74
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_toasts)

	# round buttons, bottom right
	for spec in [["action", Vector2(-170, -96), 34, UI.GOLD], ["car", Vector2(-92, -150), 30, UI.CARD], ["jump", Vector2(-92, -66), 30, UI.CARD], ["phone", Vector2(-170, -184), 26, UI.RED]]:
		var b := _round(spec[0], spec[2], spec[3])
		b.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		b.position = spec[1] - Vector2(spec[2], spec[2])
		add_child(b)
		controls.buttons[spec[0]] = b
	_hint = UI.label("", 13, Color.WHITE, "body800")
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_hint.add_theme_constant_override("outline_size", 5)
	add_child(_hint)
	move_child(controls, get_child_count() - 1)


func _round(name: String, radius: float, fill: Color) -> PanelContainer:
	var b := UI.card(Color(fill, 0.9), int(radius), Vector4.ZERO, true)
	b.custom_minimum_size = Vector2(radius * 2, radius * 2)
	b.size = b.custom_minimum_size
	var l := UI.label("", 12 if radius < 30 else 13, Color.WHITE if fill == UI.RED else UI.INK, "body800")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(l)
	_buttons[name] = b
	_labels[name] = l
	return b


# What each button says now; an empty text hides it.
func set_button(name: String, text: String) -> void:
	_buttons[name].visible = text != "" and not quiet
	_labels[name].text = text


var street := ""  # the street Nemla is on, in a real city


func update(state: Dictionary, hour: float, city: String, job_place: String, dist: float) -> void:
	_coins.text = W.num(state.coins)
	_time.text = W.t("hud.time", {"city": W.t("city." + city), "time": "%d:%02d" % [int(hour), int(fmod(hour, 1.0) * 60)]})
	if street != "":
		_time.text += "\n" + street
	if state.mission.is_empty():
		_job_text.text = W.t("hud.noJob")
		_job_info.text = ""
		_job_info.visible = false
	else:
		_job_text.text = W.t("hud.go", {"what": Game.stage_text(), "place": job_place}) if state.mission.stage != "work" else Game.stage_text()
		var left := Missions.time_left(state)
		_job_info.visible = true
		_job_info.text = "%s · %s" % ["%d:%02d" % [int(maxf(left, 0) / 60), int(maxf(left, 0)) % 60] if left >= 0 else "+%d:%02d" % [int(-left / 60), int(-left) % 60], W.t("hud.dist", {"m": roundi(dist)})]
		_job_info.add_theme_color_override("font_color", UI.GOLD if left >= 0 else Color("#ff8a80"))
	_show_story(state.mission.is_empty())
	_job.reset_size()
	_job.position.x = (size.x - _job.size.x) / 2
	_toasts.position.y = maxf(74.0, _job.position.y + _job.size.y + 8.0)  # under the banner, however tall
	var action: Control = _buttons.action
	_hint.visible = false


# The story's objective: in the banner itself when there is no job, in a
# small line under the job when there is one. While the story is talking,
# a banner with no job in it is hidden.
func _show_story(no_job: bool) -> void:
	_job.visible = not (quiet and no_job)
	_story.visible = story_text != "" and not no_job
	_story.text = W.t("hud.story", {"what": story_text})
	if no_job and story_text != "":
		_job_text.text = story_text
		_job_info.text = story_info
		_job_info.visible = story_info != ""
		_job_info.add_theme_color_override("font_color", UI.PINK_SOFT)


func toast(text: String, kind := "") -> void:
	var gold := kind == "gold"
	var box := UI.card(Color(UI.GOLD, 0.95) if gold else Color(0.184, 0.247, 0.278, 0.92), 14, Vector4(14, 7, 14, 7), true)
	var l := UI.label(text, 13, UI.INK if gold else Color.WHITE, "body800")
	box.add_child(l)
	var holder := UI.centered(box)
	_toasts.add_child(holder)
	while _toasts.get_child_count() > 3:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	_toasts.reset_size()
	_toasts.position.x = (size.x - _toasts.size.x) / 2
	var tween := holder.create_tween()
	tween.tween_interval(2.8)
	tween.tween_property(holder, "modulate:a", 0.0, 0.3)
	tween.tween_callback(holder.queue_free)
