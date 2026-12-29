@tool
extends EditorPlugin

var _packer := Packer.new()


func _enter_tree() -> void:
	add_export_plugin(_packer)


func _exit_tree() -> void:
	remove_export_plugin(_packer)


## Godot leaves the skins folder alone because of its .gdignore, so its files have to be added by hand.
class Packer extends EditorExportPlugin:
	func _get_name() -> String:
		return "PackSkins"

	func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		for file in DirAccess.get_files_at("res://skins"):
			if file.get_extension() in ["png", "json"]:
				add_file("res://skins/" + file, FileAccess.get_file_as_bytes("res://skins/" + file), false)
