extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Region = preload("res://scripts/armory_world.gd")
const Hall = preload("res://scripts/mage_hall.gd")
const Rules = preload("res://scripts/consts.gd")
const Enemy = preload("res://scripts/enemy.gd")

var game: Campaign
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(67)
	game = load("res://campaign.tscn").instantiate()
	game.progress_path = "user://mage_team_test_%d.cfg" % Time.get_ticks_usec()
	root.add_child(game)
	current_scene = game
	await _frames(5)
	var hall := game.world.mage_hall
	_expect(game.arena == Campaign.MAGE_HALL and hall.actors[0].visible and hall.pads[1].visible and not hall.actors[1].visible,
		"the round hall shows the starting Fire Mage and a floor pad for the locked Frost Mage")
	await _snapshot("hall")
	_go(Hall.station(1))
	await _frames(5)
	_press(KEY_F)
	_expect(game.starter_mage == 0, "a locked mage cannot be selected")
	game.balances = [12, 16, 16, 20]
	await _frames(58)
	var partial := game.mage_costs[1]
	_expect(partial > 0 and partial < 12 and game.balances[0] == partial, "the floor pad spends the correct currency gradually")
	_go(Hall.SPAWN)
	await _frames(15)
	var saved := Campaign.new()
	saved.progress_path = game.progress_path
	saved._load_progress()
	_expect(game.mage_costs[1] == partial and saved.mage_costs[1] == partial, "partial mage purchases survive walking away and reloading")
	saved.free()
	await _buy_mage(1)
	_press(KEY_F)
	_expect(game.starter_mage == 1 and hall.actors[1].visible and not hall.pads[1].visible, "the unlocked model replaces the pad and F selects the starter")
	await _buy_mage(3)
	await _buy_mage(4)
	_go(Hall.EXIT)
	await _frames(6)
	_expect(game.arena == Campaign.ARMORY, "the hall portal connects to the crossroads and arenas")
	_go(Region.HALL_PORTAL)
	await _frames(6)
	_expect(game.arena == Campaign.MAGE_HALL, "the crossroads portal returns to the hall")
	_go(Region.arena_center(0))
	await _frames(4)
	_expect(game.team == [1] and game.party.followers.is_empty() and game.spellbook.has_spell(Rules.Weapon.FROST_BOLT), "the visit starts with the chosen mage alone")
	await _clear_enemies()
	await _recruit_one()
	await _recruit_one()
	await _recruit_one()
	_expect(game.team.size() == 4 and game.spellbook.spells.size() == 4 and game.party.followers.size() == 3 and game._available_recruits().is_empty(),
		"XP recruits three visible teammates and the party caps at four")
	_expect(game.xp_goal == 54, "the XP goal increases when a mage joins")
	await _test_formation()
	await _test_targeting()
	await _test_auras()
	await _test_ultimates()
	await _test_next_visit()
	DirAccess.remove_absolute(game.progress_path)
	print("Mage hall and team checks %s" % ("passed" if failures == 0 else "failed (%d)" % failures))
	quit(0 if failures == 0 else 1)

func _buy_mage(index: int) -> void:
	_go(Hall.station(index))
	await _frames(245)
	_expect(game._mage_unlocked(index), "the hall sells mage %d for its crystal color" % index)

func _recruit_one(mage_index := -1) -> void:
	game._on_pickup("arena_xp", game.xp_goal)
	await _frames(3)
	for option in game.pending_offers.size():
		var mage: int = game.pending_offers[option].get("mage", -1)
		if mage >= 0 and (mage_index < 0 or mage == mage_index):
			var shortcut := "[%d] %s" % [game.team.size() + 1, Rules.MAGES[mage].ultimate]
			var labels := game.hud.actions[option].find_children("*", "Label", true, false)
			_expect(labels.any(func(label: Label) -> bool: return label.text.ends_with(shortcut)),
				"the shop previews the next party slot as the recruit's ultimate key")
			_press(KEY_1 + option)
			await _frames(2)
			return
	_expect(false, "level-up offers an unlocked mage while a slot is open")

