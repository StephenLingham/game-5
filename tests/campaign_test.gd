extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Region = preload("res://scripts/armory_world.gd")
const Rules = preload("res://scripts/consts.gd")
const Spellbook = preload("res://scripts/spellbook.gd")
const Shot = preload("res://scripts/spell_shot.gd")
const Enemy = preload("res://scripts/enemy.gd")
const MageHall = preload("res://scripts/mage_hall.gd")

var game: Campaign
var save_path := "user://spellgarden_test_%d.cfg" % Time.get_ticks_usec()
var failures: Array[String] = []
var capture := false

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	_run.call_deferred()

func _run() -> void:
	seed(847)
	game = load("res://campaign.tscn").instantiate()
	game.progress_path = save_path
	root.add_child(game)
	current_scene = game
	await _frames(8)
	var player := game.player
	var camera := player.camera
	var world := game.world
	var hall_spawn := player.position
	_expect(game.arena == Campaign.MAGE_HALL and MageHall.contains(hall_spawn), "a new game starts in the Mage Hall")
	player.head.rotation.y = 2.4
	player.avatar.face(Vector3.LEFT)
	player.last_move_direction = Vector3.LEFT
	var pitch := lerpf(Rules.CAMERA_PITCH_MIN_DEGREES, Rules.CAMERA_PITCH_MAX_DEGREES, 0.25)
	player.camera_pitch.rotation_degrees.x = pitch
	player.position = MageHall.EXIT + Vector3.UP * 0.04
	await _frames(6)
	_expect(game.arena == Campaign.ARMORY and game.hud.area_title.text == "Crossroads" and world.locked_gates.size() == 3, "the crossroads connects to the arena grounds")
	_expect(player.position.distance_to(Region.CROSSROADS_SPAWN) < 0.1 and _faces_forward(),
		"the Hall exit lands on the Crossroads path facing the arenas")
	_expect(is_equal_approx(player.camera_pitch.rotation_degrees.x, pitch), "the Hall exit keeps the chosen camera pitch")
	_expect(game.mage_costs == [0, 12, 16, 16, 20] and game.open_arenas == 1, "a fresh save unlocks only Fire Mage and Verdant Ruins")
	_press_key(KEY_L)
	_expect(game.menu == Campaign.Menu.CLOSED and not paused, "L opens no loadout at the crossroads")
	await _snapshot("crossroads")
	await _walk("move_forward", 24, func() -> bool: return false)
	_expect(game.arena == Campaign.ARMORY and is_equal_approx(-player.velocity.z, Rules.PLAYER_WALK_SPEED), "the crossroads uses the full arena walking pace")
	await _walk("move_forward", 330, func() -> bool: return game.arena == Campaign.GROUNDS)
	_expect(game.arena == Campaign.GROUNDS and absf(player.position.z + Rules.ARMORY_HALF) < 0.3, "walking through the crossroads arch crosses into the grounds at the same position")
	await _walk("move_forward", 200, func() -> bool: return player.position.z < -27.0)
	_expect(is_equal_approx(-player.velocity.z, Rules.PLAYER_WALK_SPEED), "the grounds use the full arena walking pace")
	_press_key(KEY_L)
	_expect(game.menu == Campaign.Menu.CLOSED and not paused, "L opens no loadout in the arena grounds")
	await _snapshot("grounds")
	await _walk("move_forward", 160, func() -> bool: return player.position.z < Region.ARENA_ENTRIES[0].z + 0.7)
	await _walk("move_right", 210, func() -> bool: return game.arena >= 0)
	_expect(game.arena == Campaign.GROUNDS and player.position.x < Region.AVENUE_HALF and player.position.x > 15.0, "the closed Azure gate blocks movement")
	await _walk("move_left", 380, func() -> bool: return game.arena == 0)
	_expect(game.arena == 0 and game.menu == Campaign.Menu.CLOSED and not paused, "walking through the open Verdant arch starts combat immediately")
	_expect(game.team == [0] and game.spellbook.spells.size() == 1 and game.spellbook.has_spell(Rules.Weapon.FIREBALL), "Fire Mage brings Fireball on a fresh save")
	_expect(game.player == player and player.camera == camera and game.world == world and absf(player.position.x + Region.AVENUE_HALF) < 0.4, "entering the arena keeps the player, camera, and world at the doorway")
	await _frames(195)
	_expect(game.elapsed > 3.0 and game.kills > 0, "Fireball fires automatically in the first arena")
	_expect(game.weapon_damage.get("fireball", 0.0) > 0.0, "real arena enemies report Fireball damage")
	if capture:
		player.rotation.y = PI * 0.5
		await _frames(4)
	await _snapshot("verdant")
	player.rotation.y = 0.0
	await _test_progression()
	await _test_team_shop()
	await _test_damage_numbers()
	await _test_spells()
	await _test_timing_and_crystals()
	await _test_save()
	await _test_reset(hall_spawn)
	await _test_hall_return()
	_test_world_signage()
	_finish()

