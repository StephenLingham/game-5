extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Art = preload("res://scripts/mage_art.gd")
const MageAvatar = preload("res://scripts/mage_avatar.gd")
const Cutaway = preload("res://scripts/camera_cutaway.gd")
const CENTER := Vector3(-146.0, 0.0, -146.0)
const RADIUS := 11.8
const STATION_RADIUS := 8.9
const STATION_REACH := 1.8
const STATION_ANGLES := [0.0, 53.0, -53.0, 106.0, -106.0]
const SPAWN := CENTER + Vector3(0, 0.04, 3.6)
const EXIT := CENTER + Vector3.BACK * 9.2
const STONE := Color("4c3e69")
const BRASS := Color("e8bd80")

var actors: Array[MageAvatar] = []
var pads: Array[Node3D] = []
var labels: Array[Label3D] = []
var seals: Array[MeshInstance3D] = []

static func contains(at: Vector3) -> bool:
	var offset := at - CENTER
	return Vector2(offset.x, offset.z).length_squared() <= RADIUS * RADIUS

static func station(index: int) -> Vector3:
	return CENTER + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(STATION_ANGLES[index])) * STATION_RADIUS

func station_at(at: Vector3) -> int:
	for index in Rules.MAGES.size():
		if station(index).distance_squared_to(at) < STATION_REACH ** 2:
			return index
	return -1

func _ready() -> void:
	position = CENTER
	_disk(self, Vector3.DOWN * 0.20, RADIUS + 0.40, 0.40, Color("807394"), true)
	_disk(self, Vector3.UP * 0.012, 6.4, 0.024, Color("594d78"))
	Art.ring(self, Vector3.UP * 0.032, 6.35, 0.085, BRASS)
	Art.ring(self, Vector3.UP * 0.037, 5.98, 0.032, Color("a595c2"))
	Art.sigil(self, Vector3.UP * 0.038, 2.35, Color("ac98cc"))
	Art.ring(self, Vector3.UP * 0.040, RADIUS - 0.80, 0.09, Color("aa91c2"))
	for segment in 32:
		var wall := Node3D.new()
		var angle := TAU * segment / 32.0
		wall.position = Vector3.BACK.rotated(Vector3.UP, angle) * RADIUS
		wall.rotation.y = angle
		add_child(wall)
		var shade := STONE if segment % 2 == 0 else Color("564771")
		Cutaway.apply(_block(wall, Vector3.UP * 1.7, Vector3(2.38, 3.4, 0.64), shade, true), true)
		Cutaway.apply(_block(wall, Vector3.UP * 3.36, Vector3(2.41, 0.17, 0.80), BRASS.darkened(0.23)), true)
		Cutaway.apply(_block(wall, Vector3.UP * 0.13, Vector3(2.42, 0.26, 0.78), STONE.darkened(0.25)), true)
	for index in Rules.MAGES.size():
		_build_station(index)

func _build_station(index: int) -> void:
	var mage: Dictionary = Rules.MAGES[index]
	var display := Node3D.new()
	display.position = station(index) - CENTER
	add_child(display)
	display.look_at(CENTER, Vector3.UP)
	var backdrop := display.position.normalized() * 1.95
	var frame := Node3D.new()
	frame.position = display.position + backdrop
	frame.rotation.y = display.rotation.y
	add_child(frame)
	Cutaway.apply(_block(frame, Vector3(0, 1.65, 0), Vector3(2.75, 2.95, 0.27), STONE.darkened(0.23)))
	for side in [-1, 1]:
		Cutaway.apply(Art.column(frame, Vector3(1.38 * side, 1.46, -0.03), 0.15, 0.12, 2.92, BRASS.darkened(0.31), 8))
		var lamp := Art.gem(frame, Vector3(1.39 * side, 3.04, -0.09), Vector3(0.37, 0.68, 0.37), mage.color, true)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Cutaway.apply(_block(frame, Vector3(0, 2.87, 0), Vector3(2.70, 0.14, 0.39), mage.color.darkened(0.24)))
	var title := _label(display, mage.name, Vector3(0, 2.86, 0), mage.color, 0.0105)
	title.font_size = 55
	var label := _label(display, "", title.position, Color("fff6df"), 0.0095)
	label.offset.y = -55.0
	labels.append(label)
	var lock_pad := Node3D.new()
	display.add_child(lock_pad)
	_disk(lock_pad, Vector3.UP * 0.055, 1.44, 0.11, STONE.darkened(0.24))
	var crystal: Color = Rules.CRYSTAL_COLORS[mage.currency]
	Art.sigil(lock_pad, Vector3.UP * 0.12, 1.30, crystal)
	Art.gem(lock_pad, Vector3.UP * 0.45, Vector3(0.46, 0.78, 0.46), crystal, true)
	pads.append(lock_pad)
	var actor := MageAvatar.new()
	actor.mage_color = mage.color
	display.add_child(actor)
	actors.append(actor)
	seals.append(Art.ring(display, Vector3.UP * 0.05, 1.21, 0.088, mage.color))

func update_station(index: int, remaining: int, selected: bool) -> void:
	var mage: Dictionary = Rules.MAGES[index]
	actors[index].visible = remaining == 0
	pads[index].visible = remaining > 0
	seals[index].visible = remaining == 0
	seals[index].material_override = Art.material(mage.color if selected else mage.color.darkened(0.46), true)
	labels[index].text = "%d %s crystals" % [remaining, Rules.CRYSTAL_NAMES[mage.currency].to_lower()] if remaining > 0 else ("Starting mage" if selected else "[F]  Choose")

func _label(parent: Node3D, value: String, at: Vector3, color: Color, pixel_size: float) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.outline_modulate = Color("281e3c")
	label.outline_size = 9
	label.pixel_size = pixel_size
	parent.add_child(label)
	return label

func _disk(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, solid := false) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 48
	Art.place(parent, mesh, at, color)
	if solid:
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		_solid(parent, at, shape)

func _block(parent: Node3D, at: Vector3, size: Vector3, color: Color, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var detail := Art.place(parent, mesh, at, color)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		_solid(parent, at, shape)
	return detail

func _solid(parent: Node3D, at: Vector3, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
