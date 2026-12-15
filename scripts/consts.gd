extends RefCounted

const ARMORY_HALF := 15.0
const ARMORY_PAD_SIZE := 3.5
const CRYSTAL_SPEND_INTERVAL := 0.16
const CRYSTAL_NAMES := ["Green", "Blue", "Violet", "Amber"]
const CRYSTAL_KINDS := ["crystal_green", "crystal_blue", "crystal_violet", "crystal_amber"]
const CRYSTAL_COLORS := [Color("a7ef64"), Color("80e4ff"), Color("e1afff"), Color("ffc170")]
const MAX_WEAPONS := 4
const MAX_WEAPON_LEVEL := 10
const MAX_TEAM_SIZE := 4
const MAGES := [
	{"id": "fire", "name": "Fire Mage", "weapon": 1, "color": Color("ffa276"), "unlock": "Available from the start",
		"passive": "+1% team spell damage per level", "ultimate": "Meteor Shower", "effect": "Five meteors deal heavy area damage", "cooldown": 58.0},
	{"id": "frost", "name": "Frost Mage", "weapon": 3, "color": Color("9aeaff"), "unlock": "Clear Verdant Ruins",
		"passive": "+1% team attack speed per level", "ultimate": "Frost Nova", "effect": "Damages and freezes every enemy for 3s", "cooldown": 55.0},
	{"id": "arcane", "name": "Arcane Mage", "weapon": 9, "color": Color("eea8f9"), "unlock": "Clear Azure Basin",
		"passive": "+1% team spell size per level", "ultimate": "Gravity Well", "effect": "Pulls nearby enemies into a vortex", "cooldown": 52.0},
	{"id": "lightning", "name": "Lightning Mage", "weapon": 10, "color": Color("fbe188"), "unlock": "Clear Amethyst Court",
		"passive": "+1 Lightning Bolt projectile every 3 levels", "ultimate": "Thunder Judgment", "effect": "Hits every enemy for 50% of max HP", "cooldown": 76.0},
	{"id": "dark", "name": "Dark Mage", "weapon": 4, "color": Color("c0a0ff"), "unlock": "Defeat the Cinder Sovereign",
		"passive": "+1 Spinning Orbs bounce every 3 levels", "ultimate": "Soul Reap", "effect": "Marks and executes one random enemy", "cooldown": 60.0},
]
const MAGE_ULTIMATE_WARMUP := 24.0
const MAGE_SHARED_COOLDOWN := 12.0
const MAGE_PASSIVE_PER_LEVEL := 0.01
const MAGE_EXTRA_EVERY_LEVELS := 3
const MAGE_METEOR_COUNT := 5
const MAGE_METEOR_RADIUS := 7.6
const MAGE_METEOR_DAMAGE := 210.0
const MAGE_NOVA_DAMAGE := 34.0
const MAGE_NOVA_FREEZE := 3.0
const MAGE_VORTEX_RADIUS := 34.0
const MAGE_THUNDER_FRACTION := 0.50
const MAGE_REAP_DELAY := 0.72
const MAGE_ORB_BOUNCE_DAMAGE := 0.46
const UPGRADE_RARITIES := [
	{"name": "Common", "color": Color("ffffff"), "weight": 55, "boost": 1.00, "extra_units": 0},
	{"name": "Uncommon", "color": Color("a5ef8e"), "weight": 27, "boost": 1.20, "extra_units": 0},
	{"name": "Rare", "color": Color("91c8ff"), "weight": 12, "boost": 1.45, "extra_units": 1},
	{"name": "Epic", "color": Color("d8afff"), "weight": 5, "boost": 1.80, "extra_units": 1},
	{"name": "Legendary", "color": Color("ffae69"), "weight": 1, "boost": 2.25, "extra_units": 2},
]
const SPELL_STAT_NAMES := {
	"damage": "Damage", "crit": "Crit chance", "rate": "Attack speed",
	"radius": "Blast radius", "count": "Projectiles", "slow": "Slow",
	"spin": "Spin speed", "orbs": "Orb count", "push": "Knockback",
	"bounces": "Bounces", "size": "Size"
}
const WEAPONS := [
	{"id": "zap", "name": "Zap", "description": "A quick spark at the nearest enemy", "color": Color("ffe295"), "cost": 0, "currency": 0, "range": 24.0, "speed": 66.0,
		"stats": {"damage": [55.0, 23.0], "crit": [0.08, 0.13], "rate": [1.9, 0.50]}},
	{"id": "fireball", "name": "Fireball", "description": "Explodes in a burst on impact", "color": Color("ffa276"), "cost": 12, "currency": 0, "range": 24.0, "speed": 40.0,
		"stats": {"damage": [36.0, 16.0], "crit": [0.06, 0.11], "rate": [0.95, 0.25], "radius": [2.6, 0.62]}},
	{"id": "arcane_missile", "name": "Arcane Missile", "description": "Homes in on separate targets", "color": Color("ffc0fa"), "cost": 24, "currency": 0, "range": 26.0, "speed": 36.0,
		"stats": {"damage": [31.0, 12.0], "crit": [0.10, 0.11], "rate": [1.2, 0.29], "count": [2, 1]}},
	{"id": "frost_bolt", "name": "Frost Bolt", "description": "Slows separate targets for 3s", "color": Color("9aeaff"), "cost": 16, "currency": 1, "range": 25.0, "speed": 48.0,
		"stats": {"damage": [32.0, 12.0], "crit": [0.06, 0.11], "rate": [1.1, 0.27], "count": [2, 1], "slow": [0.10, 0.09]}},
	{"id": "spinning_orbs", "name": "Spinning Orbs", "description": "Orbits you and pushes foes away", "color": Color("f7dd7d"), "cost": 34, "currency": 0, "range": 3.2,
		"stats": {"damage": [42.0, 17.0], "crit": [0.08, 0.12], "spin": [0.54, 0.15], "orbs": [2, 1], "push": [6.0, 2.6]}},
	{"id": "arcane_bolt", "name": "Arcane Bolt", "description": "Each bolt bounces between enemies", "color": Color("ddaaff"), "cost": 26, "currency": 2, "range": 24.0, "speed": 55.0,
		"stats": {"damage": [37.0, 13.0], "crit": [0.08, 0.11], "rate": [0.86, 0.19], "count": [1, 1], "bounces": [2, 1]}},
	{"id": "fire_blast", "name": "Fire Blast", "description": "A large fire sphere pierces foes", "color": Color("ffb668"), "cost": 16, "currency": 3, "range": 26.0, "speed": 24.0,
		"stats": {"damage": [63.0, 22.0], "crit": [0.06, 0.12], "rate": [0.73, 0.18], "size": [1.25, 0.37]}},
	{"id": "ice_shard", "name": "Ice Shard", "description": "A fan of shards aimed at one target", "color": Color("b3e1ff"), "cost": 30, "currency": 1, "range": 24.0, "speed": 57.0,
		"stats": {"damage": [27.0, 10.0], "crit": [0.10, 0.12], "rate": [1.16, 0.27], "count": [3, 2]}},
	{"id": "tornado", "name": "Tornado", "description": "A whirlwind sweeps foes aside", "color": Color("b7f5dc"), "cost": 30, "currency": 3, "range": 22.0, "speed": 18.0,
		"stats": {"damage": [45.0, 16.0], "crit": [0.06, 0.13], "rate": [0.77, 0.20], "push": [12.0, 3.3]}},
	{"id": "arcane_field", "name": "Arcane Field", "description": "A circle of repeating damage", "color": Color("eea8f9"), "cost": 16, "currency": 2,
		"stats": {"damage": [24.0, 9.0], "crit": [0.08, 0.12], "rate": [1.6, 0.36], "size": [3.8, 0.72]}},
	{"id": "lightning_bolt", "name": "Lightning Bolt", "description": "Calls lightning down on separate enemies", "color": Color("fbe188"), "cost": 0, "currency": 3, "range": 25.0,
		"stats": {"damage": [46.0, 12.0], "crit": [0.10, 0.10], "rate": [0.80, 0.18], "count": [1, 1]}},
]
const ARENAS := [
	{"name": "Verdant Ruins", "boss": "Moss Sentinel", "currency": 0, "health": 46.0, "boss_health": 2600.0, "wave_bonus": 0, "cap_bonus": 0, "speed": 4.5, "contact": 9.0, "ground": Color("8ac6a0"), "stone": Color("e0d8a9"), "accent": Color("a7ef64"), "sky": Color("71cfc5")},
	{"name": "Azure Basin", "boss": "Basin Keeper", "currency": 1, "health": 91.0, "boss_health": 3750.0, "wave_bonus": 1, "cap_bonus": 4, "speed": 5.0, "contact": 12.0, "ground": Color("92ccde"), "stone": Color("d7e4ed"), "accent": Color("80e4ff"), "sky": Color("73bbef")},
	{"name": "Amethyst Court", "boss": "Amethyst Regent", "currency": 2, "health": 126.0, "boss_health": 4800.0, "wave_bonus": 2, "cap_bonus": 8, "speed": 5.3, "contact": 13.0, "ground": Color("bba8db"), "stone": Color("e8d7e8"), "accent": Color("e1afff"), "sky": Color("a9a4ec")},
	{"name": "Cinder Vault", "boss": "Cinder Sovereign", "currency": 3, "health": 157.0, "boss_health": 7100.0, "wave_bonus": 3, "cap_bonus": 12, "speed": 5.6, "contact": 14.0, "ground": Color("e7af89"), "stone": Color("ffe0ae"), "accent": Color("ffc170"), "sky": Color("eca87f")},
]
const CAMPAIGN_ARENA_HALF := 33.0
const CAMPAIGN_DURATION := 120.0
const CAMPAIGN_FINALE_DURATION := 30.0
const CAMPAIGN_FINALE_TIME := CAMPAIGN_DURATION - CAMPAIGN_FINALE_DURATION
const CAMPAIGN_BUILDUP_PHASES := 3
const CAMPAIGN_FINALE_WAVE_BONUS := 3
const CAMPAIGN_FINALE_CAP_BONUS := 8
const CAMPAIGN_FINALE_INTERVAL_SCALE := 0.81
const CAMPAIGN_FINALE_RUNNERS := 3
const CAMPAIGN_GUARDIAN_FIRST_SLAM := 3.6
const CAMPAIGN_GUARDIAN_SPAWN_FRACTIONS := [1.0, 1.0, 0.73, 1.0]
const CAMPAIGN_GUARDIAN_SLAMS := [
	{"radius": 10.2, "windup": 0.95, "recovery": 1.40, "damage": 30.0},
	{"radius": 10.6, "windup": 0.95, "recovery": 1.30, "damage": 31.0},
	{"radius": 11.0, "windup": 0.90, "recovery": 1.19, "damage": 33.0},
	{"radius": 11.7, "windup": 0.86, "recovery": 1.08, "damage": 36.0},
]
const CAMPAIGN_WAVES := [4, 5, 6, 7, 8]
const CAMPAIGN_WAVE_INTERVALS := [4.8, 4.15, 3.6, 3.05, 2.55]
const CAMPAIGN_WAVE_CAPS := [15, 23, 32, 42, 56]
const CAMPAIGN_VERDANT_CAPS := [15, 23, 28, 40, 47]
const CAMPAIGN_HEALTH_SCALE := [
	[1.0, 1.26, 1.65, 4.55, 6.40],
	[1.0, 1.36, 1.78, 3.30, 4.50],
	[1.0, 1.36, 1.78, 3.35, 4.55],
	[1.0, 1.36, 1.78, 3.45, 4.65],
]
const CAMPAIGN_FINALES := [
	[
		{"count": 14, "interval": 1.55, "cap": 55, "runners": 6, "runner_speed": 10.7, "contact": 13.0, "runner_contact": 17.0},
		{"count": 18, "interval": 1.20, "cap": 69, "runners": 8, "runner_speed": 11.45, "contact": 14.0, "runner_contact": 19.0},
	],
	[
		{"count": 15, "interval": 1.52, "cap": 60, "runners": 6, "runner_speed": 10.85, "contact": 14.0, "runner_contact": 18.0},
		{"count": 19, "interval": 1.17, "cap": 74, "runners": 8, "runner_speed": 11.35, "contact": 15.0, "runner_contact": 20.0},
	],
	[
		{"count": 16, "interval": 1.49, "cap": 65, "runners": 7, "runner_speed": 11.0, "contact": 15.0, "runner_contact": 19.0},
		{"count": 20, "interval": 1.14, "cap": 79, "runners": 9, "runner_speed": 11.5, "contact": 16.0, "runner_contact": 21.0},
	],
	[
		{"count": 17, "interval": 1.46, "cap": 70, "runners": 8, "runner_speed": 11.15, "contact": 16.0, "runner_contact": 20.0},
		{"count": 21, "interval": 1.11, "cap": 84, "runners": 10, "runner_speed": 11.65, "contact": 17.0, "runner_contact": 22.0},
	],
]
const CAMPAIGN_SPEED_STEP := 0.30
const CAMPAIGN_RUNNER_CHANCE := [0.0, 0.12, 0.22, 0.30, 0.44]
const CAMPAIGN_VERDANT_RUNNER_FACTOR := 0.60
const CAMPAIGN_RUNNER_SPEED := 2.40
const CAMPAIGN_BROKEN_RALLY_SLOWDOWN := 0.95
const CAMPAIGN_REGEN := [0.85, 0.68, 0.52, 0.28, 0.14]
const CAMPAIGN_XP_FOR_LEVEL := 24
const CAMPAIGN_XP_LEVEL_STEP := 2
const CAMPAIGN_XP_LEVEL_CAP := 54
const CAMPAIGN_XP_PER_TEAMMATE := 8
const CAMPAIGN_XP_PER_KILL := 12
const CAMPAIGN_XP_PER_GUARDIAN := 72
const CAMPAIGN_CRYSTAL_TARGET_KILLS := [60, 90, 108, 120]
const CAMPAIGN_GUARDIAN_CRYSTAL_SHARE := 0.20
const CAMPAIGN_CRYSTAL_SWEEP_TIME := 1.18
const CAMPAIGN_LEVEL_HEAL := 4.0
const CAMPAIGN_MAX_RANK_XP := 120
const CAMPAIGN_MAX_RANK_HEAL := 6.0
const CAMPAIGN_PICKUP_RADIUS := 3.5
const CAMPAIGN_XP_LIFETIME := 42.0
const SPELL_SLOW_DURATION := 3.0
const ARCANE_BOUNCE_RANGE := 12.0

