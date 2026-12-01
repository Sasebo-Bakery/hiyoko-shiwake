@tool
extends EditorExportPlugin
## フォントのライセンス一覧を、遊ぶ人が読めるよう書き出し先のフォルダにコピーする

const LICENSE_PATH: String = "res://assets/fonts/FONT_LICENSES.txt"


func _get_name() -> String:
	return "FontLicenseExport"


func _export_begin(_features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
	var output_dir: String = path.get_base_dir()
	if output_dir.is_relative_path():
		output_dir = ProjectSettings.globalize_path("res://").path_join(output_dir)
	var error: Error = DirAccess.copy_absolute(
		ProjectSettings.globalize_path(LICENSE_PATH),
		output_dir.path_join(LICENSE_PATH.get_file())
	)
	if error != OK:
		get_export_platform().add_message(
			EditorExportPlatform.EXPORT_MESSAGE_ERROR,
			"Font License",
			"フォントのライセンス一覧をコピーできませんでした: %s" % error_string(error)
		)
