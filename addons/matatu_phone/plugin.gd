@tool
extends EditorPlugin
## Puts matatu_phone.aar in the Android app. Only the Gradle build can take it; the plain build goes without, and the game copes.

var _part: Part


func _enter_tree() -> void:
	_part = Part.new()
	add_export_plugin(_part)


func _exit_tree() -> void:
	remove_export_plugin(_part)


class Part extends EditorExportPlugin:
	func _get_name() -> String:
		return "MatatuPhone"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["res://addons/matatu_phone/matatu_phone.aar"]) if get_option("gradle_build/use_gradle_build") else PackedStringArray()
