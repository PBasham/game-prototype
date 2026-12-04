extends GutHookScript

const TEST_ROOT : String = "user://test_save"

## Removes all files / folders from previous test run and swaps root with test directory.
func run() -> void:
	_delete_folder(TEST_ROOT)
	SaveManager.use_root(TEST_ROOT)	

## Deletes all files / folders recursively
func _delete_folder(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for folder in DirAccess.get_directories_at(path):
		_delete_folder(path.path_join(folder))
	DirAccess.remove_absolute(path)
