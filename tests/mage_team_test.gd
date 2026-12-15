extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Region = preload("res://scripts/armory_world.gd")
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
	await _frames(2)
	_press(KEY_TAB)
	_expect(paused and game.menu == Campaign.Menu.TEAM and game.team == [0], "Tab opens the roster with Fire Mage selected")
	game.hud.choose_option(1)
	_expect(game.hud.actions[1].disabled and game.team == [0], "locked Frost Mage can't join the team")
	_press(KEY_TAB)
	game.open_arenas = 4
	game.dark_unlocked = true
	_press(KEY_TAB)
	_press(KEY_2)
	_press(KEY_3)
	_press(KEY_4)
	_press(KEY_5)
	_expect(game.team == [0, 1, 2, 3] and game.hud.actions[4].disabled, "the roster enforces a four-mage maximum")
	await _snapshot("roster")
	_press(KEY_3)
	_press(KEY_5)
	_press(KEY_6)
	var saved := Campaign.new()
	saved.progress_path = game.progress_path
	saved._load_progress()
	_expect(saved.team == [0, 1, 3, 4] and saved.dark_unlocked, "the ordered team and its unlocks survive a reload")
	saved.free()
	game.player.position = Region.arena_center(2) + Vector3.UP * 0.04
	await _frames(3)
	var starters := game.spellbook.spells.map(func(spell: Dictionary) -> String: return spell.data.id)
	_expect(starters == ["fireball", "frost_bolt", "lightning_bolt", "spinning_orbs"], "all four selected mages equip their rank-one starters")
	_expect(game.xp_goal == 48 and game.ultimates.remaining(0) > 23.0, "a full party starts with a larger XP goal and charging ultimates")
	_expect(not game.ultimates.cast(0), "a charging ultimate cannot cast")
	game.spellbook.set_party_level(6)
	var stats := game.spellbook.combat_stats(game.spellbook.spells[2])
	_expect(is_equal_approx(stats.damage, 46.0 * 1.06) and is_equal_approx(stats.rate, 0.80 * 1.06) and int(stats.count) == 3,
		"Fire and Frost scale team stats, and level six gives Lightning two extra projectiles")
	_expect(game.spellbook.extra_bounces == 2, "level six gives Dark two orb bounces")
	await _test_extra_hits()
	await _test_ultimates()
	await _test_arcane()
	DirAccess.remove_absolute(game.progress_path)
	print("Mage team checks %s" % ("passed" if failures == 0 else "failed (%d)" % failures))
	quit(0 if failures == 0 else 1)

func _test_extra_hits() -> void:
	var lightning := game.spellbook.spells[2]
	game.spellbook.loadout([])
	await _clear_enemies()
	var first := _enemy(Vector3(-3, 0, -11))
	var second := _enemy(Vector3(3, 0, -13))
	var third := _enemy(Vector3(0, 0, -17))
	var fourth := _enemy(Vector3(11, 0, -15))
	await _frames(54)
	var targets := get_nodes_in_group("enemies")
	lightning.stats.crit = 0.0
	game.spellbook._cast_volley(lightning, targets)
	_expect(first.health < 1000.0 and second.health < 1000.0 and third.health < 1000.0 and fourth.health == 1000.0,
		"Lightning Bolt actually strikes three separate targets at level six")
	var health_before := [first.health, second.health, third.health, fourth.health]
	game.spellbook._orb_contact(first, targets, {"damage": 10.0, "crit": 0.0})
	_expect(first.health < health_before[0] and second.health < health_before[1] and third.health < health_before[2] and fourth.health == health_before[3],
		"Spinning Orbs actually chains to two other enemies at level six")

