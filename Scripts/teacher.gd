extends CharacterBody3D

@export var trigger_distance: float = 4.0
@export var home: Node3D
@export var student_return_point: Node3D
@export var character_model: PackedScene

@export_group("Animation")
@export var idle_animation: StringName = &"Idle"
@export var walk_animation: StringName = &"Walk"
@export var jog_animation: StringName = &"Jog_Fwd"
@export var sprint_animation: StringName = &"Sprint"
@export var sit_animation: StringName = &"Sit"
@export var animation_blend := 0.2

@export_group("Minimap")
@export var idle_dot_material: ShaderMaterial = preload("res://Assets/Materials/minimap_dot_red.tres")
@export var chasing_dot_material: ShaderMaterial = preload("res://Assets/Materials/minimap_dot_grey.tres")

const WALKING_SPEED := 40.0
const CHASING_SPEED := 120.0
const ROTATION_SPEED := 6.0

var movement_speed: float = WALKING_SPEED


@onready var minimap_dot: MeshInstance3D = $MinimapDot
@onready var heist_music_player: AudioStreamPlayer = $HeistMusicPlayer
var heist_music_tween: Tween

var chasing := false:
	set(val):
		chasing = val
		if val:
			minimap_dot.mesh.surface_set_material(0, chasing_dot_material)
			movement_speed = CHASING_SPEED
			if heist_music_tween:
				heist_music_tween.kill()
			heist_music_player.volume_db = 0.0
			heist_music_player.play(0.0)
			#heist_music_player.volume_
		else:
			minimap_dot.mesh.surface_set_material(0, idle_dot_material)
			movement_speed = WALKING_SPEED
			
			heist_music_tween = get_tree().create_tween()
			heist_music_tween.tween_property(heist_music_player, "volume_db", -40.0, 3.0)
			heist_music_tween.tween_callback(heist_music_player.stop)

var in_immunity := false:
	set(val):
		in_immunity = val
		if val == true:
			get_tree().create_timer(5).timeout.connect(func(): in_immunity = false)



var navigation_agent: NavigationAgent3D
var target_update_timer: Timer
@onready var give_up_timer: Timer = $GiveUpTimer
#@onready var immunity_timer: Timer = $ImmunityTimer
#var players: Array[Node]
@onready var raycast: RayCast3D = $RayCast3D
@onready var capture_area: Area3D = $CaptureArea
@onready var detection_area: Area3D = $DetectionArea


var _anim_player: AnimationPlayer = null
var _current_animation: StringName = &""	
var _animation_keys: Dictionary = {}

@onready var sfx_animations: AnimationPlayer = $SFXAnimations
@onready var sfx_alert: AudioStreamPlayer3D = $AlertPlayer

const SFX_ANIM_RESET = &"RESET"
const SFX_ANIM_WALK = &"Walk"
const SFX_ANIM_JOG = &"Jog"
const SFX_ANIM_SPRINT = &"Sprint"


#const SPEED = 5.0
#const JUMP_VELOCITY = 4.5


func _ready() -> void:
	var character_node := character_model.instantiate()
	add_child(character_node)
	
	_anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	
	navigation_agent = $NavigationAgent3D
	navigation_agent.velocity_computed.connect(_on_velocity_computed)
	#navigation_agent.waypoint_reached.connect(print)
	navigation_agent.target_reached.connect(_on_target_reached)
	
	return_to_home()
	
	target_update_timer = $TargetUpdateTimer
	target_update_timer.timeout.connect(_update_target)
	
	#get_tree().create_timer(4).timeout.connect(call_deferred.bind("start_chasing"))


func return_to_home():
	set_movement_target(home.global_position)
	

func start_chasing() -> void:
	chasing = true
	#movement_speed = CHASING_SPEED
	_update_target()
	target_update_timer.start()
	in_immunity = true
	sfx_alert.play()
	#immunity_timer.start()

func stop_chasing() -> void:
	chasing = false
	#movement_speed = WALKING_SPEED
	target_update_timer.stop()
	print(target_update_timer.is_stopped())
	return_to_home()
	

func catch_student(player: PlayerController) -> void:
	player.global_position = student_return_point.global_position
	player.caught.emit()
	stop_chasing()


func _on_target_reached():
	if not chasing:
		print("reached target")
		stop_chasing()
		_set_animation.rpc(idle_animation)


func _on_give_up_timer_timeout() -> void:
	print("Ugh, I give up.")
	stop_chasing()
	pass # Replace with function body.


func set_movement_target(movement_target: Vector3):
	#navigation_agent.set_target_position(movement_target)
	navigation_agent.target_position = movement_target


