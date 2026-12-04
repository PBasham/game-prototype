extends Node
## Autoload "SaveManager": where saves live and how they're versioned.
##
## Characters and worlds are saved separately (one character can visit many worlds).

var character_dir: String = "user://characters"
var world_dir: String = "user://worlds"
const CHARACTER_EXT := ".gpchar"
const WORLD_EXT := ".gpworld"


func _ready() -> void:
	use_root("user://")
	

func use_root(root: String) -> void:
	character_dir = root.path_join("characters")
	world_dir = root.path_join("worlds")
	for dir: String in [character_dir, world_dir]:
			DirAccess.make_dir_recursive_absolute(dir)

func character_path(slot_name: String) -> String:
	return character_dir.path_join(slot_name.validate_filename() + CHARACTER_EXT)


func world_path(world_name: String) -> String:
	return world_dir.path_join(world_name.validate_filename() + WORLD_EXT)


func list_characters() -> PackedStringArray:
	return _list(character_dir, CHARACTER_EXT)


func list_worlds() -> PackedStringArray:
	return _list(world_dir, WORLD_EXT)


func _list(dir: String, ext: String) -> PackedStringArray:
	var names := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return names
	for file_name in DirAccess.get_files_at(dir):
		if file_name.ends_with(ext):
			names.append(file_name.trim_suffix(ext))
	return names
