extends RefCounted

static var materials: Dictionary = {}

static func material(color: Color, glow := false) -> StandardMaterial3D:
	var key := Vector2i(color.to_rgba32(), int(glow))
	if not materials.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.roughness = 0.82
		if glow:
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if color.a < 1.0:
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		materials[key] = paint
	return materials[key]

static func place(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var detail := MeshInstance3D.new()
	detail.mesh = mesh
	detail.position = at
	detail.material_override = material(color, glow)
	if glow:
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(detail)
	return detail

static func ball(parent: Node3D, at: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 8
	var piece := place(parent, mesh, at, color, glow)
	piece.scale = size
	return piece

static func gem(parent: Node3D, at: Vector3, size: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 4
	mesh.rings = 1
	var piece := place(parent, mesh, at, color, glow)
	piece.scale = size
	return piece

static func column(parent: Node3D, at: Vector3, bottom: float, top: float, height: float, color: Color, facets := 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = facets
	return place(parent, mesh, at, color)

static func ring(parent: Node3D, at: Vector3, radius: float, width: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - width * 0.5
	mesh.outer_radius = radius + width * 0.5
	mesh.rings = 40
	mesh.ring_segments = 6
	return place(parent, mesh, at, color, true)

static func sigil(parent: Node3D, at: Vector3, radius: float, color: Color) -> Node3D:
	var marks := Node3D.new()
	marks.position = at
	parent.add_child(marks)
	ring(marks, Vector3.ZERO, radius, 0.045, color)
	ring(marks, Vector3.ZERO, radius * 0.83, 0.036, color)
	for index in 8:
		var bearing := Vector3.FORWARD.rotated(Vector3.UP, TAU * index / 8.0)
		var rune := gem(marks, bearing * radius * 0.92, Vector3(0.15, 0.025, 0.38), color, true)
		rune.rotation.y = TAU * index / 8.0
	return marks