func _physics_process(delta: float) -> void:
	global_position.y = 0
	
	var pointing_at = raycast.get_collider()
	#if chasing and immunity_timer.is_stopped():
	var chaseable_players = get_tree().get_nodes_in_group("chaseable_players")
	var detectable_players = detection_area.get_overlapping_bodies()
	var capturable_players = capture_area.get_overlapping_bodies()
	
	if chasing and not in_immunity:
		if len(capturable_players) > 0:
			if pointing_at is CharacterBody3D and pointing_at in capturable_players:
				give_up_timer.stop()
				print("I found you: %s" % pointing_at)
				catch_student(pointing_at)
			else:
				if give_up_timer.is_stopped():
					print("A student is nearby, but I can't see them.")
					give_up_timer.start()
		else:
			if not give_up_timer.is_stopped():
				give_up_timer.stop()
				print("Student left my detection area, resetting my give up timer.")
				
	else:
		if pointing_at in chaseable_players and pointing_at in detectable_players and not chasing:
			print("spotted player")
			start_chasing()
		
	
	#if raycast.is_colliding():
		#var with = raycast.get_collider()
		#if not chasing and with in players:
			#print("colliding with player")
			#start_chasing()
		#elif (
			#chasing  # actively chasing a student
			#and navigation_agent.is_navigation_finished()  # within range of a student
			#and with not in players  # not colliding with a student (i.e. an obstacle)
		#):
			## student is hiding, so give up
			#stop_chasing()


	# Do not query when the map has never synchronized and is empty.
	#if NavigationServer3D.map_get_iteration_id(navigation_agent.get_navigation_map()) == 0:
		#return
	if navigation_agent.is_navigation_finished():
		return

	var next_path_position: Vector3 = navigation_agent.get_next_path_position()
	#look_at(navigation_agent.get_next_path_position(), Vector3.UP, true)
	#transform.rotated(Vector3.UP)
	var direction = global_position.direction_to(next_path_position)
	var new_velocity: Vector3 = direction * movement_speed * delta
	
	if direction != Vector3.ZERO:
		var target_basis := Basis.looking_at(direction, Vector3.UP, true)
		basis = basis.slerp(target_basis, ROTATION_SPEED * delta)
	
	if direction.length_squared() > 0.01:
		_set_animation.rpc(jog_animation if chasing else walk_animation)
	else:
		_set_animation.rpc(idle_animation)
	
	#look_at(next_path_position, Vector3.UP, true)
	if navigation_agent.avoidance_enabled:
		navigation_agent.set_velocity(new_velocity)
	else:
		_on_velocity_computed(new_velocity)
	#global_position = next_path_position
	
	


func _on_velocity_computed(safe_velocity: Vector3):
	velocity = safe_velocity
	move_and_slide()


#func _on_waypoint_reached(_d) -> void:
	#_update_target()

func _update_target() -> void:
	if chasing:
		var players = get_tree().get_nodes_in_group("chaseable_players")
		if not players:
			stop_chasing()
			return
		var closest_player: PlayerController
		var shortest_distance := INF
		for player in players:
			var dist = global_position.distance_to(player.global_position)
			if dist < shortest_distance:
				closest_player = player
				shortest_distance = dist
		
		set_movement_target(closest_player.global_position)
		#print("Attempting to chase player (obj id %s): pos (%f, %f)" % [
			#closest_player, closest_player.global_position.x, closest_player.global_position.y
		#])


# ANIMATIONS

func _resolve_animation_key(animation: StringName) -> StringName:
	if _animation_keys.has(animation):
		return _animation_keys[animation]

	var key := &""
	if _anim_player != null:
		if _anim_player.has_animation(animation):
			key = animation
		else:
			for library_key in _anim_player.get_animation_library_list():
				var library := _anim_player.get_animation_library(library_key)
				if library != null and library.has_animation(animation):
					key = StringName("%s/%s" % [library_key, animation]) if library_key != &"" else animation
					break

	_animation_keys[animation] = key
	return key



func _set_walking_sfx(reference_animation: StringName) -> void:
	match reference_animation:
		idle_animation, sit_animation:
			sfx_animations.play(SFX_ANIM_RESET)
		walk_animation:
			sfx_animations.play(SFX_ANIM_WALK)
		jog_animation:
			sfx_animations.play(SFX_ANIM_JOG)
		sprint_animation:
			sfx_animations.play(SFX_ANIM_SPRINT)


@rpc("any_peer", "call_local", "unreliable")
func _set_animation(animation: StringName) -> void:
	if _anim_player == null or animation.is_empty() or animation == _current_animation:
		return
	var key := _resolve_animation_key(animation)
	if key.is_empty():
		return
	_current_animation = animation
	_anim_player.play(key, animation_blend)
	_set_walking_sfx(animation)
