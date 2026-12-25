class_name SignalLamps
extends Node3D
## The orange lamps on the corners of a vehicle. A vehicle only gets them the first time it signals.

const ORANGE := Color(1.0, 0.45, 0.04)
## model -> [front, rear]: the right-hand corners of the body at the height of its lamps. Models face -Z.
const AT := {
	"car": [Vector3(0.77, 0.61, -2.04), Vector3(0.77, 0.69, 2.07)],
	"hatch": [Vector3(0.72, 0.51, -1.79), Vector3(0.75, 0.76, 1.70)],
	"wagon": [Vector3(0.75, 0.66, -1.97), Vector3(0.75, 0.91, 2.06)],
	"suv": [Vector3(0.83, 0.83, -2.10), Vector3(0.84, 0.87, 2.13)],
	"lorry": [Vector3(0.99, 0.77, -3.62), Vector3(1.13, 0.87, 3.66)],
	"bus": [Vector3(1.03, 0.89, -4.91), Vector3(1.14, 1.00, 4.93)],
	"matatu_lite": [Vector3(0.74, 0.83, -2.26), Vector3(0.79, 1.08, 2.29)],
	"matatu": [Vector3(0.74, 0.83, -2.26), Vector3(0.79, 0.99, 2.31)],
	"nganya": [Vector3(0.90, 0.89, -3.37), Vector3(0.98, 1.02, 3.45)],
	"boda": [Vector3(0.20, 0.90, -0.68), Vector3(0.16, 0.75, 0.90)],
	"nyota": [Vector3(0.96, 0.80, -3.32), Vector3(1.04, 0.84, 3.50)],
	"sungura": [Vector3(0.57, 0.61, -1.62), Vector3(0.55, 0.67, 1.59)],
	"mzee": [Vector3(0.73, 0.50, -2.42), Vector3(0.79, 0.76, 2.36)],
	"shamba": [Vector3(0.73, 0.69, -2.23), Vector3(0.80, 0.84, 2.31)],
	"kifaru": [Vector3(0.66, 0.99, -2.17), Vector3(0.83, 0.94, 2.10)],
	"umeme": [Vector3(0.81, 0.45, -1.93), Vector3(0.86, 0.63, 2.02)],
}

static var _meshes := {}
static var _halo: Mesh

var _sides := {}             # -1 and 1: the lamps on that side


static func on(vehicle: Node3D, model: String, length: float, width: float) -> SignalLamps:
	var out := SignalLamps.new()
	vehicle.add_child(out)
	var at: Array = AT.get(model, [Vector3(width * 0.42, 0.8, -length * 0.46), Vector3(width * 0.42, 0.85, length * 0.46)])
	for side: int in [-1, 1]:
		var lamps := out._part(_glass(model, at, side))
		for corner: Vector3 in at:
			var glow := out._part(_glow())
			glow.position = Vector3((corner.x + 0.1) * side, corner.y, corner.z + signf(corner.z) * 0.14)
			glow.reparent(lamps, false)
		out._sides[side] = lamps
	out.show_side(0, false)
	return out


## Lights the lamps of one side; the others go dark.
func show_side(side: int, lit: bool) -> void:
	for s: int in _sides:
		_sides[s].visible = lit and s == side


func _part(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("lamp", true)
	add_child(mi)
	return mi


static func _glass(model: String, at: Array, side: int) -> Mesh:
	var key := "%s %s %d" % [model, at, side]
	if not _meshes.has(key):
		var k := Kit.new()
		for corner: Vector3 in at:
			k.box(CarLook.light(ORANGE, 1.5), Vector3(corner.x * side, corner.y, corner.z), Vector3(0.16, 0.12, 0.09), Basis.IDENTITY, 0.5, Color.WHITE, false)
		var made := k.node(false)
		_meshes[key] = made.mesh
		made.free()
	return _meshes[key]


static func _glow() -> Mesh:
	if _halo == null:
		var sheet := CarLook.glow_sheet(ORANGE, Vector2(0.85, 0.85), 0.8, true)
		_halo = sheet.mesh
		_halo.surface_set_material(0, sheet.material_override)
		sheet.free()
	return _halo