func _test_progression() -> void:
	_press_key(KEY_ESCAPE)
	_expect(game.menu == Campaign.Menu.PAUSE and game.hud.actions.size() == 2, "the arena pause menu offers Resume and Exit Game")
	_press_key(KEY_ESCAPE)
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	game.wave_clock = 300.0
	_test_rarity_rules()
	# Godot's seeded rolls for this first shop are Legendary, Common, and Rare.
	game.rarity_rng.seed = 167
	game._on_pickup("arena_xp", game.xp_goal)
	await _frames(3)
	_expect(game.menu == Campaign.Menu.LEVEL_UP and game.hud.actions.size() == 3 and paused, "XP pauses the arena with three spell upgrade cards")
	_expect(is_instance_valid(game.hud.stats_panel), "the upgrade screen shows current spell stats")
	var rarity_names: Array[String] = []
	for index in game.pending_offers.size():
		var offer := game.pending_offers[index]
		_expect(offer.has("stat") and offer.spell == game.spellbook.spells[0], "a fresh save offers upgrades only for the starter's Fireball")
		var rarity: Dictionary = offer.rarity
		rarity_names.append(rarity.name)
		var labels := game.hud.actions[index].find_children("*", "Label", true, false)
		_expect(labels.size() == 3 and labels.all(func(label: Label) -> bool:
			return label.get_theme_color("font_color") == rarity.color),
			"all upgrade card text uses its rolled tier color")
	var stats_labels := game.hud.stats_panel.find_children("*", "Label", true, false)
	_expect(stats_labels.all(func(label: Label) -> bool: return label.get_theme_color("font_color") == Color.WHITE),
		"the upgrade stats panel uses white text")
	_expect(rarity_names == ["Legendary", "Common", "Rare"], "the three displayed upgrade cards roll separately")
	var pulse := game.hud.actions[0].get_node_or_null("LegendaryPulse") as Panel
	_expect(pulse != null and pulse.visible and pulse.modulate.a < 1.0, "the Legendary entrance animation runs while the arena is paused")
	_expect(game.hud.actions[1].get_node_or_null("LegendaryPulse") == null, "other rarities do not show the Legendary animation")
	await _snapshot("upgrade")
	if capture:
		var original_scale := root.content_scale_size
		var original_size := root.size
		root.content_scale_size = Vector2i(640, 720)
		root.size = Vector2i(640, 720)
		await _frames(6)
		_expect(game.hud.panels.vertical, "the upgrade screen stacks its stats at narrow widths")
		await _snapshot("upgrade_narrow")
		root.content_scale_size = original_scale
		root.size = original_size
		await _frames(6)
	var before := game.elapsed
	await _frames(5)
	_expect(is_equal_approx(before, game.elapsed), "the countdown stops while choosing an upgrade")
	var offer := game.pending_offers[0]
	var expected: float = offer.value
	_expect(expected > game.spellbook.next_stat(offer.spell, offer.stat), "Legendary offers give a stronger boost")
	_press_key(KEY_1)
	_expect(offer.spell.stats[offer.stat] == expected and offer.spell.level == 2, "selection applies the displayed Legendary value and gains one rank")
	_expect(not paused and not game.hud.overlay.visible, "selection resumes combat and hides the shop")
	if DisplayServer.get_name() != "headless":
		_expect(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "closing the upgrade menu restores mouse look")
	await _test_shop_controls()
	for index in range(8):
		game._on_pickup("arena_xp", game.xp_goal)
		await _frames(2)
		game.hud.choose_option(0)
	game._on_pickup("arena_xp", game.xp_goal)
	await _frames(3)
	_expect(game.spellbook.spells[0].level == 10 and game.menu == Campaign.Menu.CLOSED, "spell ranks stop at ten")
	var previous_balance := game.balances[0]
	game._spawn_pickup(Rules.CRYSTAL_KINDS[0], 1, game.player.position)
	await _frames(8)
	var balance := game.balances[0]
	_expect(balance == previous_balance + 1, "the player can collect green crystals in Verdant")
	game._spawn_enemy(game.player.position + Vector3.LEFT * 8.0, 0.0)
	await _walk("move_right", 60, func() -> bool: return game.arena == Campaign.GROUNDS)
	await _frames(4)
	_expect(game.arena == Campaign.GROUNDS and game.visit == null and get_node_count_in_group("enemies") == 0 and get_node_count_in_group("pickups") == 0, "walking out ends the visit and removes its combat objects")
	_expect(game.balances[0] == balance and not game.won and game.open_arenas == 1, "leaving early keeps collected crystals and does not clear the arena")
	await _walk("move_right", 190, func() -> bool: return game.player.position.x >= 0.0)
	await _walk("move_back", 290, func() -> bool: return game.arena == Campaign.ARMORY)
	_expect(game.arena == Campaign.ARMORY and absf(game.player.position.z + Rules.ARMORY_HALF) < 0.3, "the crossroads can be reached on foot through the same arch")