func _test_formation() -> void:
	var before := game.player.position
	var relative: Array[Vector3] = []
	for follower in game.party.followers:
		relative.append(follower.global_position - before)
	_expect(relative[0].cross(relative[1]).length() > 5.0 and relative[2].is_equal_approx((relative[0] + relative[1]) / 3.0),
		"the starter and first two recruits form a triangle around the fourth mage")
	Input.action_press("move_forward")
	await _frames(16)
	Input.action_release("move_forward")
	await _frames(2)
	_expect(game.player.position.distance_to(before) > 0.8, "W moves the formation")
	for index in game.party.followers.size():
		var follower := game.party.followers[index]
		_expect((follower.global_position - game.player.position).is_equal_approx(relative[index]),
			"each companion matches the leader's travel while staying in formation")
	_expect(game.spellbook.spells[1].caster != game.spellbook.spells[0].caster, "each mage supplies a separate cast origin")
	await _snapshot("formation")
	_go(Region.arena_center(0) + Vector3(32.36, 0, 2))
	await _frames(4)
	for follower in game.party.followers:
		_expect(follower.global_position.x < Region.arena_center(0).x + 33.0, "companions fit inside a wall beside the leader")
	_go(Region.arena_center(0))
	await _frames(4)

func _test_targeting() -> void:
	var fire: Dictionary
	for spell in game.spellbook.spells:
		spell.clock = 1000.0
		if spell.data.id == "fireball":
			fire = spell
	var closest := _enemy(Vector3(0, 0, -4))
	_enemy(Vector3(-10, 0, -9))
	_enemy(Vector3(10, 0, -9))
	await _frames(55)
	_expect(game.spellbook.spells[0].target == closest and fire.target != closest and is_instance_valid(fire.target),
		"a recruit can choose a farther enemy when the starter is aiming at the nearest one")
	var target: Enemy = fire.target
	if is_instance_valid(target):
		target.global_position.z += 3.0
		await _frames(2)
		_expect(fire.target == target and _faces_target(fire), "a mage tracks its moving target while its attack recharges")
		fire.clock = 0.0
		await _frames(2)
		var shots := get_nodes_in_group("spell_shots")
		var aim := Vector2(target.global_position.x - fire.caster.global_position.x, target.global_position.z - fire.caster.global_position.z).normalized()
		_expect(shots.any(func(shot: Node) -> bool:
			return shot.shooter == fire.caster and Vector2(shot.direction.x, shot.direction.z).normalized().dot(aim) > 0.99),
			"Fireball travels toward the enemy the Fire Mage is facing")
	await _clear_enemies()
	var dark_at: Vector3 = game.party.members[4].global_position
	var shared := _enemy(dark_at - game.player.global_position + Vector3(0, 0, 1.6))
	await _frames(55)
	_expect(game.spellbook.spells.all(func(spell: Dictionary) -> bool: return spell.target == shared and _faces_target(spell)),
		"all four mages can face a shared target when it is the only enemy in reach")

func _faces_target(spell: Dictionary) -> bool:
	var facing: Vector3 = -spell.caster.model.global_basis.z
	var offset: Vector3 = spell.target.global_position - spell.caster.global_position
	return Vector2(facing.x, facing.z).dot(Vector2(offset.x, offset.z).normalized()) > 0.99

