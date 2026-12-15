extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Region = preload("res://scripts/armory_world.gd")
const Rules = preload("res://scripts/consts.gd")

var game: Campaign
var mode := "runner"
var stage := 0
var random_seed := 1337
var capture := false
var bought := false
var green_unlocks := -1
var unlocked_ids := PackedStringArray()
var starter_id := ""
var team_ids := PackedStringArray()
var use_ultimates := true
var lowest := 100.0
var peak := 0
var next_report := 30
var movement := Vector2.ZERO
var pick_order := ["damage", "count", "orbs", "rate", "spin", "radius", "size", "bounces", "slow", "push", "crit"]

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--arena="):
			stage = clampi(int(arg.get_slice("=", 1)) - 1, 0, Rules.ARENAS.size() - 1)
		elif arg.begins_with("--seed="):
			random_seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--pilot="):
			mode = arg.get_slice("=", 1)
		elif arg == "--bought":
			bought = true
		elif arg.begins_with("--green-unlocks="):
			green_unlocks = clampi(int(arg.get_slice("=", 1)), 0, 3)
		elif arg.begins_with("--unlocked="):
			unlocked_ids = arg.get_slice("=", 1).split(",", false)
		elif arg.begins_with("--starter="):
			starter_id = arg.get_slice("=", 1)
		elif arg.begins_with("--team="):
			team_ids = arg.get_slice("=", 1).split(",", false)
		elif arg == "--no-ultimates":
			use_ultimates = false
		elif arg == "--capture":
			capture = true
	_run.call_deferred()

func _run() -> void:
	seed(random_seed)
	game = load("res://campaign.tscn").instantiate()
	game.progress_path = "user://spellgarden_playtest_%d_%d_%d.cfg" % [stage, random_seed, Time.get_ticks_usec()]
	var progress := ConfigFile.new()
	progress.set_value("arenas", "open", stage + 1)
	progress.set_value("mages", "starter", "fire" if team_ids.is_empty() else team_ids[0])
	for mage in Rules.MAGES:
		progress.set_value("mage_prices", mage.id, 0 if mage.id in team_ids else mage.cost)
	progress.save(game.progress_path)
	root.add_child(game)
	current_scene = game
	await physics_frame
	game.rarity_rng.seed = random_seed
	var unlocked_pools := [[0, 1] if bought else [0], [0, 1, 2, 4], [1, 2, 3, 7], [6, 7, 8, 9] if bought else [1, 3, 5, 9]]
	if green_unlocks >= 0:
		unlocked_pools[0] = [0, 1, 2, 4].slice(0, green_unlocks + 1)
	var starter := -1
	for index in Rules.WEAPONS.size():
		if (index in unlocked_pools[stage] if unlocked_ids.is_empty() else Rules.WEAPONS[index].id in unlocked_ids):
			game.costs_remaining[index] = 0
		if Rules.WEAPONS[index].id == starter_id and game.costs_remaining[index] == 0:
			starter = index
	if not starter_id.is_empty() and starter < 0:
		push_error("Pilot starter must be unlocked")
		DirAccess.remove_absolute(game.progress_path)
		quit(1)
		return
	game.player.position = Region.arena_center(stage) + Vector3.UP * 0.04
	await _frames(3)
	if starter >= 0:
		game.spellbook.loadout([starter])
		game.player.set_weapon_color(Rules.WEAPONS[starter].color)
		game.hud.set_weapons(game.spellbook.spells)
	var starters := game.spellbook.spells.map(func(spell: Dictionary) -> String: return spell.data.name)
	print("Arena %d / seed %d / %s / %s" % [stage + 1, random_seed, mode, ", ".join(starters)])
	for tick in 60 * (int(Rules.CAMPAIGN_DURATION) + 5):
		if game.menu == Campaign.Menu.RESULTS or game.visit == null:
			break
		if game.menu == Campaign.Menu.LEVEL_UP:
			if capture:
				await _shot("upgrade")
				capture = false
			_choose_upgrade()
		lowest = minf(lowest, game.health)
		if tick % 12 == 0 and game.menu == Campaign.Menu.CLOSED:
			peak = maxi(peak, get_node_count_in_group("enemies"))
			_drive()
			if use_ultimates:
				_cast_ultimate()
		if game.elapsed + 0.01 >= next_report:
			_report()
			next_report += 30
		await physics_frame
	_set_input(Vector2.ZERO)
	lowest = minf(lowest, game.health)
	_report()
	var result := "LEFT" if game.visit == null else ("WIN" if game.won else "LOSS")
	var ranks := [] if game.visit == null else game.spellbook.spells.map(func(spell: Dictionary) -> int: return spell.level)
	print("RESULT %s | peak %d | low %.1f | guardian %s | ranks %s" % [result, peak, lowest, game.boss_defeated, ranks])
	DirAccess.remove_absolute(game.progress_path)
	quit(0 if game.menu == Campaign.Menu.RESULTS else 1)