func _test_shop_controls() -> void:
	game.health = Rules.PLAYER_MAX_HEALTH - 25.0
	game.rarity_rng.seed = 1
	var next_goal := mini(game.xp_goal + Rules.CAMPAIGN_XP_LEVEL_STEP, Rules.CAMPAIGN_XP_LEVEL_CAP)
	game._on_pickup("arena_xp", game.xp_goal + next_goal)
	await _frames(3)
	var reroll := game.hud.shop_reroll
	var skip := reroll.get_parent().get_child(1) as Button
	var stats_panel := game.hud.stats_panel
	var starting_level := game.level
	var starting_xp := game.xp
	var starting_health := game.health
	var starting_time := game.elapsed
	var spell := game.spellbook.spells[0]
	var starting_stats: Dictionary = spell.stats.duplicate()
	var original_rarities := game.pending_offers.map(func(offer: Dictionary) -> String: return offer.rarity.name)
	_expect(reroll.text == "Reroll (1)" and not reroll.disabled and skip.text == "Skip", "the shop offers one reroll and Skip")
	_expect(game.hud.dialog.get_child(1).text == "Mages 1/4", "level-up shows how many mages are on the team")
	game.rarity_rng.seed = 167
	reroll.pressed.emit()
	var rerolled_offers := game.pending_offers.duplicate()
	_expect(reroll.disabled and reroll.text == "Reroll used" and game.hud.stats_panel == stats_panel, "reroll is spent and refreshes only the offers")
	var rerolled_rarities := rerolled_offers.map(func(offer: Dictionary) -> String: return offer.rarity.name)
	_expect(rerolled_rarities == ["Legendary", "Common", "Rare"] and rerolled_rarities != original_rarities,
		"reroll redraws upgrade rarities")
	var pulse := game.hud.actions[0].get_node("LegendaryPulse") as Panel
	reroll.pressed.emit()
	await _frames(25)
	_expect(not pulse.visible, "a rerolled Legendary card's entrance animation plays once")
	_expect(paused and game.elapsed == starting_time and game.level == starting_level and game.xp == starting_xp and game.pending_offers == rerolled_offers,
		"reroll keeps combat paused, spends no XP, and cannot be used twice")
	skip.pressed.emit()
	_expect(paused and game.menu == Campaign.Menu.LEVEL_UP and game.level == starting_level + 1 and not game.hud.shop_reroll.disabled,
		"skipping opens the queued shop immediately with its own reroll")
	if DisplayServer.get_name() != "headless":
		_expect(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "queued upgrades keep the selection cursor visible")
	(game.hud.shop_reroll.get_parent().get_child(1) as Button).pressed.emit()
	_expect(game.health < starting_health + 0.1 and spell.level == 2 and spell.stats == starting_stats, "reroll and Skip grant no healing or upgrades")
	await _frames(3)
	_expect(not paused and game.menu == Campaign.Menu.CLOSED and game.pending_offers.is_empty(), "skipping the last shop returns to combat")

func _test_rarity_rules() -> void:
	var weights := {}
	for roll in 100:
		var rarity := Rules.upgrade_rarity(roll)
		weights[rarity.name] = int(weights.get(rarity.name, 0)) + 1
	_expect(weights == {"Common": 55, "Uncommon": 27, "Rare": 12, "Epic": 5, "Legendary": 1},
		"every percentile maps to exactly one tier at the intended odds")
	var common := Rules.upgrade_rarity(0)
	var legendary := Rules.upgrade_rarity(99)
	var fireball: Dictionary = game.spellbook.spells[0]
	_expect(game.spellbook.next_stat(fireball, "damage", common) == 52.0, "Common preserves the original Fireball damage upgrade")
	var bolt := {"stats": {"bounces": 2.0, "crit": 0.74}, "data": Rules.WEAPONS[Rules.Weapon.ARCANE_BOLT]}
	_expect(game.spellbook.next_stat(bolt, "bounces", legendary) == 5.0, "Legendary bounce upgrades use whole units")
	_expect(game.spellbook.next_stat(bolt, "crit", legendary) == Rules.CRIT_CHANCE_CAP, "Legendary upgrades respect the crit cap")
	var frost := {"stats": {"slow": 0.64}, "data": Rules.WEAPONS[Rules.Weapon.FROST_BOLT]}
	_expect(game.spellbook.next_stat(frost, "slow", legendary) == 0.65, "Legendary upgrades respect the slow cap")

