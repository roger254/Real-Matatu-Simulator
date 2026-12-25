class_name Mats
extends RefCounted
## Shared materials. Every surface in the game comes from here, so the look can be tuned in one place.

static var _cache := {}


static func tex(n: String) -> Texture2D:
	for ext: String in ["jpg", "png"]:
		var p := "res://assets/tex/%s.%s" % [n, ext]
		if ResourceLoader.exists(p):
			return load(p)
	push_error("missing texture " + n)
	return null


static func _base(key: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


static func _orm(m: StandardMaterial3D, n: String) -> void:
	var t := tex(n)
	m.roughness_texture = t
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = t
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE


## Photographed ground and wall surfaces.
static func surface(n: String, normal := 1.0) -> StandardMaterial3D:
	if _cache.has(n):
		return _cache[n]
	var m := _base(n)
	m.albedo_texture = tex(n)
	m.roughness_texture = tex(n + "_orm")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.normal_enabled = true
	m.normal_texture = tex(n + "_n")
	m.normal_scale = normal
	m.metallic_specular = 0.35
	return m


static func facade(n: String) -> StandardMaterial3D:
	if _cache.has(n):
		return _cache[n]
	var m := _base(n)
	m.albedo_texture = tex(n)
	_orm(m, n + "_orm")
	return m


static func cutout(n: String) -> StandardMaterial3D:
	if _cache.has(n):
		return _cache[n]
	var m := _base(n)
	m.albedo_texture = tex(n)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.42
	m.roughness = 0.95
	m.metallic_specular = 0.1
	return m


static func overlay(n: String) -> StandardMaterial3D:
	if _cache.has(n):
		return _cache[n]
	var m := _base(n)
	m.albedo_texture = tex(n)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.75
	if n == "shadow":
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func plain(key: String, rough: float, metal := 0.0) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := _base(key)
	m.roughness = rough
	m.metallic = metal
	return m


static func trim() -> StandardMaterial3D:
	if _cache.has("trim"):
		return _cache["trim"]
	var m := _base("trim")
	m.vertex_color_use_as_albedo = false
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.albedo_texture = tex("trim_col")
	_orm(m, "trim_orm")
	return m


static func paint(n: String, tint := Color.WHITE) -> StandardMaterial3D:
	var key := n + tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := _base(key)
	m.vertex_color_use_as_albedo = false
	m.albedo_texture = tex(n)
	m.albedo_color = tint * Color(0.82, 0.8, 0.78)
	m.metallic = 0.12
	m.roughness = 0.3
	m.clearcoat_enabled = true
	m.clearcoat = 0.7
	m.clearcoat_roughness = 0.08
	return m


static func people() -> Material:
	if _cache.has("people"):
		return _cache["people"]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/people.gdshader")
	m.set_shader_parameter("albedo_tex", tex("people"))
	m.set_shader_parameter("moves", ImageTexture.create_from_image(Vehicles.MOVES))
	_cache["people"] = m
	return m


## For people from Vehicles.posed(), who keep still.
static func people_still() -> StandardMaterial3D:
	if _cache.has("people_still"):
		return _cache["people_still"]
	var m := _base("people_still")
	m.albedo_texture = tex("people")
	m.roughness = 0.8
	m.metallic_specular = 0.25
	return m


## Leaf clumps: shaded on both sides, with light showing through from behind.
static func leaves() -> StandardMaterial3D:
	if _cache.has("leaves"):
		return _cache["leaves"]
	var m := _base("leaves")
	m.albedo_texture = tex("leaves")
	m.albedo_color = Color(1.3, 1.2, 1.05)
	m.vertex_color_is_srgb = false
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true
	m.backlight = Color(0.20, 0.26, 0.08)
	m.roughness = 0.8
	m.metallic_specular = 0.2
	return m


## Palm fronds are cut out of their own picture.
static func palm() -> StandardMaterial3D:
	if _cache.has("palm"):
		return _cache["palm"]
	var m: StandardMaterial3D = leaves().duplicate()
	_cache["palm"] = m
	m.albedo_texture = tex("palm")
	return m


static func bark() -> StandardMaterial3D:
	if _cache.has("bark"):
		return _cache["bark"]
	var m := _base("bark")
	m.vertex_color_use_as_albedo = false
	m.albedo_texture = tex("bark")
	m.normal_enabled = true
	m.normal_texture = tex("bark_n")
	m.roughness = 0.95
	return m


static func stall() -> StandardMaterial3D:
	if _cache.has("stall"):
		return _cache["stall"]
	var m := _base("stall")
	m.albedo_color = Color(0.62, 0.6, 0.56)
	m.vertex_color_is_srgb = false
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.65
	return m
