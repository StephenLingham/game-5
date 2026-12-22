extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Art = preload("res://scripts/mage_art.gd")
const Cutaway = preload("res://scripts/camera_cutaway.gd")

const CENTER := Vector3(0.0, 0.0, 132.0)
const INNER_RADIUS := 22.0
const OUTER_RADIUS := 86.0
const DOOR_COUNT := 8
const SECTOR_ANGLE := TAU / DOOR_COUNT
const WALL_HEIGHT := 3.0

var floor_paint := StandardMaterial3D.new()
var wall_meshes: Dictionary = {}

static func sector_at(at: Vector3) -> int:
	var offset := Vector2(at.x - CENTER.x, at.z - CENTER.z)
	if offset.length_squared() <= INNER_RADIUS * INNER_RADIUS or offset.length_squared() >= OUTER_RADIUS * OUTER_RADIUS:
		return -1
	return posmod(roundi(atan2(offset.x, offset.y) / SECTOR_ANGLE), DOOR_COUNT)

static func contains_hub(at: Vector3) -> bool:
	return Vector2(at.x - CENTER.x, at.z - CENTER.z).length_squared() <= INNER_RADIUS * INNER_RADIUS

static func sector_center(sector: int) -> Vector3:
	return CENTER + _point(sector * SECTOR_ANGLE, (INNER_RADIUS + OUTER_RADIUS) * 0.5)

static func door_center(sector: int, half_width: float) -> Vector3:
	var depth := sqrt(INNER_RADIUS * INNER_RADIUS - half_width * half_width)
	return CENTER + _point(sector * SECTOR_ANGLE, depth)

static func has_spawn_clearance(sector: int, at: Vector3, margin: float) -> bool:
	var offset := (at - CENTER).rotated(Vector3.UP, -sector * SECTOR_ANGLE)
	var distance := Vector2(offset.x, offset.z).length()
	var side_clearance := offset.z * sin(SECTOR_ANGLE * 0.5) - absf(offset.x) * cos(SECTOR_ANGLE * 0.5)
	return distance >= INNER_RADIUS + margin and distance <= OUTER_RADIUS - margin and side_clearance >= margin

func build(half_door: float) -> void:
	position = CENTER
	floor_paint.vertex_color_use_as_albedo = true
	var hub := _surface()
	var door_angle := asin(half_door / INNER_RADIUS)
	var hub_stone := Color("a897bd")
	for sector in DOOR_COUNT:
		var stage: Dictionary = Rules.ARENAS[sector / 2]
		var angle := sector * SECTOR_ANGLE
		var edge := angle - SECTOR_ANGLE * 0.5
		var angles := [edge, edge + SECTOR_ANGLE * 0.125, edge + SECTOR_ANGLE * 0.25,
			angle - door_angle, angle + door_angle, angle + SECTOR_ANGLE * 0.25,
			edge + SECTOR_ANGLE * 0.875, edge + SECTOR_ANGLE]
		var wedge := _surface()
		for index in angles.size() - 1:
			var from: float = angles[index]
			var to: float = angles[index + 1]
			var inner_a := _point(from, INNER_RADIUS)
			var inner_b := _point(to, INNER_RADIUS)
			_triangle(hub, Vector3.ZERO, inner_b, inner_a, Color("bdaed1") if sector % 2 == 0 else Color("c6b6d9"))
			if index != 3:
				_wall(inner_a, inner_b, hub_stone)
			var outer_a := _point(from, OUTER_RADIUS)
			var outer_b := _point(to, OUTER_RADIUS)
			_wall(outer_a, outer_b, stage.stone)
			for band in 4:
				var r1 := lerpf(INNER_RADIUS, OUTER_RADIUS, band / 4.0)
				var r2 := lerpf(INNER_RADIUS, OUTER_RADIUS, (band + 1) / 4.0)
				var color: Color = stage.ground.darkened(0.06 if (index + band) % 2 == 0 else 0.14)
				var a := _point(from, r1)
				var b := _point(to, r1)
				var c := _point(from, r2)
				var d := _point(to, r2)
				_triangle(wedge, a, b, c, color)
				_triangle(wedge, b, d, c, color)
		_floor(wedge)
		_wall(_point(edge, INNER_RADIUS), _point(edge, OUTER_RADIUS), hub_stone)
		Art.sigil(self, sector_center(sector) - CENTER + Vector3.UP * 0.05, 4.1, Color(stage.accent, 0.85))
	_floor(hub)
	Art.ring(self, Vector3.UP * 0.046, 17.0, 0.075, Color("f2dbad"))
	Art.ring(self, Vector3.UP * 0.046, 16.4, 0.035, Color("e1c8f3"))

static func _point(angle: float, distance: float) -> Vector3:
	return Vector3(sin(angle), 0.0, cos(angle)) * distance

func _surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for point: Vector3 in [a, b, c]:
		surface.set_normal(Vector3.UP)
		surface.set_color(color)
		surface.add_vertex(point)

func _floor(surface: SurfaceTool) -> void:
	var floor := MeshInstance3D.new()
	floor.mesh = surface.commit()
	floor.material_override = floor_paint
	add_child(floor)
	floor.create_trimesh_collision()

func _wall(from: Vector3, to: Vector3, color: Color) -> void:
	var span := to - from
	var length := span.length() + 0.12
	var key := Vector2i(roundi(length * 100.0), color.to_rgba32())
	if not wall_meshes.has(key):
		var mesh := BoxMesh.new()
		mesh.size = Vector3(length, WALL_HEIGHT, 0.66)
		wall_meshes[key] = mesh
	var wall := StaticBody3D.new()
	wall.collision_mask = 0
	wall.position = (from + to) * 0.5 + Vector3.UP * WALL_HEIGHT * 0.5
	wall.rotation.y = atan2(-span.z, span.x)
	add_child(wall)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, WALL_HEIGHT, 0.66)
	collider.shape = shape
	wall.add_child(collider)
	Cutaway.apply(Art.place(wall, wall_meshes[key], Vector3.ZERO, color), true)
	var trim := BoxMesh.new()
	trim.size = Vector3(length, 0.15, 0.79)
	Cutaway.apply(Art.place(wall, trim, Vector3.UP * WALL_HEIGHT * 0.5, color.lightened(0.28)), true)