func _test_auras() -> void:
	game.spellbook.set_party_level(6)
	var fire: Dictionary
	var lightning: Dictionary
	for spell in game.spellbook.spells:
		if spell.data.id == "fireball":
			fire = spell
		if spell.data.id == "lightning_bolt":
			lightning = spell
	var stats := game.spellbook.combat_stats(fire)
	_expect(is_equal_approx(stats.damage, 36.0 * 1.06) and is_equal_approx(stats.rate, 0.95 * 1.06),
		"Fire and Frost apply percent buffs across different mages")
	_expect(int(stats.count) == 3 and game.spellbook.orbs.size() == 4 and game.spellbook.extra_bounces == 2,
		"Lightning and Dark grant team projectiles, orbiters, and bounces at level six")
	game.spellbook.loadout([])
	await _clear_enemies()
	var first := _enemy(Vector3(-3, 0, -11))
	var second := _enemy(Vector3(3, 0, -13))
	var third := _enemy(Vector3(0, 0, -17))
	await _frames(55)
	fire.stats.crit = 0.0
	game.weapon_damage.clear()
	game.spellbook._cast_volley(fire, get_nodes_in_group("enemies"))
	var projectiles := get_nodes_in_group("spell_shots")
	_expect(projectiles.size() == 3 and projectiles.all(func(shot: Node) -> bool: return shot.shooter == fire.caster),
		"Fire launches three actual projectiles from its own mage")
	await _frames(39)
	_expect(first.health < 1000.0 and second.health < 1000.0 and third.health < 1000.0 and fire.chain_ready > 0.0,
		"Dark aura lets Fireball hits chain to other enemies")
	_expect(is_equal_approx(game.weapon_damage.get("fireball", 0.0), 3000.0 - first.health - second.health - third.health),
		"extra projectiles and Dark aura bounces count toward Fireball")
	var total_health := first.health + second.health + third.health
	var health := third.health
	lightning.stats.crit = 0.0
	game.spellbook._cast_volley(lightning, get_nodes_in_group("enemies"))
	_expect(third.health < health, "Lightning independently strikes a target from its own position")
	_expect(is_equal_approx(game.weapon_damage.get("lightning_bolt", 0.0), total_health - first.health - second.health - third.health),
		"direct lightning strikes and their chains count toward Lightning Bolt")

func _test_ultimates() -> void:
	await _clear_enemies()
	var damage_before := game.weapon_damage.duplicate()
	var near := _enemy(Vector3(-3, 0, -10))
	var far := _enemy(Vector3(16, 0, -13), true)
	var third := _enemy(Vector3(2, 0, -16))
	await _frames(55)
	_expect(not game.ultimates.cast(0), "each new ultimate charges before its first use")
	for mage in game.team:
		game.ultimates.cooldowns[mage] = 0.0
	_press(KEY_1)
	_press(KEY_1 + game.team.find(0))
	await _frames(3)
	_expect(game.ultimates.remaining(0) > 29.0 and game.ultimates.remaining(1) > 29.0 and game.ultimates.remaining(3) == 0.0,
		"two numbered ultimates can fire on the same physics tick with separate cooldowns")
	_expect(is_equal_approx(far.health, 966.0) and far.freeze_timer > 2.90, "Frost Nova affects a distant guardian for three seconds")
	await _snapshot("party_ultimates")
	_press(KEY_Q)
	await _frames(3)
	_expect(game.ultimates.remaining(3) > 29.0 and game.ultimates.remaining(4) > 29.0, "Q fires every ready ultimate during the others' cooldowns")
	var targets := [near, far, third]
	var marked: Array = targets.filter(func(enemy: Enemy) -> bool: return enemy.executing)
	var shocked: Array = targets.filter(func(enemy: Enemy) -> bool: return is_equal_approx(enemy.health, 466.0))
	_expect(marked.size() == 1 and shocked.size() == 3, "Dark marks one target and Lightning hits every enemy, including the marked one")
	var freeze := far.freeze_timer
	_press(KEY_ESCAPE)
	await _frames(15)
	_expect(far.freeze_timer == freeze and marked.size() == 1 and is_instance_valid(marked[0]), "pause holds freezes and the execution animation")
	_press(KEY_ESCAPE)
	await _frames(48)
	_expect(game.weapon_damage == damage_before, "ultimate damage and executions do not count toward weapons")
	if not marked.is_empty():
		_expect(not is_instance_valid(marked[0]), "Soul Reap finishes its marked target after the animation")
	await _clear_enemies()
	_enemy(Vector3(0, 0, -11), true)
	await _frames(54)
	game.ultimates.step(game.ultimates.remaining(0) - 0.25)
	_expect(game.ultimates.cast_many(game.team) == 0, "ultimates cannot be recast before their cooldowns expire")
	game.ultimates.step(game.ultimates.remaining(4))
	_press(KEY_Q)
	await _frames(2)
	_expect(game.team.all(func(mage: int) -> bool: return game.ultimates.remaining(mage) > 29.0 and game.ultimates.remaining(mage) <= 30.0),
		"all four ultimates can recast on the same tick and start fresh 30-second cooldowns")

