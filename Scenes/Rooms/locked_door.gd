# res://Scripts/LockedDoor.gd
extends StaticBody3D

## Emitted on the peer that pressed the door only. Wire to your HUD.
signal locked_feedback(message: String, duration: float)

@export_multiline var locked_message := "It won't budge. Something heavy is barricaded on the other side."
@export var message_duration := 2.5


func _ready() -> void:
	# So PlayerController._refresh_interaction_target() still finds it.
	add_to_group("interactable")


## Called by PlayerController.interact() on the closest target only.
func interact(_player: Node3D) -> void:
	locked_feedback.emit(locked_message, message_duration)
