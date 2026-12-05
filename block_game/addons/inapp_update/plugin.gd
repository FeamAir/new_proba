@tool
extends EditorPlugin
## Cascado 0.24: подключает экспорт-плагин In-App Updates (addons/inapp_update/export_plugin.gd).
## Работает только в редакторе / при экспорте; в игру этот файл не попадает (exclude_filter пресетов).

var _export


func _enter_tree() -> void:
	_export = preload("res://addons/inapp_update/export_plugin.gd").new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null