# Game design settings. Distances in world units, times in seconds.
const ARENA_HALF := 48.0
const RUN_DURATION := 600.0
# Maximum spawn-credit income at each minute boundary, when the crowd is thin.
# The director slows replenishment as the living population approaches its target.
const ENEMY_SPAWN_RATES := [0.4, 0.5, 0.65, 1.0, 1.5, 3.0, 12.0, 30.0, 60.0, 20.0, 20.0]
const ENEMY_POPULATION_TARGETS := [12, 18, 26, 40, 60, 90, 130, 180, 230, 280, 320]
const ENEMY_POPULATION_CAP := 400
const ENEMY_SPAWN_TICK := 0.25
const ENEMY_SPAWN_MAX_TICKS := 8
const ENEMY_SPAWN_MAX_PER_FRAME := 32
const ENEMY_SPAWN_CREDIT_CAP := 32.0
const ENEMY_REFILL_MIN_FACTOR := 0.15
const ENEMY_SWARM_TIMES := [150.0, 300.0, 450.0]
const ENEMY_SWARM_DURATION := 30.0
const ENEMY_SWARM_TARGET_MULTIPLIER := 1.5
const ENEMY_SWARM_RATE_MULTIPLIER := 2.0
const ENEMY_FINAL_SWARM_TIME := 540.0
const INITIAL_ENEMY_COUNT := 7
const ENEMY_HEALTH := [100.0, 100.0, 180.0, 260.0, 350.0, 450.0, 550.0, 650.0, 800.0, 10000.0]
const ENEMY_PREVIOUS_TYPE_CHANCE := 0.15
const ENEMY_NEXT_TYPE_CHANCE := 0.10
const ENEMY_SPEED := 3.2
const ENEMY_SPAWN_DISTANCE_MIN := 18.0
const ENEMY_SPAWN_DISTANCE_MAX := 28.0
# Keep even the largest enemy inside the walls (inner face at 47.5).
const ENEMY_SPAWN_EDGE := ARENA_HALF - 2.0
const ENEMY_CLUMP_MIN_SIZE := 3
const ENEMY_CLUMP_MAX_SIZE := 6
const ENEMY_CLUMP_RADIUS := 2.6
const ENEMY_SPAWN_FORWARD_CHANCE := 0.8
const ENEMY_SPAWN_FORWARD_HALF_ANGLE := PI / 3.0
const ENEMY_SPAWN_MOVEMENT_THRESHOLD := 0.5
const ENEMY_EMERGENCE_DURATION := 0.8
const ENEMY_EMERGENCE_DEPTH := 1.5
const ENEMY_EMERGENCE_STAGGER := 0.07
const ENEMY_CONTACT_DAMAGE := 7.0
const ENEMY_CONTACT_COOLDOWN := 0.8

