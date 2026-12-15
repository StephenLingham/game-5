extends Node3D

const Art = preload("res://scripts/mage_art.gd")

var mage_color := Color("a996d8")
var model: Node3D
var focus_gem: MeshInstance3D
var muzzle: Marker3D
var cloth: Array[MeshInstance3D] = []
var feet: Array[MeshInstance3D] = []
var step_phase := 0.0
var aim_time := 0.0

func _ready() -> void:
	model = Node3D.new()
	add_child(model)
	var robe := CylinderMesh.new()
	robe.top_radius = 0.28
	robe.bottom_radius = 0.45
	robe.height = 1.04
	robe.radial_segments = 8
	cloth.append(_avatar_mesh(robe, Vector3(0, 0.62, 0), Color("5672be")))
	Art.column(model, Vector3(0, 0.23, 0), 0.445, 0.426, 0.09, Color("ffd997"), 12)
	Art.column(model, Vector3(0, 0.83, 0), 0.342, 0.326, 0.10, Color("be84c6"), 12)
	var collar := CylinderMesh.new()
	collar.top_radius = 0.22
	collar.bottom_radius = 0.35
	collar.height = 0.23
	collar.radial_segments = 8
	_avatar_mesh(collar, Vector3(0, 1.07, 0), Color("ffe096"))
	var face := SphereMesh.new()
	face.radius = 0.22
	face.height = 0.45
	face.radial_segments = 12
	face.rings = 6
	_avatar_mesh(face, Vector3(0, 1.31, 0), Color("f2b794"))
	for side in [-1, 1]:
		Art.ball(model, Vector3(0.077 * side, 1.34, -0.197), Vector3(0.052, 0.070, 0.055), Color("3d3258"))
		Art.ball(model, Vector3(0.133 * side, 1.29, -0.169), Vector3(0.079, 0.046, 0.062), Color("e78b91"))
	var brim := CylinderMesh.new()
	brim.top_radius = 0.44
	brim.bottom_radius = 0.47
	brim.height = 0.10
	brim.radial_segments = 10
	cloth.append(_avatar_mesh(brim, Vector3(0, 1.48, 0), Color("8260b3")))
	var hat := CylinderMesh.new()
	hat.bottom_radius = 0.28
	hat.top_radius = 0.045
	hat.height = 0.54
	hat.radial_segments = 8
	var hat_top := _avatar_mesh(hat, Vector3(0.055, 1.77, 0.02), Color("7959b0"))
	hat_top.rotation.z = -0.20
	cloth.append(hat_top)
	Art.column(model, Vector3(0.016, 1.56, 0.02), 0.284, 0.257, 0.081, Color("f4b885")).rotation.z = -0.20
	Art.gem(model, Vector3(0.13, 1.71, 0.24), Vector3(0.085, 0.14, 0.043), Color("fff2ba"), true)
	var cape := BoxMesh.new()
	cape.size = Vector3(0.58, 0.85, 0.065)
	var cape_cloth := _avatar_mesh(cape, Vector3(0, 0.65, 0.34), Color("b672ab"))
	cape_cloth.rotation.x = 0.15
	cloth.append(cape_cloth)
	Art.gem(model, Vector3(0, 0.73, 0.393), Vector3(0.21, 0.32, 0.034), Color("ffe5a1"), true)
	var boots := BoxMesh.new()
	boots.size = Vector3(0.23, 0.22, 0.34)
	for x in [-0.19, 0.19]:
		feet.append(_avatar_mesh(boots, Vector3(x, 0.13, -0.06), Color("262036")))
	var staff := CylinderMesh.new()
	staff.top_radius = 0.055
	staff.bottom_radius = 0.07
	staff.height = 1.24
	staff.radial_segments = 6
	_avatar_mesh(staff, Vector3(0.54, 0.76, -0.36), Color("a97746")).rotation.x = -0.20
	var gem := SphereMesh.new()
	gem.radius = 0.14
	gem.height = 0.40
	gem.radial_segments = 5
	gem.rings = 1
	focus_gem = _avatar_mesh(gem, Vector3(0.54, 1.46, -0.49), mage_color)
	muzzle = Marker3D.new()
	muzzle.position = Vector3(0, 1.17, 0)
	add_child(muzzle)
	set_color(mage_color)

func _avatar_mesh(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	return Art.place(model, mesh, at, color)

func set_color(color: Color) -> void:
	mage_color = color
	for index in cloth.size():
		var shade := 0.34 if index == cloth.size() - 1 else 0.55
		cloth[index].material_override = Art.material(color.lerp(Color("30234b"), shade))
	set_focus_color(color)

func set_focus_color(color: Color) -> void:
	focus_gem.material_override = Art.material(color.lightened(0.28), true)

func aim(direction: Vector3) -> void:
	model.global_rotation.y = atan2(-direction.x, -direction.z)
	aim_time = 0.28

func face(direction: Vector3) -> void:
	model.global_rotation.y = atan2(-direction.x, -direction.z)

func move_pose(delta: float, direction: Vector3, grounded: bool) -> void:
	aim_time = maxf(0.0, aim_time - delta)
	var moving := direction.length_squared() > 0.64 and grounded
	if moving:
		step_phase += delta * 15.0
	if direction.length_squared() > 0.01 and aim_time <= 0.0:
		var facing := atan2(-direction.x, -direction.z)
		model.global_rotation.y = lerp_angle(model.global_rotation.y, facing, minf(1.0, delta * 14.0))
	model.position.y = move_toward(model.position.y, sin(step_phase * 2.0) * 0.036 if moving else 0.0, delta)
	for index in feet.size():
		var stride := sin(step_phase + index * PI) * 0.13 if moving else 0.0
		feet[index].position.z = move_toward(feet[index].position.z, -0.06 + stride, delta * 3.6)
		feet[index].position.y = 0.13 + maxf(0.0, -stride * 0.48)
