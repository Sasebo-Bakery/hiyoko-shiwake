@tool
extends EditorPlugin
## 書き出し時にフォントのライセンス一覧を同梱するエディタプラグイン

const FontLicenseExporter := preload("res://addons/font_license_export/font_license_exporter.gd")

var _exporter: FontLicenseExporter


func _enter_tree() -> void:
	_exporter = FontLicenseExporter.new()
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
