extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Player = preload("res://scripts/player.gd")
const MageHall = preload("res://scripts/mage_hall.gd")
const Region = preload("res://scripts/armory_world.gd")
const Rules = preload("res://scripts/consts.gd")
const Cutaway = preload("res://scripts/camera_cutaway.gd")

var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: Campaign = load("res://campaign.tscn").instantiate()
	game.progress_path = "user://camera_test_%d.cfg" % Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	var player := game.player
	player.set_physics_process(false)
	var original_distance := player.camera.global_position.distance_to(player.head.global_position)
	var min_pitch := Rules.CAMERA_PITCH_MIN_DEGREES
	var max_pitch := Rules.CAMERA_PITCH_MAX_DEGREES
	_expect(is_equal_approx(original_distance, 16.0), "the camera starts 16 metres from the pivot")
	_expect(is_equal_approx(player.camera_pitch.rotation_degrees.x, clampf(-45.0, min_pitch, max_pitch)),
		"the initial view is 45 degrees down within the configured bounds")
	player._apply_mouse_look(Vector2(180.0, -4000.0))
	_expect(is_equal_approx(player.camera_pitch.rotation_degrees.x, max_pitch), "mouse up reaches the configured maximum pitch")
	_expect(not is_zero_approx(player.head.rotation.y), "the mouse still orbits horizontally")
	_expect(is_zero_approx(player.head.global_basis.z.y), "the movement basis stays level")
	player._apply_mouse_look(Vector2(0.0, 4000.0))
	_expect(is_equal_approx(player.camera_pitch.rotation_degrees.x, min_pitch), "mouse down reaches the configured minimum pitch")
	player._apply_mouse_look(Vector2(0.0, -100.0))
	_expect(is_equal_approx(player.camera_pitch.rotation_degrees.x, minf(max_pitch, min_pitch + rad_to_deg(100.0 * player.mouse_sensitivity))),
		"reversing the mouse responds immediately at the limit")
	_expect(is_equal_approx(player.camera.global_position.distance_to(player.head.global_position), original_distance),
		"pitch controls do not change the orbit distance")

	player.head.rotation.y = 0.0
	player.camera_pitch.rotation_degrees.x = -30.0
	player.global_position = MageHall.CENTER + Vector3(0.0, 0.04, MageHall.RADIUS - 0.95)
	await _obstruction(player, original_distance, "hall")

	game.arena = Campaign.ARMORY
	game._show_location()
	player.global_position = Vector3(0.0, 0.04, Rules.ARMORY_HALF - 0.95)
	await _obstruction(player, original_distance, "crossroads")

	player.head.rotation.y = 0.0
	game.hud.set_location("Verdant Ruins", false, game.Rules.ARENAS[0].accent)
	player.global_position = Region.arena_center(0) + Vector3(0.0, 0.04, Rules.CAMPAIGN_ARENA_HALF - 0.95)
	await _obstruction(player, original_distance, "arena")

	var legacy := Player.new()
	root.add_child(legacy)
	legacy.set_physics_process(false)
	legacy._apply_mouse_look(Vector2(120.0, 130.0))
	_expect(legacy.camera.get_parent() == legacy.head and legacy.rotation.y < 0.0 and legacy.head.rotation.x < 0.0,
		"legacy first-person mouse look still turns the body and head")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("Camera test passed: fixed distance, pitch bounds, movement basis, wall collision, legacy mouse look")
	quit(0 if failures.is_empty() else 1)

func _obstruction(player: Player, original_distance: float, location: String) -> void:
	for frame in 4:
		await physics_frame
	var from := player.global_position + Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(from, player.camera.global_position, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	_expect(not hit.is_empty(), "the %s wall still blocks the physics sightline" % location)
	if not hit.is_empty():
		var blocker: Node = hit.collider
		if location == "hall":
			blocker = blocker.get_parent()
		var meshes := blocker.find_children("*", "MeshInstance3D", true, false)
		_expect(meshes.any(func(mesh: MeshInstance3D) -> bool:
			return mesh.material_override is ShaderMaterial and mesh.material_override.shader == Cutaway.WALL_SHADER),
			"the %s obstruction has a cutaway material" % location)
	_expect(is_equal_approx(player.camera.global_position.distance_to(player.head.global_position), original_distance)
		and is_equal_approx(player.camera.near, 0.45), "the %s wall does not alter the camera pose or near plane" % location)
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.testdata/camera-creator-%s.png" % location)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
