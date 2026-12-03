extends Node3D

## Name of the idle clip inside the imported AnimationPlayer.
## Open your character's AnimationPlayer to see the exact name, then paste it here.
@export var idle_animation := "UAL1_Standard/Sitting_Idle"

func _ready():
	var anim := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null:
		push_warning("character_idle: no AnimationPlayer under '%s'" % name)
		return

	if anim.has_animation(idle_animation):
		anim.play(idle_animation)
	else:
		# Fallback: play the first clip so nothing stands frozen
		var clips := anim.get_animation_list()
		if clips.is_empty():
			push_warning("character_idle: '%s' has no animations" % name)
			return
		push_warning("character_idle: '%s' not found on '%s', using '%s'"
			% [idle_animation, name, clips[0]])
		anim.play(clips[0])
