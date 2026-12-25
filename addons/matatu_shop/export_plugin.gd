@tool
extends EditorPlugin
## Adds Google's shop and ads to the Gradle build. The Java side is java/ShopPlugin.java, which tools/build_gradle.sh copies into
## the Android project. The build without Gradle gets nothing of this, so it has no internet, no ads and no shop.

## Google's official test app. The real AdMob app id replaces it together with the ad ids in scripts/shop/ads.gd.
const APP_ID := "ca-app-pub-3940256099942544~3347511713"

var _out: AndroidPart


func _enter_tree() -> void:
	_out = AndroidPart.new()
	add_export_plugin(_out)


func _exit_tree() -> void:
	remove_export_plugin(_out)
	_out = null


class AndroidPart extends EditorExportPlugin:
	func _get_name() -> String:
		return "MatatuShop"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _gradle() -> bool:
		return get_option("gradle_build/use_gradle_build") == true

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if not _gradle():
			return []
		# This ads library, not the newer "Next-Gen" one, is the one on Google's list for players who count as children somewhere.
		return ["com.google.android.gms:play-services-ads:25.6.0", "com.google.android.ump:user-messaging-platform:4.0.0", "com.android.billingclient:billing:9.1.0"]

	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		if not _gradle():
			return ""
		return """
		<meta-data android:name="org.godotengine.plugin.v2.MatatuShop" android:value="com.theangrybot254.shop.ShopPlugin" />
		<meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="%s" />
""" % APP_ID
