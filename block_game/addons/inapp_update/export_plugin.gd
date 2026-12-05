@tool
extends EditorExportPlugin
## Cascado 0.24: Android-плагин Google Play In-App Updates (Godot Android plugin v2).
##  • .aar с классом плагина — addons/inapp_update/bin/CascadoInAppUpdate.aar
##    (исходник и сборка — addons/inapp_update/android_src/, build_aar.sh);
##  • библиотека Google Play com.google.android.play:app-update — скачивается Gradle при сборке.
## Подключается только в Gradle-сборке (пресет «Android AAB» для Google Play). Обычный APK-пресет
## (готовый шаблон без Gradle) плагин не несёт: в такой сборке синглтона нет, scripts/app_update.gd молчит.

const PLUGIN_NAME := "CascadoInAppUpdate"
const AAR := "inapp_update/bin/CascadoInAppUpdate.aar"  # путь относительно res://addons/
## Должна совпадать с appUpdateVersion в android_src/gradle.properties
const APP_UPDATE_DEP := "com.google.android.play:app-update:2.1.0"


func _get_name() -> String:
	return PLUGIN_NAME


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _gradle() -> bool:
	return bool(get_option("gradle_build/use_gradle_build"))


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([AAR]) if _gradle() else PackedStringArray()


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([APP_UPDATE_DEP]) if _gradle() else PackedStringArray()
