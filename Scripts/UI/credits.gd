extends Control

@export var scroll_speed := 70.0        # pixels / second
@export var end_hold := 2.0
@export var end_scene: PackedScene      # menu, or leave empty

@onready var _content: VBoxContainer = $Clip/Content

func _ready() -> void:
	$Clip.clip_contents = true
	await get_tree().process_frame       # one frame so the VBox knows its height

	var view_h := get_viewport_rect().size.y
	_content.position.y = view_h         # start just below the screen
	var travel := view_h + _content.size.y

	var tw := create_tween() \
		.set_trans(Tween.TRANS_LINEAR) \
		.set_ignore_time_scale(true)
	tw.tween_property(_content, "position:y", -_content.size.y, travel / scroll_speed)
	await tw.finished

	await get_tree().create_timer(end_hold).timeout
	if end_scene:
		get_tree().change_scene_to_packed(end_scene)