func _test_team_shop() -> void:
	game.balances = [34, 16, 26, 30]
	game.player.position = Vector3(5.4, 0.04, 5.2)
	game.player.velocity = Vector3.ZERO
	await _frames(105)
	_expect(game.balances == [34, 16, 26, 30], "the former weapon tile does not spend crystals")
	for mage: Dictionary in Rules.MAGES:
		if mage.cost > 0:
			_expect(game._crystal_budget(mage.currency) == mage.cost, "the arena's crystal budget covers its mage")
	var original_prices := game.mage_costs.duplicate()
	for mage in [1, 3, 4]:
		game.mage_costs[mage] = 0
	await _enter_arena(0)
	var original: Dictionary = game.spellbook.spells[0]
	_expect(game.team == [0] and game.spellbook.spells.size() == 1 and original.level == 1 and original.data.id == "fireball",
		"having an unlocked roster still starts the visit with only the selected mage and its weapon")
	original.level = Rules.MAX_WEAPON_LEVEL
	game.wave_clock = 1000.0
	for count in range(1, Rules.MAX_TEAM_SIZE):
		game._on_pickup("arena_xp", game.xp_goal)
		await _frames(2)
		_expect(game.menu == Campaign.Menu.LEVEL_UP and paused, "XP opens the in-arena shop with room for a mage")
		var candidates: Array[int] = []
		for offer in game.pending_offers:
			if offer.has("mage"):
				candidates.append(offer.mage)
				_expect(not offer.has("rarity"), "recruit cards use no rarity roll")
				_expect(game._mage_unlocked(offer.mage) and offer.mage not in game.team, "recruit offers come from unlocked mages outside the team")
			else:
				_expect(offer.has("stat") and offer.spell in game.spellbook.spells, "upgrade cards target a weapon owned by the current team")
		_expect(candidates.size() == Rules.MAX_TEAM_SIZE - count and candidates.all(
			func(index: int) -> bool: return candidates.count(index) == 1), "recruit cards are present and distinct")
		if candidates.is_empty():
			return
		if count == 1:
			await _snapshot("arena_team_shop")
			_press_key(KEY_1)
		else:
			_expect(game.pending_offers.size() == 3, "recruits and weapon upgrades share the shop")
			game.hud.choose_option(0)
		game.hud.choose_option(0)
		var recruit := candidates[0]
		var weapon: Dictionary = game.spellbook.spells[-1]
		_expect(game.team.size() == count + 1 and game.team[-1] == recruit and game.spellbook.spells.size() == game.team.size(),
			"one selection adds exactly the displayed mage and its weapon")
		_expect(game.spellbook.spells[0] == original and weapon.level == 1 and weapon.data == Rules.WEAPONS[Rules.MAGES[recruit].weapon]
			and weapon.caster == game.party.members[recruit], "the recruit wields its own rank-one weapon")
		_expect(game.menu == Campaign.Menu.CLOSED and not paused and game.hud.weapon_slots[count].visible, "combat resumes and the HUD shows the recruit's weapon")
		if count == 1:
			game._on_pickup("arena_xp", game.xp_goal)
			await _frames(2)
			var upgrade := game.pending_offers[-1]
			_expect(upgrade.has("stat") and upgrade.spell == weapon, "the newly recruited mage's weapon can be upgraded at the next level")
			game.hud.choose_option(game.pending_offers.size() - 1)
			_expect(weapon.stats[upgrade.stat] == upgrade.value and weapon.level == 2, "the recruit's weapon gains the selected stat and rank")
	game._on_pickup("arena_xp", game.xp_goal)
	await _frames(2)
	_expect(game.pending_offers.size() == 3 and game.pending_offers.all(func(offer: Dictionary) -> bool: return offer.has("stat")), "a full team offers only stat upgrades")
	game.hud.choose_option(0)
	await _enter_arena(0)
	_expect(game.spellbook.spells.size() == 1 and game.spellbook.spells[0].level == 1, "re-entering restores the selected mage's rank-one starter")
	game.wave_clock = 1000.0
	game._on_pickup("arena_xp", 230 * Rules.CAMPAIGN_XP_PER_KILL)
	for choice in 39:
		await _frames(2)
		_expect(game.menu == Campaign.Menu.LEVEL_UP, "earned XP keeps each of the 39 shop decisions available")
		game.hud.choose_option(0)
	await _frames(2)
	_expect(game.level == 40 and game.menu == Campaign.Menu.CLOSED and game.spellbook.spells.size() == 4 and
		game.spellbook.spells.all(func(spell: Dictionary) -> bool: return spell.level == Rules.MAX_WEAPON_LEVEL),
		"230 regular kills supply enough XP to recruit three mages and max their four weapons")
	game.mage_costs = original_prices

func _test_damage_numbers() -> void:
	await _encounter(Rules.Weapon.FIREBALL)
	var normal := _enemy(Vector3(-1.8, 0, -5.0))
	var critical := _enemy(Vector3(2.0, 0, -6.5))
	for _hit in 2:
		Shot.cast_damage(normal, {"damage": 55.0, "crit": 0.0}, game.player.position, "fireball")
	Shot.cast_damage(critical, {"damage": 55.0, "crit": 1.0}, game.player.position, "fireball")
	var labels := game.visit.get_children().filter(func(node: Node) -> bool: return node is Label3D)
	_expect(labels.map(func(label: Label3D) -> String: return label.text) == ["55", "55", "CRIT 110"], "each landed hit displays its damage and crits keep their own label")
	_expect(labels.size() == 3 and labels[0].position != labels[1].position, "repeated hits on one enemy have separate positions")
	await _frames(8)
	await _snapshot("damage_numbers")
	normal.take_damage(400.0)
	var lethal := game.visit.get_child(-1) as Label3D
	await _frames(3)
	_expect(is_instance_valid(lethal) and lethal.text == "400" and not is_instance_valid(normal), "lethal hits leave their number visible after the enemy disappears")
	await _frames(35)
	_expect(not is_instance_valid(lethal), "damage numbers clean themselves up after rising and fading")