func _cast_ultimate() -> void:
	var enemies := get_nodes_in_group("enemies")
	var near := 0
	for enemy in enemies:
		if enemy.position.distance_squared_to(game.player.position) < 12.0 ** 2:
			near += 1
	var finale := game.elapsed >= Rules.CAMPAIGN_FINALE_TIME
	for index in [3, 0, 4, 1, 2]:
		if index not in game.team or game.ultimates.remaining(index) > 0.0:
			continue
		if index in [3, 4] and not finale:
			continue
		if not finale and (enemies.size() < 8 or game.elapsed + Rules.MAGES[index].cooldown > 111.0):
			continue
		if finale and enemies.size() < 10 and (index != 4 or not is_instance_valid(game.guardian)):
			continue
		if index in [1, 2] and near < 6:
			continue
		if index == 4 and enemies.size() > 9:
			continue
		var event := InputEventKey.new()
		event.physical_keycode = KEY_1 + index
		event.pressed = true
		game._input(event)
		print("  %.2fs | %s" % [game.elapsed, Rules.MAGES[index].ultimate])

func _choose_upgrade() -> void:
	var index := 0
	var best := -INF
	for option in game.pending_offers.size():
		var offer := game.pending_offers[option]
		if offer.has("mage") or offer.has("weapon"):
			game.hud.choose_option(option)
			return
		var priority := float(pick_order.size() - pick_order.find(offer.stat))
		if offer.stat == "damage":
			priority += 1.35 / (1.0 + 0.13 * float(offer.spell.stats.damage))
		if priority > best:
			best = priority
			index = option
	game.hud.choose_option(index)

