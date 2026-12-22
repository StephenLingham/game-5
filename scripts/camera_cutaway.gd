extends RefCounted

const WALL_SHADER = preload("res://scripts/camera_cutaway.gdshader")

static var materials: Dictionary = {}

static func apply(wall: MeshInstance3D, panel := false) -> void:
	var original := wall.material_override as StandardMaterial3D
	var unshaded := original.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	var key := Vector3i(original.albedo_color.to_rgba32(), roundi(original.roughness * 100.0), int(unshaded) + 2 * int(panel))
	if not materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = WALL_SHADER
		material.set_shader_parameter("tint", original.albedo_color)
		material.set_shader_parameter("roughness", original.roughness)
		material.set_shader_parameter("glow", unshaded)
		material.set_shader_parameter("panel", panel)
		materials[key] = material
	wall.material_override = materials[key]