func _test_spells() -> void:
	await _encounter(Rules.Weapon.FIREBALL)
	var near := _enemy(Vector3(0, 0, -7))
	var blast := _enemy(Vector3(1.8, 0, -7))
	var safe := _enemy(Vector3(5, 0, -7))
	await _volley(45)
	_expect(near.health < 500 and blast.health < 500 and safe.health == 500, "Fireball hits enemies inside its blast radius")
	_expect(is_equal_approx(game.weapon_damage.get("fireball", 0.0), 1000.0 - near.health - blast.health),
		"Fireball receives credit for its direct hit and splash")

	await _encounter(Rules.Weapon.ARCANE_MISSILE)
	var left := _enemy(Vector3(-3, 0, -7))
	var right := _enemy(Vector3(3, 0, -7))
	await _fire_volley()
	var missiles := get_nodes_in_group("spell_shots")
	_expect(missiles.size() == 2 and missiles[0].target != missiles[1].target, "Arcane Missiles home in on different targets")
	await _frames(24)
	_expect(left.health < 500 and right.health < 500, "both Arcane Missile targets are hit")

	await _encounter(Rules.Weapon.FROST_BOLT)
	left = _enemy(Vector3(-3, 0, -7))
	right = _enemy(Vector3(3, 0, -7))
	var original_color := left.body_material.albedo_color
	await _volley(25)
	_expect(is_equal_approx(left.slow_fraction, 0.10) and is_equal_approx(right.slow_fraction, 0.10) and left.freeze_timer == 0.0, "Frost Bolt slows two targets by 10%")
	var frost_color := left.body_material.albedo_color
	_expect(frost_color.b > maxf(frost_color.r, frost_color.g) and right.body_material.albedo_color == frost_color, "Frost Bolt turns both slowed enemies blue")
	_upgrade_stat("slow")
	game.spellbook.spells[0].clock = 0.0
	await _volley(25)
	_expect(is_equal_approx(left.slow_fraction, 0.19), "Frost Bolt's slow upgrade increases its effect")
	await _frames(185)
	_expect(left.slow_timer == 0.0, "Frost Bolt slow expires")
	_expect(left.body_material.albedo_color == original_color and left.body_material.emission == original_color, "when the slow expires the enemy regains its original color")

	await _encounter(Rules.Weapon.SPINNING_ORBS)
	game.spellbook.orbit_angle = 0.0
	var orb_target := _enemy(Vector3(Rules.WEAPONS[Rules.Weapon.SPINNING_ORBS].range, 0, 0))
	await _frames(10)
	_expect(orb_target.health < 500 and orb_target.velocity.x > 0, "a Spinning Orb deals damage and knocks an enemy outward")
	_expect(is_equal_approx(game.weapon_damage.get("spinning_orbs", 0.0), 500.0 - orb_target.health),
		"orb contact counts toward Spinning Orbs")
	var old_spin: float = game.spellbook.spells[0].stats.spin
	_upgrade_stat("orbs")
	_upgrade_stat("spin")
	_expect(game.spellbook.orbs.size() == 3 and game.spellbook.spells[0].stats.spin > old_spin, "orbit count and rotation speed are independent upgrades")

	await _encounter(Rules.Weapon.ARCANE_BOLT)
	near = _enemy(Vector3(0, 0, -7))
	var bounce := _enemy(Vector3(3.5, 0, -9))
	var bounce_again := _enemy(Vector3(6, 0, -11))
	await _volley(55)
	_expect(near.health == 463 and bounce.health == 463 and bounce_again.health == 463, "Arcane Bolt bounces to two more enemies without hitting a target twice")
	_expect(is_equal_approx(game.weapon_damage.get("arcane_bolt", 0.0), 111.0), "Arcane Bolt gets credit for every bounce")

	await _encounter(Rules.Weapon.FIRE_BLAST)
	near = _enemy(Vector3(0, 0, -6))
	var behind := _enemy(Vector3(0, 0, -10))
	await _volley(39)
	_expect(near.health == 437 and behind.health == 437 and get_nodes_in_group("spell_shots").size() == 1, "Fire Blast passes through two enemies and continues travelling")

	await _encounter(Rules.Weapon.ICE_SHARD)
	near = _enemy(Vector3(0, 0, -8))
	await _fire_volley()
	var shards := get_nodes_in_group("spell_shots")
	_expect(shards.size() == 3 and shards[0].direction.x > 0.1 and absf(shards[1].direction.x) < 0.03 and shards[2].direction.x < -0.1, "Ice Shard fans around one target's direction")
	await _frames(50)

	await _encounter(Rules.Weapon.TORNADO)
	near = _enemy(Vector3(0, 0, -5))
	await _volley(21)
	_expect(near.health < 500 and near.position.z < game.player.position.z - 5.1, "Tornado pushes enemies as it travels through them")

	await _encounter(Rules.Weapon.ARCANE_FIELD)
	near = _enemy(Vector3(3.0, 0, 0))
	safe = _enemy(Vector3(-4.2, 0, 0))
	game.spellbook.spells[0].clock = 0.0
	await _frames(85)
	_expect(near.health <= 452 and safe.health == 500, "Arcane Field repeatedly damages enemies in its circle")
	_expect(is_equal_approx(game.weapon_damage.get("arcane_field", 0.0), 500.0 - near.health), "field pulses count toward Arcane Field")
	_upgrade_stat("size")
	await _frames(42)
	_expect(safe.health < 500, "Arcane Field size expands its damage area")

func _encounter(index: int) -> void:
	game.wave_clock = 1000.0
	game.weapon_damage.clear()
	for group in ["enemies", "spell_shots", "pickups"]:
		for node in get_nodes_in_group(group):
			node.queue_free()
	for child in game.visit.get_children():
		if child is Label3D:
			child.queue_free()
	game.player.position = Region.arena_center(game.arena) + Vector3(0, 0.04, 10)
	game.player.velocity = Vector3.ZERO
	game.spellbook.mages.clear()
	game.spellbook.set_party_level(1)
	game.spellbook.loadout([index])
	game.spellbook.spells[0].stats.crit = 0.0
	game.spellbook.spells[0].clock = 100.0
	await _frames(3)

func _enemy(offset: Vector3) -> Enemy:
	var enemy := Enemy.new()
	enemy.position = game.player.position + offset
	enemy.campaign_style = true
	enemy.add_to_group("enemies")
	game.visit.add_child(enemy)
	enemy.setup(game.player, 0, 500.0, Color.PINK)
	enemy.damage_dealt.connect(game._on_damage_dealt)
	enemy.move_speed = 0.0
	enemy.contact_damage = 0.0
	return enemy

func _fire_volley() -> void:
	await _frames(2)
	game.spellbook.spells[0].clock = 0.0
	await _frames(2)
	game.spellbook.spells[0].clock = 100.0

func _volley(frames: int) -> void:
	await _fire_volley()
	await _frames(frames)

func _upgrade_stat(stat: String) -> void:
	for offer in game.spellbook.available_upgrades():
		if offer.stat == stat:
			game.spellbook.apply_upgrade(offer)
			return