func _drive() -> void:
	if mode == "idle":
		return
	var world_origin := Vector2(game.player.position.x, game.player.position.z)
	var center := Region.arena_center(stage)
	var origin := world_origin - Vector2(center.x, center.z)
	var loot := Vector2.ZERO
	var nearest_pickup := INF
	var nearest_enemy := INF
	var closest_enemy_offset := Vector2.ZERO
	var forces := Vector2.ZERO
	var enemies := get_nodes_in_group("enemies")
	for pickup in get_nodes_in_group("pickups"):
		var delta := Vector2(pickup.position.x, pickup.position.z) - world_origin
		if delta.length_squared() < nearest_pickup:
			loot = delta
			nearest_pickup = delta.length_squared()
	for enemy in enemies:
		if enemy.defeated:
			continue
		var delta := world_origin - Vector2(enemy.position.x, enemy.position.z)
		var distance := delta.length()
		if distance < nearest_enemy:
			nearest_enemy = distance
			closest_enemy_offset = delta
		forces += delta.normalized() * maxf(0.0, (10.0 - distance) / 10.0)
	if mode == "collector":
		_set_input(loot.normalized() if nearest_pickup < INF else -origin.normalized() * 0.45)
		return
	var attraction := loot.normalized() * 1.1
	if nearest_pickup == INF:
		var tangent := origin.orthogonal().normalized()
		attraction = tangent * 0.7 - origin.normalized() * (origin.length() - 16.0) / 13.0
	var edge := Rules.CAMPAIGN_ARENA_HALF - 8.0
	var walls := Vector2(
		-signf(origin.x) * maxf(0.0, absf(origin.x) - edge) * 0.45,
		-signf(origin.y) * maxf(0.0, absf(origin.y) - edge) * 0.45)
	var wish := attraction + forces * 1.20 + walls
	if nearest_enemy < 4.25:
		wish = forces * 1.6 + walls * 1.1 + attraction * 0.28
	if nearest_enemy > 9.0 and nearest_pickup < 5.5:
		wish *= 0.2
	if mode == "cautious" and nearest_enemy < 8.0:
		wish = _escape_direction(origin, wish, enemies)
	var close_range: bool = game.spellbook.spells.size() == 1 and game.spellbook.spells[0].data.id in ["spinning_orbs", "arcane_field"]
	if close_range and nearest_enemy > 2.6 and nearest_enemy < INF and nearest_pickup >= 5.5 ** 2:
		var away := closest_enemy_offset.normalized()
		wish = away * clampf((4.0 - nearest_enemy) * 0.42, -1.0, 1.0) + away.orthogonal() * 0.52 + walls
	var need_slam_dash := false
	if game.slam_warning != null:
		var mark := game.slam_warning.position
		var escape := world_origin - Vector2(mark.x, mark.z)
		var slam_radius := game.guardian_slam_radius()
		if escape.length() <= slam_radius + 0.8:
			wish += (escape.normalized() if escape.length() > 0.1 else wish.normalized()) * 1.6
			need_slam_dash = escape.length() + Rules.PLAYER_WALK_SPEED * game.slam_clock < slam_radius
	movement = movement.lerp(wish.limit_length(), 0.75)
	var margin := Rules.CAMPAIGN_ARENA_HALF - 3.8
	if absf(origin.x) > margin and origin.x * movement.x >= 0.0:
		movement.x = -signf(origin.x) * 0.65
	if absf(origin.y) > margin and origin.y * movement.y >= 0.0:
		movement.y = -signf(origin.y) * 0.65
	_set_input(movement)
	Input.action_release("dash")
	var dash_end := origin + movement.normalized() * Rules.DASH_DISTANCE
	var can_dash := maxf(absf(dash_end.x), absf(dash_end.y)) < Rules.CAMPAIGN_ARENA_HALF - 1.4
	if can_dash and (nearest_enemy < 2.6 or need_slam_dash) and movement.length() > 0.5 and game.player.dash_cooldown <= 0.0:
		game.player.rotation.y = atan2(-movement.x, -movement.y)
		_set_input(Vector2(0, -1))
		Input.action_press("dash")

func _escape_direction(origin: Vector2, wish: Vector2, enemies: Array[Node]) -> Vector2:
	var best := -INF
	var chosen := Vector2.ZERO
	var center := Region.arena_center(stage)
	for index in 12:
		var direction := Vector2.from_angle(float(index) * TAU / 12.0)
		var end := origin + direction * 5.4
		if maxf(absf(end.x), absf(end.y)) >= Rules.CAMPAIGN_ARENA_HALF - 1.2:
			continue
		var clearance := 11.0
		for enemy in enemies:
			if enemy.defeated:
				continue
			var predicted := Vector2(enemy.position.x - center.x, enemy.position.z - center.z) + Vector2(enemy.velocity.x, enemy.velocity.z) * 0.42
			var approach := Geometry2D.get_closest_point_to_segment(predicted, origin + direction * 2.4, end)
			clearance = minf(clearance, predicted.distance_to(approach))
		var score := clearance + direction.dot(wish.normalized()) * 1.3 - end.length() * 0.07
		if score > best:
			best = score
			chosen = direction
	return chosen

func _set_input(direction: Vector2) -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(action)
	var rotated := direction.rotated(game.player.rotation.y)
	if absf(rotated.x) > 0.04:
		Input.action_press("move_left" if rotated.x < 0.0 else "move_right", absf(rotated.x))
	if absf(rotated.y) > 0.04:
		Input.action_press("move_forward" if rotated.y < 0.0 else "move_back", absf(rotated.y))

func _report() -> void:
	print("%.2fs | HP %.1f | level %d | kills %d | crystals %d | alive %d" % [game.elapsed, game.health, game.level, game.kills, game.run_crystals, get_node_count_in_group("enemies")])

func _frames(count: int) -> void:
	for tick in count:
		await physics_frame

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.testdata/spellgarden_%s.png" % label)