const PLAYER_MAX_HEALTH := 100.0
const PLAYER_HIT_GRACE := 0.45
const HEALTH_REGEN_START := 2.0
const HEALTH_REGEN_END := 0.5
const HEALTH_REGEN_RAMP_START := 120.0
const BASE_ATTACK_INTERVAL := 0.65
const BASE_DAMAGE := 100.0
const BASE_PROJECTILES := 1
const BASE_BOUNCES := 0
const BASE_EXPLOSION_RADIUS := 1.5
const BASE_CRIT_CHANCE := 0.05
const BASE_ATTACK_SPEED := 1.0
const PLAYER_WALK_SPEED := 9.0
const PLAYER_MAX_HOP_SPEED := 18.0
const PLAYER_JUMP_VELOCITY := 7.6
const PLAYER_MEGA_JUMP_VELOCITY := 15.5
const PLAYER_LONG_JUMP_SPEED := 27.0
const FIREBALL_SPEED := 28.0
const FIREBALL_LIFETIME := 5.0
const FIREBALL_SPREAD_DEGREES := 4.0
const CRIT_DAMAGE_MULTIPLIER := 2.0
const CRIT_CHANCE_CAP := 0.75

const XP_BASE_REQUIREMENT := 100.0
const XP_REQUIREMENT_LINEAR := 42.0
const XP_REQUIREMENT_QUADRATIC := 10.0
const XP_DROPS_PER_ENEMY := 1
const XP_PER_DROP := 12.0
const INITIAL_COLLECTION_RADIUS := 2.2
const INITIAL_RELIC_COUNT := 4
const RELIC_SPAWN_INTERVAL := 13.0
const RELIC_FIRST_SPAWN_TIME := 10.0
const MAGNET_FIRST_SPAWN_TIME := 120.0
const OPENING_GRACE_DURATION := 120.0
const RELIC_LEVEL_XP_FRACTION := 0.25
const RELIC_COLLECTION_RADIUS_BONUS := 0.55
const STAR_SPAWN_INTERVAL := 120.0
const STAR_DURATION := 5.0
const STAR_SPEED_MULTIPLIER := 3.0
const MAGNET_SPAWN_INTERVAL := 120.0
const SKILL_COOLDOWN := 60.0
const FROST_DURATION := 4.0
const FORCE_PUSH_STRENGTH := 31.0
const UPGRADE_DAMAGE := 20.0
const UPGRADE_RADIUS := 0.30
const UPGRADE_CRIT_PERCENT := 3.0
const UPGRADE_ATTACK_SPEED_PERCENT := 12.0
const RARITIES := [
	{"name": "Common", "color": Color("f4f4f4"), "mult": 1.0, "weight": 50.0},
	{"name": "Uncommon", "color": Color("59e66b"), "mult": 1.45, "weight": 27.0},
	{"name": "Rare", "color": Color("55a6ff"), "mult": 2.0, "weight": 14.0},
	{"name": "Epic", "color": Color("bd6bff"), "mult": 2.8, "weight": 7.0},
	{"name": "Legendary", "color": Color("ff9d32"), "mult": 4.0, "weight": 2.0}
]
const DASH_DISTANCE := 24
const DASH_DURATION := 0.5
const DASH_COOLDOWN := 3.0
const DASH_CONTACT_RADIUS := 1.15
const DASH_KNOCKBACK_FORCE := 24.0

