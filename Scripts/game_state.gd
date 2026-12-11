extends RefCounted
class_name GameState

## Character picked on the character select screen.
static var selected_character: String = ""
## True when this player created the session (Host), false for SinglePlayer / Join.
static var is_host: bool = false
