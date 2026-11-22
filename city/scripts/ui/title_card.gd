# The title of a chapter, shown when it starts: a band across the screen
# with "Chapter 2 · Oran", the chapter's name in big letters and a line of
# green, white and red. It fades in, stays a moment and fades out.
class_name TitleCard
extends Control

signal finished

const FLAG := [Color("#1f9d55"), Color("#ffffff"), Color("#d21f34")]

var hold := 2.2   # seconds it stays fully shown
var _band: PanelContainer
var _small: Label
var _title: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_band = UI.card(Color(0.13, 0.18, 0.21, 0.78), 0, Vector4(16, 12, 16, 14), false)
	_band.set_anchors_and_offsets_preset(PRESET_HCENTER_WIDE)
	_band.grow_vertical = GROW_DIRECTION_BOTH
	_band.offset_top = 26  # a little under the middle, clear of the toasts
	_band.offset_bottom = 26
	add_child(_band)
	var col := UI.vbox(2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_band.add_child(col)
	_small = UI.label("", 13, UI.GOLD, "body800")
	_small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_small)
	_title = UI.label("", 40, Color.WHITE, "display")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	var flag := UI.hbox(0)
	flag.alignment = BoxContainer.ALIGNMENT_CENTER
	for color in FLAG:
		var stripe := ColorRect.new()
		stripe.color = color
		stripe.custom_minimum_size = Vector2(34, 4)
		stripe.mouse_filter = MOUSE_FILTER_IGNORE
		flag.add_child(stripe)
	col.add_child(flag)


# Shows the card, then emits `finished`.
func show_card(small: String, title: String) -> void:
	_small.text = small.to_upper()
	_title.text = title
	visible = true
	modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.45)
	_tween.tween_interval(hold)
	_tween.tween_property(self, "modulate:a", 0.0, 0.5)
	_tween.tween_callback(close)


# Takes the card away now.
func close() -> void:
	if not visible:
		return
	if _tween:
		_tween.kill()
	visible = false
	finished.emit()