# Dormant boss prototype settings. The survival run does not spawn a boss.
const BOSS_FIGHT_DURATION := 60.0
const BOSS_SPAWN_TIME := RUN_DURATION - BOSS_FIGHT_DURATION
const BOSS_HEALTH := 500000.0
const BOSS_SPEED := 10.5
const BOSS_SCALE := 3.0
const BOSS_SPAWN_DISTANCE := 25.0
const BOSS_CONTACT_DAMAGE := 22.0
const BOSS_SPECIAL_HIT_DAMAGE := 1500.0
const BOSS_SPECIAL_HIT_COOLDOWN := 1.5

const EXPLOSION_DEATH_PARTICLES := 24
const VORTEX_START_RADIUS := 1.35
const VORTEX_FINAL_SCALE := 0.25
const VORTEX_SHRINK_TIME := 0.65
const VORTEX_OUTER_RADIUS := 1.78
const VORTEX_GROUND_CLEARANCE := 0.12
const VORTEX_ORBIT_RADIUS_MIN := 3.2
const VORTEX_ORBIT_RADIUS_MAX := 4.2
const VORTEX_ORBIT_SPEED_MIN := 2.0
const VORTEX_ORBIT_SPEED_MAX := 4.5

static func upgrade_rarity(roll: int) -> Dictionary:
	for rarity: Dictionary in UPGRADE_RARITIES:
		roll -= rarity.weight
		if roll < 0:
			return rarity
	return UPGRADE_RARITIES.back()
