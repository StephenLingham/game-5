extends Node3D

const Rules = preload("res://scripts/consts.gd")
const MageAvatar = preload("res://scripts/mage_avatar.gd")
const Player = preload("res://scripts/player.gd")
const OFFSETS := [Vector3(-1.4, 0, 0.38), Vector3(1.4, 0, 0.38), Vector3(0, 0, 1.5)]

var player: Player
var members: Dictionary = {}
var followers: Array[MageAvatar] = []
var formation_probe := PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	process_physics_priority = 1
	var sphere := SphereShape3D.new()
	sphere.radius = 0.40
	formation_probe.shape = sphere
	formation_probe.collision_mask = 1

func add_mage(index: int) -> MageAvatar:
	var actor := player.avatar
	if not members.is_empty():
		actor = MageAvatar.new()
		actor.mage_color = Rules.MAGES[index].color
		actor.name = Rules.MAGES[index].name.replace(" ", "")
		add_child(actor)
		actor.global_position = player.global_position + OFFSETS[followers.size()]
		actor.face(-player.global_basis.z)
		followers.append(actor)
	members[index] = actor
	return actor

func _physics_process(delta: float) -> void:
	var origin := player.global_position
	var movement := Vector3(player.velocity.x, 0, player.velocity.z)
	formation_probe.transform = Transform3D(Basis.IDENTITY, origin + Vector3.UP * 0.85)
	var space := get_world_3d().direct_space_state
	for index in followers.size():
		var offset: Vector3 = OFFSETS[index]
		formation_probe.motion = offset
		var fraction := space.cast_motion(formation_probe)[0]
		var actor := followers[index]
		actor.global_position = origin + offset * fraction
		actor.move_pose(delta, movement, player.is_on_floor())