func _test_timing_and_crystals() -> void:
	await _encounter(Rules.Weapon.FIREBALL)
	game.elapsed = Rules.CAMPAIGN_FINALE_TIME - 0.03
	await _frames(5)
	var runners := 0
	var pressure: Dictionary = Rules.CAMPAIGN_FINALES[0][0]
	for enemy in get_nodes_in_group("enemies"):
		if enemy.campaign_runner:
			runners += 1
			_expect(enemy.move_speed > Rules.PLAYER_WALK_SPEED and enemy.contact_damage == pressure.runner_contact,
				"Verdant finale runners can catch a wizard at full walking speed")
	_expect(game.boss_spawned and game.open_arenas == 1 and runners >= pressure.runners, "Verdant's first surge spawns the guardian and its faster runners")
	game.slam_clock = 0.0
	await _frames(3)
	_expect(game.slam_warning != null and game.health == Rules.PLAYER_MAX_HEALTH, "the guardian marks the ground before dealing damage")
	await _snapshot("finale")
	game.slam_clock = 0.0
	await _frames(3)
	_expect(game.slam_warning == null and game.health < Rules.PLAYER_MAX_HEALTH, "the slam damages a player still inside the marked area")
	game.slam_clock = 0.0
	await _frames(3)
	game.player.position.x += game.guardian_slam_radius() + 1.0
	var health := game.health
	game.slam_clock = 0.0
	await _frames(3)
	_expect(game.slam_warning == null and game.health >= health, "stepping out of the warning avoids the slam")
	game.slam_clock = 0.0
	await _frames(3)
	health = game.health
	game.player.dash_timer = Rules.DASH_DURATION
	game.slam_clock = 0.0
	await _frames(3)
	_expect(game.slam_warning == null and game.health >= health, "a dash protects the player inside the Sentinel's slam")
	game.player.dash_timer = 0.0
	var boss: Enemy = get_first_node_in_group("bosses")
	boss.take_damage(boss.health)
	_expect(game.boss_defeated and game.menu == Campaign.Menu.CLOSED and game.open_arenas == 1, "defeating the guardian keeps the visit running")
	for enemy: Enemy in get_nodes_in_group("enemies"):
		if enemy.campaign_runner:
			_expect(enemy.move_speed < Rules.PLAYER_WALK_SPEED and enemy.contact_damage == Rules.ARENAS[0].contact,
				"defeating the Sentinel breaks the runners' speed and damage boost")
	game._drop_crystals(2, game.player.position + Vector3.FORWARD * 22.0)
	var distant := game.visit.get_child(-1) as Node3D
	var start_distance := distant.global_position.distance_to(game.player.global_position)
	var green := game.balances[0]
	var remaining := game.crystal_budget - game.run_crystals
	game.elapsed = Rules.CAMPAIGN_DURATION - 0.03
	await _frames(5)
	_expect(game.won and game.elapsed == 120.0 and game.open_arenas == 2 and paused and game.menu == Campaign.Menu.CLEARING, "surviving 2:00 with one spell is a real clear")
	_expect(not game._mage_unlocked(1), "clearing Verdant pays crystals for the Mage Hall")
	_expect(game.balances[0] == green + remaining and game.crystals_dropped == game.crystal_budget, "clear banks the distant drops and fills the mage crystal budget")
	await _frames(15)
	_expect(is_instance_valid(distant) and distant.global_position.distance_to(game.player.global_position) < start_distance, "distant crystals visibly fly toward the player during the clear")
	await _snapshot("crystal_sweep")
	await _frames(75)
	_expect(game.menu == Campaign.Menu.RESULTS and not is_instance_valid(distant) and not game.world.locked_gates.has(1), "the sweep finishes before results and opens the physical gate")
	_expect(_damage_labels() == ["Weapon damage", "Fireball", "0"], "a clear lists even a weapon that never hit")
	await _snapshot("arena_clear")
	_expect(game.balances[0] == green + remaining, "the crystal animation cannot pay a second time")
	var position := game.player.position
	game._continue_after_results()
	await _frames(4)
	_expect(game.arena == 0 and game.visit == null and game.player.position.distance_to(position) < 0.1, "continuing from results keeps the player in the arena without restarting combat")
	for stage in Rules.ARENAS.size():
		await _enter_arena(stage)
		if game.visit == null:
			return
		game.spellbook.loadout([Rules.Weapon.FIREBALL])
		game.spellbook.spells[0].clock = 1000.0
		game.wave_clock = 1000.0
		game.xp_goal = 1000
		var balance := game.balances.duplicate()
		game.elapsed = Rules.CAMPAIGN_FINALE_TIME - 0.03
		await _frames(5)
		var guardian: Enemy = get_first_node_in_group("bosses")
		var surge: Dictionary = Rules.CAMPAIGN_FINALES[stage][0]
		var runner_count := 0
		for enemy: Enemy in get_nodes_in_group("enemies"):
			if enemy.campaign_runner:
				runner_count += 1
				_expect(is_equal_approx(enemy.move_speed, surge.runner_speed), "arena %d applies its finale runner speed" % stage)
		_expect(is_instance_valid(guardian) and runner_count >= surge.runners, "arena %d starts its own guardian rally" % stage)
		if not is_instance_valid(guardian):
			return
		game.slam_clock = 0.0
		await _frames(3)
		var slam: Dictionary = Rules.CAMPAIGN_GUARDIAN_SLAMS[stage]
		_expect(game.slam_warning != null and is_equal_approx(game.guardian_slam_radius(), slam.radius),
			"arena %d uses its own guardian telegraph radius" % stage)
		if stage == Rules.ARENAS.size() - 1:
			await _snapshot("cinder_finale")
		game.slam_clock = 0.0
		await _frames(3)
		_expect(game.health <= Rules.PLAYER_MAX_HEALTH - slam.damage + 1.0, "arena %d uses its own slam damage" % stage)
		game.slam_clock = 0.0
		await _frames(3)
		guardian.global_position = game.player.global_position + Vector3.FORWARD * 2.0
		guardian.take_damage(guardian.health)
		if stage == 3:
			_expect(not game._mage_unlocked(4), "the Cinder Sovereign supplies crystals toward Dark Mage")
		_expect(game.slam_warning == null, "defeating the guardian cancels its pending slam")
		await _frames(34)
		balance[stage] += ceili(game.crystal_budget * Rules.CAMPAIGN_GUARDIAN_CRYSTAL_SHARE)
		_expect(game.balances == balance, "arena %d's real pickup only awards its own color" % stage)
		game._drop_crystals(game.crystal_budget * 2, game.player.position + Vector3.FORWARD * 8.0)
		_expect(game.crystals_dropped == game.crystal_budget, "guardian and enemy drops share the same budget")
		game.elapsed = Rules.CAMPAIGN_DURATION - 0.03
		await _frames(82)
		_expect(game.won and game.menu == Campaign.Menu.RESULTS, "surviving arena %d with one spell still counts as a clear" % stage)
		game._continue_after_results()
		await _frames(4)
	await _enter_arena(3)
	_expect(game.weapon_damage.is_empty(), "each arena visit starts with fresh weapon totals")
	game.spellbook.loadout([Rules.Weapon.FIREBALL, Rules.Weapon.FROST_BOLT, Rules.Weapon.LIGHTNING_BOLT, Rules.Weapon.SPINNING_ORBS])
	for spell in game.spellbook.spells:
		spell.clock = 1000.0
	var target := game._spawn_enemy(game.player.position + Vector3.FORWARD * 8.0, 0.0)
	target.health = 25.25
	target.take_damage(7.0, false, -1, false, "fireball")
	target.take_damage(0.25, false, -1, false, "lightning_bolt")
	target.take_damage(100.0, false, -1, false, "frost_bolt")
	target.take_damage(100.0, false, -1, false, "fireball")
	_expect(game.weapon_damage == {"fireball": 7.0, "frost_bolt": 18.0, "lightning_bolt": 0.25},
		"overkill and hits on an already defeated target add no extra damage")
	position = game.player.position
	game._on_hurt(game.health)
	await _frames(4)
	_expect(game.menu == Campaign.Menu.RESULTS and not game.won and not game.player.alive, "defeat ends combat and shows the result")
	_expect(_damage_labels() == ["Weapon damage", "Frost Bolt", "18", "Fireball", "7", "Lightning Bolt", "<1", "Spinning Orbs", "0"],
		"defeat lists weapons strongest first and distinguishes sub-unit damage from zero")
	_expect(root.gui_get_focus_owner() == game.hud.actions[0], "Continue remains focused on the expanded results screen")
	await _snapshot("arena_defeat")
	_press_key(KEY_ENTER)
	await _frames(1)
	_expect(game.player.alive and game.visit == null and not paused, "Enter continues from the defeat screen")
	_expect(game.player.position.distance_to(position) < 0.1, "after defeat the player can walk out from where they fell")

