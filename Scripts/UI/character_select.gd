extends Node

@export var selection_camera: Camera3D
@export var confirm_window: Control
@export var highlight_light: SpotLight3D
@export var local_player_id := 1
@export var player_colors: Array[Color] = [
	Color(1.0, 0.85, 0.3),
	Color(0.3, 0.7, 1.0),
	Color(0.4, 1.0, 0.5),
	Color(1.0, 0.4, 0.8),
]

var _characters: Array = []
var _focused: Node3D = null
var _active: Node3D = null
var _previous_camera: Camera3D = null
var _locked := false

func _ready() -> void:
	if selection_camera == null:
		selection_camera = get_node_or_null("../CharacterSelectCamera")
	if confirm_window == null:
		confirm_window = get_node_or_null("../CharacterSelectUI/ConfirmWindow")
	if highlight_light == null:
		highlight_light = get_node_or_null("../HighlightLight")

	_characters = get_tree().get_nodes_in_group("selectable_characters")
	_characters.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	if _characters.is_empty():
		push_warning("character_select: no nodes in group 'selectable_characters'")

	for c in _characters:
		c.highlight_started.connect(_on_sequence_ready.bind(c))

	if confirm_window:
		confirm_window.hide()
		confirm_window.confirmed.connect(_on_confirmed)
		confirm_window.cancelled.connect(_on_cancelled)

	if highlight_light:
		highlight_light.visible = false
		highlight_light.light_color = player_colors[(local_player_id - 1) % player_colors.size()]

func _process(_delta: float) -> void:
	if highlight_light and highlight_light.visible and _focused:
		highlight_light.global_position = _focused.global_position + Vector3(0, 2.2, 0)

func _unhandled_input(event: InputEvent) -> void:
	if _locked or _active != null:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var clicked := _pick_at_mouse(event.position)
		if clicked:
			_focus(clicked)
			_start_sequence(clicked)
		return

	if event.is_action_pressed("Move_left"):
		_focus(_pick_directional(-1))
	elif event.is_action_pressed("Move_right"):
		_focus(_pick_directional(1))
	elif event.is_action_pressed("Move_forward"):
		_focus(_pick_random())
	elif event.is_action_pressed("Accept"):
		if _focused == null:
			_focus(_pick_directional(1))
		if _focused:
			_start_sequence(_focused)

func _focus(c: Node3D) -> void:
	if c == null:
		return
	_focused = c
	if highlight_light:
		highlight_light.visible = true

func _start_sequence(c: Node3D) -> void:
	if c == null or c.is_locked():
		return
	_active = c
	_focused = c
	if highlight_light:
		highlight_light.visible = true
	_previous_camera = get_viewport().get_camera_3d()
	if selection_camera:
		selection_camera.set_target(c)
		selection_camera.make_current()
	c.begin_highlight(selection_camera)

func _on_sequence_ready(c: Node3D) -> void:
	if c != _active:
		return
	if confirm_window:
		confirm_window.open()

func _on_confirmed() -> void:
	if _active:
		_active.confirm()
		_active = null
	_locked = true

func _on_cancelled() -> void:
	if _active:
		_active.cancel()
		_active.release_highlight()
		_active = null
	if _previous_camera:
		_previous_camera.make_current()

func _pick_at_mouse(pos: Vector2) -> Node3D:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var best: Node3D = null
	var best_d := 90.0
	for c in _characters:
		if c.is_locked():
			continue
		var sp := cam.unproject_position(c.global_position + Vector3.UP * 1.0)
		var d := sp.distance_to(pos)
		if d < best_d:
			best_d = d
			best = c
	return best

func _pick_directional(dir: int) -> Node3D:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var inv := cam.global_transform.affine_inverse()
	var current_x := 0.0
	if _focused:
		current_x = (inv * _focused.global_position).x
	var best: Node3D = null
	var best_dist := INF
	for c in _characters:
		if c == _focused or c.is_locked():
			continue
		var local: Vector3 = inv * c.global_position
		var dx: float = local.x - current_x
		if dir > 0 and dx <= 0.01:
			continue
		if dir < 0 and dx >= -0.01:
			continue
		var dist: float = -local.z
		if dist < best_dist:
			best_dist = dist
			best = c
	return best

func _pick_random() -> Node3D:
	var options: Array = []
	for c in _characters:
		if c != _focused and not c.is_locked():
			options.append(c)
	if options.is_empty():
		return null
	return options[randi() % options.size()]
