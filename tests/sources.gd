## Finds every script of the game, for the tests that read the code.


static func all(folder := "res://scripts") -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder.path_join(file))
	for inside in DirAccess.get_directories_at(folder):
		found.append_array(all(folder.path_join(inside)))
	return found