func _damage_labels() -> Array:
	var panel := game.hud.dialog.get_node_or_null("WeaponDamage")
	if panel == null:
		return []
	return panel.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)

func _enter_arena(index: int) -> void:
	var entry: Vector3 = Region.ARENA_ENTRIES[index]
	game.player.position = entry + Vector3(-signf(entry.x) * 2.0, 0.04, 0.0)
	game.player.velocity = Vector3.ZERO
	await _frames(3)
	await _walk("move_left" if entry.x < 0.0 else "move_right", 50, func() -> bool: return game.arena == index)
	_expect(game.arena == index and game.visit != null, "arena %d can be entered by walking through its arch" % index)
	await _frames(4)

func _test_save() -> void:
	var reloaded := Campaign.new()
	reloaded.progress_path = save_path
	reloaded._load_progress()
	_expect(reloaded.balances == game.balances and reloaded.open_arenas == game.open_arenas, "arena access and crystal balances save")
	_expect(reloaded.mage_costs == game.mage_costs and reloaded.starter_mage == game.starter_mage, "mage purchases and starter selection persist")
	var current := ConfigFile.new()
	current.load(save_path)
	_expect(not current.has_section("loadout") and not current.has_section("spells") and not current.has_section("weapons"), "the save contains no weapon progression")
	reloaded.free()
	var legacy := ConfigFile.new()
	legacy.set_value("crystals", "crystal_green", 7)
	legacy.set_value("arenas", "open", 3)
	legacy.set_value("mages", "starter", "frost")
	legacy.set_value("mage_prices", "frost", 0)
	legacy.set_value("mage_prices", "arcane", 9)
	legacy.set_value("spells", "arcane_bolt", 0)
	legacy.set_value("weapons", "Frost Shard", 0)
	legacy.set_value("weapons", "equipped", 3)
	legacy.save(save_path)
	reloaded = Campaign.new()
	reloaded.progress_path = save_path
	reloaded._load_progress()
	_expect(reloaded.team == [1] and reloaded.mage_costs == [0, 0, 9, 16, 20] and reloaded.open_arenas == 3 and reloaded.balances == [7, 0, 0, 0],
		"existing saves retain unlocked mages, partial mage payments, the starter, currency and arena progress")
	reloaded._save_progress()
	current.load(save_path)
	_expect(not current.has_section("spells") and not current.has_section("weapons"), "resaving drops the retired weapon purchases")
	reloaded.free()

