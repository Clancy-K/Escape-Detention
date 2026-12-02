# res://Scripts/character_picker.gd
class_name CharacterPicker
extends RefCounted

## Finds the playable teen characters and returns one.
## pick(seed) is deterministic: every peer given the same seed resolves the same
## model, so multiplayer needs no syncing. pick_random() is self-contained and
## varies per run, for single-player testing.

const CHARACTER_DIR := "res://Scenes/Characters_3D/"
const NAME_FILTER := "teen"

## Used if the directory scan comes back empty (e.g. after an export).
const FALLBACK := [
	"res://Scenes/Characters_3D/female_teen_1.tscn",
	"res://Scenes/Characters_3D/female_teen_2.tscn",
	"res://Scenes/Characters_3D/male_teen.tscn",
	"res://Scenes/Characters_3D/male_teen_2.tscn",
]

## Bumped on every pick_random() call so two calls in the same frame differ.
static var _pick_counter := 0

static func all() -> Array[PackedScene]:
	var paths: Array[String] = []
	var dir := DirAccess.open(CHARACTER_DIR)
	if dir != null:
		dir.list_dir_begin()
		var entry := dir.get_next()
		while entry != "":
			if not dir.current_is_dir() and entry.get_extension() == "tscn" \
					and entry.to_lower().contains(NAME_FILTER):
				paths.append(CHARACTER_DIR + entry)
			entry = dir.get_next()
		dir.list_dir_end()

	if paths.is_empty():
		for path in FALLBACK:
			if ResourceLoader.exists(path):
				paths.append(path)
	paths.sort()

	var scenes: Array[PackedScene] = []
	for path in paths:
		var packed := load(path) as PackedScene
		if packed != null:
			scenes.append(packed)
	if scenes.is_empty():
		push_warning("CharacterPicker: no scenes containing '%s' in %s" % [NAME_FILTER, CHARACTER_DIR])
	return scenes

static func pick(seed_value: int) -> PackedScene:
	var scenes := all()
	if scenes.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = _mix(seed_value)
	var index := rng.randi_range(0, scenes.size() - 1)
	print("CharacterPicker: seed %d -> index %d of %d" % [seed_value, index, scenes.size()])
	print("ticks=", Time.get_ticks_usec(), " pid=", OS.get_process_id())
	return scenes[index]

## Self-contained random pick. Derives its own seed from sources that provably
## differ between runs, so it never depends on the engine's implicit seeding or
## on the caller passing anything in. Uses a local RNG, so global state is untouched.
static func pick_random() -> PackedScene:
	var s := _fresh_seed()
	print("CharacterPicker.pick_random(): fresh seed = %d" % s)
	return pick(s)

static func _fresh_seed() -> int:
	_pick_counter += 1
	var ticks := Time.get_ticks_usec()
	var unix_ms := int(Time.get_unix_time_from_system() * 1000.0)
	var pid := OS.get_process_id()
	var mixed := _mix(ticks ^ (unix_ms * 31) ^ (pid * 2654435761) ^ _pick_counter)
	print("  _fresh_seed: ticks=%d unix_ms=%d pid=%d counter=%d -> %d" % [ticks, unix_ms, pid, _pick_counter, mixed])
	return mixed

## PCG32 has no avalanche effect: seeds 1, 2, 3... give near-identical first
## outputs. Scramble first so nearby seeds spread across the whole array.
static func _mix(value: int) -> int:
	return hash(value)