func _test_ultimates() -> void:
	game.spellbook.loadout([])
	await _clear_enemies()
	var near := _enemy(Vector3(-3, 0, -10))
	var far := _enemy(Vector3(17, 0, -13), true)
	await _frames(54)
	var far_position := far.position
	_ready_ultimate(1)
	_press(KEY_2)
	await _frames(3)
	_expect(is_equal_approx(near.health, 1000.0 - Rules.MAGE_NOVA_DAMAGE) and is_equal_approx(far.health, near.health),
		"Frost Nova damages enemies across the arena including the guardian")
	_expect(far.freeze_timer > 2.90 and far.position == far_position, "the guardian is frozen in place")
	await _snapshot("frost_nova")
	var freeze := far.freeze_timer
	_press(KEY_ESCAPE)
	await _frames(20)
	_expect(far.freeze_timer == freeze and game.ultimates.shared_cooldown > Rules.MAGE_SHARED_COOLDOWN - 1.0, "pausing holds the freeze and ultimate cooldowns")
	_press(KEY_ESCAPE)
	_ready_ultimate(3, false)
	_press(KEY_4)
	await _frames(2)
	_expect(is_equal_approx(far.health, 1000.0 - Rules.MAGE_NOVA_DAMAGE), "the shared cooldown blocks the next ultimate")
	await _frames(181)
	_expect(far.freeze_timer == 0.0, "enemies thaw after three seconds of simulation")
	_ready_ultimate(3)
	_press(KEY_4)
	await _frames(2)
	_expect(is_equal_approx(far.health, 500.0 - Rules.MAGE_NOVA_DAMAGE) and is_equal_approx(near.health, far.health),
		"Thunder Judgment removes exactly half of maximum health from every enemy")
	await _snapshot("thunder")
	await _clear_enemies()
	near = _enemy(Vector3(-3, 0, -12))
	far = _enemy(Vector3(16, 0, -19))
	await _frames(54)
	game.ultimates.shared_cooldown = 0.0
	_ready_ultimate(0)
	_press(KEY_1)
	await _frames(18)
	_expect(is_equal_approx(near.health, 1000.0) and game.ultimates.get_child_count() == Rules.MAGE_METEOR_COUNT,
		"Fire's key queues five visible meteor telegraphs before impact damage")
	await _snapshot("meteors")
	await _frames(11)
	await _snapshot("meteor_fall")
	await _frames(6)
	await _snapshot("meteor_impact")
	await _frames(40)
	_expect(near.health < 1000.0 and far.health < 1000.0, "the meteors strike separate areas")
	await _clear_enemies()
	var guardian := _enemy(Vector3(4, 0, -12), true)
	await _frames(53)
	_ready_ultimate(4)
	_press(KEY_5)
	await _frames(17)
	_expect(guardian.executing and guardian.health == 1000.0, "Soul Reap holds its random target for the execution animation")
	await _snapshot("soul_reap")
	await _frames(32)
	_expect(not is_instance_valid(guardian), "Soul Reap fully kills its guardian target after the animation")

func _test_arcane() -> void:
	game.player.position = Vector3(0, 0.04, 8.15)
	await _frames(4)
	_press(KEY_TAB)
	_press(KEY_4)
	_press(KEY_3)
	_press(KEY_6)
	game.player.position = Region.arena_center(2) + Vector3.UP * 0.04
	await _frames(3)
	_expect(game.spellbook.has_spell(9) and not game.spellbook.has_spell(10), "changing the party swaps the next visit's starters")
	game.spellbook.set_party_level(9)
	var field := game.spellbook.spells[-1]
	_expect(is_equal_approx(game.spellbook.combat_stats(field).size, 3.8 * 1.09), "Arcane increases the field's actual radius")
	game.spellbook.loadout([])
	await _clear_enemies()
	var regular := _enemy(Vector3(9, 0, -18))
	var boss := _enemy(Vector3(-9, 0, -18), true)
	await _frames(53)
	var anchor := game.player.position + Vector3.FORWARD * 9.0
	var before := regular.position.distance_to(anchor)
	var boss_before := boss.position
	_ready_ultimate(2)
	_press(KEY_3)
	await _frames(43)
	_expect(regular.position.distance_to(anchor) < before - 3.0 and boss.position == boss_before, "the vortex pulls regular enemies and the guardian holds its ground")
	await _snapshot("gravity_well")
	game.player.position = Vector3(0, 0.04, 8.15)
	await _frames(5)
	_expect(game.visit == null and get_node_count_in_group("vortices") == 0, "leaving the arena removes the vortex and combat state")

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

func _ready_ultimate(index: int, clear_shared := true) -> void:
	game.ultimates.cooldowns[index] = 0.0
	if clear_shared:
		game.ultimates.shared_cooldown = 0.0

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
		root.get_texture().get_image().save_png("res://.testdata/mage_%s.png" % label)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