func _test_reset(hall_spawn: Vector3) -> void:
	await _walk("move_left", 65, func() -> bool: return game.arena == Campaign.GROUNDS)
	var saved := FileAccess.get_file_as_string(save_path)
	var balance := game.balances.duplicate()
	_press_key(KEY_ESCAPE)
	_expect(game.arena == Campaign.GROUNDS and game.menu == Campaign.Menu.PAUSE and game.hud.actions.size() == 3, "Escape in the grounds offers a progress reset and Exit Game")
	game.hud.choose_option(1)
	_expect(game.menu == Campaign.Menu.RESET and game.hud.actions.size() == 2, "selecting reset asks for confirmation first")
	_expect(get_root().gui_get_focus_owner() == game.hud.actions[0], "confirmation focuses Cancel by default")
	await _snapshot("reset_confirmation")
	_press_key(KEY_2)
	_expect(game.menu == Campaign.Menu.RESET, "repeating the pause shortcut cannot confirm a reset")
	_press_key(KEY_ESCAPE)
	_expect(game.menu == Campaign.Menu.PAUSE and game.balances == balance and FileAccess.get_file_as_string(save_path) == saved, "cancel keeps progress in memory and on disk")
	game.hud.choose_option(1)
	game.hud.choose_option(1)
	await _frames(4)
	_expect(game.menu == Campaign.Menu.CLOSED and not paused and game.arena == Campaign.MAGE_HALL, "confirming reset returns to the Mage Hall")
	_expect(game.player.position.distance_to(hall_spawn) < 0.1 and game.open_arenas == 1 and game.world.locked_gates.size() == 3, "reset restores the starting position and arena gates")
	var prices := Rules.MAGES.map(func(mage: Dictionary) -> int: return mage.cost)
	_expect(game.mage_costs == prices and game.team == [0] and game.balances == [0, 0, 0, 0], "reset restores the starting mage roster and empty crystal balances")
	var reloaded := Campaign.new()
	reloaded.progress_path = save_path
	reloaded._load_progress()
	_expect(reloaded.mage_costs == prices and reloaded.open_arenas == 1 and reloaded.team == [0] and reloaded.balances == [0, 0, 0, 0], "reset persists across reload, including for a legacy save")
	reloaded.free()
	_press_key(KEY_ESCAPE)
	_expect(game.menu == Campaign.Menu.PAUSE and game.hud.actions.size() == 3, "Escape also offers reset and Exit Game in the Mage Hall")
	_press_key(KEY_ESCAPE)

func _test_hall_return() -> void:
	var player := game.player
	player.position = Region.CROSSROADS_SPAWN
	await _frames(6)
	player.head.rotation.y = -1.7
	player.avatar.face(Vector3.BACK)
	player.last_move_direction = Vector3.BACK
	var pitch := lerpf(Rules.CAMERA_PITCH_MIN_DEGREES, Rules.CAMERA_PITCH_MAX_DEGREES, 0.75)
	player.camera_pitch.rotation_degrees.x = pitch
	player.position = Region.HALL_PORTAL + Vector3.UP * 0.04
	await _frames(6)
	_expect(game.arena == Campaign.MAGE_HALL and player.position.distance_to(MageHall.SPAWN) < 0.1 and _faces_forward(),
		"the Crossroads portal lands facing the Mage Hall stations")
	_expect(is_equal_approx(player.camera_pitch.rotation_degrees.x, pitch), "the Hall return keeps the chosen camera pitch")

	var world := game.world
	var former_practice_portal := Vector3(0.0, 0.04, 12.3)
	var former_practice_hub := Vector3(0.0, 0.0, 132.0)
	_expect(world.portal_destination(former_practice_portal) == Vector3.INF, "the Crossroads has no practice portal")
	var floor_probe := PhysicsRayQueryParameters3D.create(former_practice_hub + Vector3.UP, former_practice_hub + Vector3.DOWN, 1)
	_expect(world.get_world_3d().direct_space_state.intersect_ray(floor_probe).is_empty(), "the former practice hub has no collision geometry")
	_expect(world.arena_at(former_practice_hub + Vector3.BACK * 50.0) == -1, "the former practice rooms no longer start combat")

func _faces_forward() -> bool:
	var player := game.player
	return (-player.head.global_basis.z).is_equal_approx(Vector3.FORWARD) \
		and (-player.avatar.model.global_basis.z).is_equal_approx(Vector3.FORWARD) \
		and player.last_move_direction.is_equal_approx(Vector3.FORWARD)

func _test_world_signage() -> void:
	for label: Label3D in game.world.find_children("*", "Label3D", true, false):
		_expect(not label.text.contains("crystal drops") and not label.text.contains("←") and not label.text.contains("→"),
			"the old arena captions and directional signs are gone")
		_expect(Rules.ARENAS.all(func(stage: Dictionary) -> bool: return not label.text.containsn(stage.name)),
			"arena names are absent from the world signage")

func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func _walk(action: StringName, count: int, until: Callable) -> void:
	Input.action_press(action)
	for frame in count:
		await physics_frame
		if until.call():
			break
	Input.action_release(action)

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _snapshot(label: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.testdata/spellgarden_%s.png" % label)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures.append(message)

func _finish() -> void:
	DirAccess.remove_absolute(save_path)
	if failures.is_empty():
		print("Spellgarden campaign test passed")
	quit(0 if failures.is_empty() else 1)
