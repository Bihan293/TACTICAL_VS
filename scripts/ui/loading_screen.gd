class_name LoadingScreen
extends CanvasLayer

## Clean tactical loading screen driven by real asset-preload and world-build
## stages (zero fake sleep delays).

var _status: Label
var _bar_fill: ColorRect


func _ready() -> void:
	layer = 6
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.05, 1.0)
	add_child(bg)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.anchor_left = 0.5
	vbox.anchor_right = 0.5
	vbox.anchor_top = 0.5
	vbox.anchor_bottom = 0.5
	vbox.offset_left = -220.0
	vbox.offset_right = 220.0
	vbox.offset_top = -60.0
	vbox.offset_bottom = 60.0
	vbox.add_theme_constant_override("separation", 14)
	bg.add_child(vbox)

	var title: Label = Label.new()
	title.text = "DEPLOYING..."
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate = Color(0.92, 0.76, 0.32)
	vbox.add_child(title)

	var track: ColorRect = ColorRect.new()
	track.custom_minimum_size = Vector2(440, 12)
	track.color = Color(0.14, 0.16, 0.18)
	vbox.add_child(track)

	_bar_fill = ColorRect.new()
	_bar_fill.position = Vector2.ZERO
	_bar_fill.size = Vector2(0, 12)
	_bar_fill.color = Color(0.86, 0.64, 0.18)
	track.add_child(_bar_fill)

	_status = Label.new()
	_status.text = "Preparing operation..."
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.modulate = Color(0.82, 0.84, 0.86)
	vbox.add_child(_status)


func set_progress(fraction: float, text: String) -> void:
	if _bar_fill != null:
		_bar_fill.size.x = 440.0 * clampf(fraction, 0.0, 1.0)
	if _status != null:
		_status.text = text
