extends CanvasLayer
## Full-screen black overlay that outlives scene changes.

var _rect: ColorRect

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps working even if you pause

	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func fade_to_black(duration := 1.0) -> void:
	await _fade(1.0, duration)

func fade_from_black(duration := 1.0) -> void:
	await _fade(0.0, duration)

func _fade(target_alpha: float, duration: float) -> void:
	var tw := create_tween()
	tw.tween_property(_rect, "color:a", target_alpha, duration)
	await tw.finished