func _test_next_visit() -> void:
	_go(Hall.SPAWN)
	await _frames(5)
	_expect(game.visit == null and game.party == null and game.team == [1], "leaving the arena disbands the recruited formation")
	await _buy_mage(2)
	_press(KEY_F)
	_go(Region.arena_center(0))
	await _frames(4)
	_expect(game.team == [2] and game.spellbook.has_spell(Rules.Weapon.ARCANE_FIELD), "the next visit begins with only the new hall selection")
	_expect(game.weapon_damage.is_empty(), "weapon damage from the previous visit does not carry over")
	game.spellbook.set_party_level(9)
	var stats := game.spellbook.combat_stats(game.spellbook.spells[0])
	_expect(is_equal_approx(stats.size, 3.8 * 1.09), "Arcane's own aura scales the actual field radius")
	game.spellbook.loadout([])
	await _clear_enemies()
	var enemy := _enemy(Vector3(9, 0, -18))
	await _frames(55)
	var before := enemy.position
	game.ultimates.cooldowns[2] = 0.0
	_press(KEY_3)
	await _frames(2)
	_expect(game.ultimates.remaining(2) == 0.0, "an empty party slot cannot trigger a starter's ultimate")
	_press(KEY_1)
	await _frames(45)
	_expect(enemy.position.distance_to(before) > 3.0, "Arcane's ultimate still pulls enemies toward its vortex")
	_expect(game.ultimates.remaining(2) > 29.0 and game.ultimates.remaining(2) <= 30.0, "Arcane's ultimate also starts a 30-second cooldown")
	await _snapshot("party_vortex")
	var prices := game.mage_costs.duplicate()
	game.mage_costs[3] = Rules.MAGES[3].cost
	game.mage_costs[4] = Rules.MAGES[4].cost
	await _recruit_one(1)
	game.mage_costs = prices
	_expect(game.team == [2, 1] and game.hud.ultimate_rows[1].text.begins_with("[2]  Frost Nova"),
		"Frost Mage shows key 2 when recruited into the second slot")
	game.ultimates.cooldowns[1] = 0.0
	_press(KEY_2)
	await _frames(3)
	_expect(game.ultimates.remaining(1) > 29.0 and enemy.freeze_timer > 2.90, "key 2 casts the recruited Frost Mage's ultimate")
	var legacy_path := "user://legacy_mage_%d.cfg" % Time.get_ticks_usec()
	var legacy := ConfigFile.new()
	legacy.set_value("arenas", "open", 3)
	legacy.set_value("mages", "team", PackedStringArray(["frost", "fire"]))
	legacy.set_value("mages", "dark_unlocked", true)
	legacy.save(legacy_path)
	var saved := Campaign.new()
	saved.progress_path = legacy_path
	saved._load_progress()
	_expect(saved.team == [1] and saved._mage_unlocked(4) and saved._mage_unlocked(2), "legacy rosters keep earned mages and migrate the former leader")
	saved.free()
	DirAccess.remove_absolute(legacy_path)

func _enemy(offset: Vector3, boss := false) -> Enemy:
	var enemy := game._spawn_enemy(game.player.position + offset, 0.0, boss)
	var enemy_scale := enemy.scale
	enemy.setup(game.player, game.arena, 1000.0, Color("b580c5"))
	enemy.scale = enemy_scale
	enemy.move_speed = 0.0
	return enemy

func _clear_enemies() -> void:
	game.wave_clock = 1000.0
	for group in ["enemies", "pickups", "spell_shots"]:
		for node in get_nodes_in_group(group):
			node.queue_free()
	await _frames(2)

func _go(at: Vector3) -> void:
	game.player.position = at + Vector3.UP * 0.04
	game.player.velocity = Vector3.ZERO

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func _frames(count: int) -> void:
	for index in count:
		await physics_frame

func _snapshot(label: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.testdata/formation_%s.png" % label)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
