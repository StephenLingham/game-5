extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Shot = preload("res://scripts/spell_shot.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Player = preload("res://scripts/player.gd")
const MageAvatar = preload("res://scripts/mage_avatar.gd")
const Vfx = preload("res://scripts/vfx/spell_vfx.gd")
const Visual = preload("res://scripts/vfx/spell_visual.gd")

var player: Player
var spells: Array[Dictionary] = []
var field: Visual
var orbs: Array[Visual] = []
var vfx: Vfx
var orbit_angle := 0.0
var orbit_time := 0.0
var next_orb_hit: Dictionary = {}
var mages: Array[int] = []
var damage_multiplier := 1.0
var rate_multiplier := 1.0
var size_multiplier := 1.0
var extra_projectiles := 0
var extra_bounces := 0
var combat_time := 0.0

func _ready() -> void:
	vfx = Vfx.new()
	add_child(vfx)

func loadout(indices: Array[int]) -> void:
	_clear_spell_visuals()
	spells.clear()
	for index in indices:
		equip(index)

func has_spell(index: int) -> bool:
	var id: String = Rules.WEAPONS[index].id
	return spells.any(func(spell: Dictionary) -> bool: return spell.data.id == id)

func equip(index: int, owner: MageAvatar = null) -> void:
	var spell: Dictionary = Rules.WEAPONS[index]
	for entry in spells:
		if entry.data.id == spell.id:
			if owner != null:
				entry.caster = owner
			return
	if spells.size() >= Rules.MAX_TEAM_SIZE:
		return
	var stats := {}
	for stat in spell.stats:
		stats[stat] = spell.stats[stat][0]
	var entry := {"data": spell, "stats": stats, "level": 1, "clock": 0.0, "charge_checked": false,
		"caster": owner if owner != null else player.avatar, "target": null, "chain_ready": 0.0}
	spells.append(entry)
	_add_spell_visual(entry)

func next_stat(spell: Dictionary, stat: String, rarity: Dictionary = Rules.UPGRADE_RARITIES[0]) -> float:
	var step: float = spell.data.stats[stat][1]
	var bonus: float = step * rarity.boost
	match stat:
		"count", "orbs", "bounces":
			bonus = step + rarity.extra_units
		"damage":
			bonus = roundf(bonus)
		"crit", "slow":
			bonus = snappedf(bonus, 0.001)
		"push":
			bonus = snappedf(bonus, 0.1)
		_:
			bonus = snappedf(bonus, 0.01)
	var value: float = spell.stats[stat] + bonus
	if stat == "crit":
		return minf(value, Rules.CRIT_CHANCE_CAP)
	if stat == "slow":
		return minf(value, 0.65)
	return value

func available_upgrades() -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	for spell in spells:
		if spell.level >= Rules.MAX_WEAPON_LEVEL:
			continue
		for stat in spell.stats:
			var value := next_stat(spell, stat)
			if value > float(spell.stats[stat]) + 0.001:
				offers.append({"spell": spell, "stat": stat, "value": value})
	return offers

func apply_upgrade(offer: Dictionary) -> void:
	var spell: Dictionary = offer.spell
	spell.stats[offer.stat] = offer.value
	spell.level += 1
	_refresh_visuals()

func set_party_level(level: int) -> void:
	var bonus := 1.0 + Rules.MAGE_PASSIVE_PER_LEVEL * level
	damage_multiplier = bonus if 0 in mages else 1.0
	rate_multiplier = bonus if 1 in mages else 1.0
	var next_size := bonus if 2 in mages else 1.0
	@warning_ignore("integer_division")
	var extra := level / Rules.MAGE_EXTRA_EVERY_LEVELS
	var next_projectiles := extra if 3 in mages else 0
	if not is_equal_approx(next_size, size_multiplier) or next_projectiles != extra_projectiles:
		size_multiplier = next_size
		extra_projectiles = next_projectiles
		_refresh_visuals()
	extra_bounces = extra if 4 in mages else 0

func effective_stat(_spell: Dictionary, stat: String, value: float) -> float:
	match stat:
		"damage": return value * damage_multiplier
		"rate", "spin": return value * rate_multiplier
		"radius", "size": return value * size_multiplier
		"count", "orbs": return value + extra_projectiles
		_: return value

func combat_stats(spell: Dictionary) -> Dictionary:
	var stats: Dictionary = spell.stats.duplicate()
	for stat in stats:
		stats[stat] = effective_stat(spell, stat, stats[stat])
	if extra_projectiles > 0 and not stats.has("count") and spell.data.has("speed"):
		stats.count = 1 + extra_projectiles
	return stats

static func stat_text(stat: String, value: float) -> String:
	match stat:
		"crit", "slow":
			var percent := value * 100.0
			return ("%.0f%%" if is_equal_approx(percent, roundf(percent)) else "%.1f%%") % percent
		"rate":
			return "%.2f/s" % value
		"spin":
			return "%.2f rev/s" % value
		"radius", "size":
			return "%.2f m" % value
		"push":
			return "%.1f" % value
		_:
			return str(roundi(value))

func step(delta: float) -> void:
	combat_time += delta
	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemies")
	var claimed := {}
	for spell in spells:
		var caster: MageAvatar = spell.caster
		var target := _track_target(spell, enemies, claimed)
		spell.target = target
		if target != null:
			claimed[target] = true
			caster.aim(Shot.aim_point(target) - caster.muzzle.global_position)
		if spell.data.id == "spinning_orbs":
			_spin_orbs(spell, enemies, delta)
			continue
		if spell.data.id == "arcane_field":
			field.position = _field_position(caster)
		spell.clock = maxf(0.0, spell.clock - delta * rate_multiplier)
		if spell.clock > 0.0:
			_preview_charge(spell, target != null)
			continue
		if target == null:
			continue
		var cast := _pulse_field(spell, enemies) if spell.data.id == "arcane_field" else _cast_volley(spell, enemies, target)
		if cast:
			spell.clock = 1.0 / float(spell.stats.rate)
			spell.charge_checked = false

func _track_target(spell: Dictionary, enemies: Array[Node], claimed: Dictionary) -> Enemy:
	var caster: MageAvatar = spell.caster
	var area_attack: bool = spell.data.id in ["spinning_orbs", "arcane_field"]
	var origin := caster.global_position if area_attack else caster.muzzle.global_position
	var radius: float = effective_stat(spell, "size", spell.stats.size) if spell.data.id == "arcane_field" else spell.data.range
	var radius_squared := radius * radius
	var current = spell.target
	if is_instance_valid(current) and Shot.can_hit(current) and not claimed.has(current):
		if _target_distance_squared(current, origin, area_attack) <= radius_squared and (area_attack or _can_see(current, origin)):
			return current
	var best: Enemy
	var best_score := INF
	for enemy: Enemy in enemies:
		if not Shot.can_hit(enemy):
			continue
		var distance := _target_distance_squared(enemy, origin, area_attack)
		# Prefer a free target anywhere in reach, then favor the nearer enemy.
		var score := distance + (radius_squared + 1.0 if claimed.has(enemy) else 0.0)
		if distance <= radius_squared and score < best_score and (area_attack or _can_see(enemy, origin)):
			best = enemy
			best_score = score
	return best

func _target_distance_squared(enemy: Enemy, origin: Vector3, area_attack: bool) -> float:
	if area_attack:
		var offset := enemy.global_position - origin
		return Vector2(offset.x, offset.z).length_squared()
	return origin.distance_squared_to(Shot.aim_point(enemy))

func _can_see(enemy: Enemy, origin: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin, Shot.aim_point(enemy), 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _preview_charge(spell: Dictionary, has_target: bool) -> void:
	var kind: String = spell.data.id
	if spell.charge_checked or spell.clock > Vfx.CHARGE_TIME or kind not in ["fireball", "fire_blast",
			"arcane_bolt", "arcane_missile", "frost_bolt", "ice_shard"]:
		return
	spell.charge_checked = true
	var caster: MageAvatar = spell.caster
	if has_target:
		vfx.charge(kind, caster.focus_gem)

func _cast_volley(spell: Dictionary, enemies: Array[Node], primary: Enemy = null) -> bool:
	var data: Dictionary = spell.data
	var stats := combat_stats(spell)
	var caster: MageAvatar = spell.caster
	var origin := caster.muzzle.global_position
	var fan: bool = data.id == "ice_shard"
	var count := int(stats.get("count", 1))
	var base_count := int(spell.stats.get("count", 1))
	var targets := _targets(enemies, origin, data.range, 1 if fan else count, primary)
	if targets.is_empty():
		return false
	var aim := (Shot.aim_point(targets[0]) - origin).normalized()
	caster.aim(aim)
	vfx.release(data.id, caster.focus_gem.global_position, aim)
	var aura_stats := _aura_projectile(stats)
	var burst := {"chained": false}
	if fan:
		for index in count:
			var spread := minf(8.0, 58.0 / maxf(1, count - 1))
			var angle := deg_to_rad(spread * (index - (count - 1) * 0.5))
			var at_edge := absf(index - (count - 1) * 0.5) >= base_count * 0.5
			_spawn_shot(spell, aura_stats if at_edge else stats, origin, aim.rotated(Vector3.UP, angle), burst)
	elif data.id == "lightning_bolt":
		var strikes: Array[Vector3] = []
		for index in targets.size():
			var enemy := targets[index]
			strikes.append(Shot.aim_point(enemy))
			Shot.cast_damage(enemy, stats if index < base_count else aura_stats, origin, data.id)
			_chain_once(enemy, spell, burst)
		vfx.lightning_volley(strikes, data.color)
	else:
		for index in targets.size():
			var enemy := targets[index]
			var direction := (Shot.aim_point(enemy) - origin).normalized()
			_spawn_shot(spell, stats if index < base_count else aura_stats, origin, direction, burst, enemy if data.id == "arcane_missile" else null)
	return true

func _targets(enemies: Array[Node], origin: Vector3, radius: float, count: int, primary: Enemy = null) -> Array[Enemy]:
	var chosen: Array[Enemy] = []
	if primary != null:
		chosen.append(primary)
		if count == 1:
			return chosen
	var candidates: Array[Enemy] = []
	for enemy: Enemy in enemies:
		if enemy != primary and Shot.can_hit(enemy) and origin.distance_squared_to(Shot.aim_point(enemy)) <= radius * radius:
			candidates.append(enemy)
	candidates.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return origin.distance_squared_to(Shot.aim_point(a)) < origin.distance_squared_to(Shot.aim_point(b)))
	for enemy in candidates:
		if _can_see(enemy, origin):
			chosen.append(enemy)
			if chosen.size() == count:
				break
	return chosen

func _spawn_shot(spell: Dictionary, stats: Dictionary, origin: Vector3, direction: Vector3, burst: Dictionary, target: Enemy = null) -> void:
	var shot := Shot.new()
	shot.position = to_local(origin)
	shot.direction = direction
	shot.spell = spell.data
	shot.stats = stats
	shot.size_multiplier = size_multiplier
	shot.target = target
	shot.shooter = spell.caster
	shot.vfx = vfx
	if extra_bounces > 0:
		shot.landed.connect(_chain_once.bind(spell, burst))
	add_child(shot)

func _pulse_field(spell: Dictionary, enemies: Array[Node]) -> bool:
	var pulsed := false
	var stats := combat_stats(spell)
	var radius: float = stats.size
	var origin: Vector3 = spell.caster.global_position
	var burst := {"chained": false}
	for enemy: Enemy in enemies:
		var offset := enemy.global_position - origin
		if Shot.can_hit(enemy) and Vector2(offset.x, offset.z).length_squared() <= radius * radius:
			Shot.cast_damage(enemy, stats, origin, spell.data.id)
			_chain_once(enemy, spell, burst)
			pulsed = true
	if pulsed:
		vfx.field_pulse(field.global_position, radius)
	return pulsed

func _spin_orbs(spell: Dictionary, enemies: Array[Node], delta: float) -> void:
	var stats := combat_stats(spell)
	var bonus_stats := _aura_projectile(stats)
	var caster: MageAvatar = spell.caster
	var burst := {"chained": false}
	orbit_angle = fposmod(orbit_angle + float(stats.spin) * TAU * delta, TAU)
	orbit_time += delta * rate_multiplier
	# Prune expired and dead entries so the contact table stays bounded during a run.
	for id in next_orb_hit.keys():
		if next_orb_hit[id] <= orbit_time:
			next_orb_hit.erase(id)
	for index in orbs.size():
		var angle := orbit_angle + TAU * index / orbs.size()
		var spot := to_local(caster.global_position) + Vector3.UP * 0.82 + Vector3(cos(angle), 0, sin(angle)) * float(spell.data.range)
		var orb := orbs[index]
		var from := orb.position
		orb.position = spot
		var displacement := spot - from
		# Avoid a streak across the arena when an upgrade rebuilds the orbiters.
		if displacement.length_squared() < 2.25 and fmod(orbit_time + index * 0.04, 0.043) < delta:
			vfx.trail("spinning_orbs", orb.global_position, displacement.normalized(), 0.45)
		for enemy: Enemy in enemies:
			if not Shot.can_hit(enemy) or next_orb_hit.has(enemy.get_instance_id()):
				continue
			if to_global(spot).distance_squared_to(Shot.aim_point(enemy)) < (0.62 * size_multiplier + 0.68 * enemy.scale.x) ** 2:
				vfx.impact("spinning_orbs", Shot.aim_point(enemy))
				Shot.cast_damage(enemy, stats if index < int(spell.stats.orbs) else bonus_stats, caster.global_position, spell.data.id)
				next_orb_hit[enemy.get_instance_id()] = orbit_time + 0.30
				_chain_once(enemy, spell, burst)

func _aura_projectile(stats: Dictionary) -> Dictionary:
	var bonus := stats.duplicate()
	bonus.damage *= Rules.MAGE_AURA_PROJECTILE_DAMAGE
	bonus.erase("bounces")
	return bonus

func _chain_once(enemy: Enemy, spell: Dictionary, burst: Dictionary) -> void:
	if extra_bounces == 0 or burst.chained or combat_time < spell.chain_ready:
		return
	var point := Shot.aim_point(enemy)
	var touched := {enemy.get_instance_id(): true}
	var enemies := get_tree().get_nodes_in_group("enemies")
	var bounce_damage: float = spell.stats.damage * damage_multiplier * Rules.MAGE_AURA_BOUNCE_DAMAGE
	burst.chained = true
	spell.chain_ready = combat_time + Rules.MAGE_AURA_CHAIN_INTERVAL
	for index in extra_bounces:
		var available := enemies.filter(func(target: Enemy) -> bool: return not touched.has(target.get_instance_id()))
		var targets := _targets(available, point, Rules.ARCANE_BOUNCE_RANGE, 1)
		if targets.is_empty():
			break
		var target := targets[0]
		var next := Shot.aim_point(target)
		vfx.lightning(point, next, Rules.MAGES[4].color, 0.09)
		target.take_damage(bounce_damage, false, -1, false, spell.data.id)
		touched[target.get_instance_id()] = true
		point = next

func _refresh_visuals() -> void:
	_clear_spell_visuals()
	for spell in spells:
		_add_spell_visual(spell)

func _clear_spell_visuals() -> void:
	for orb in orbs:
		orb.queue_free()
	orbs.clear()
	if is_instance_valid(field):
		field.queue_free()
		field = null
func _add_spell_visual(spell: Dictionary) -> void:
	if spell.data.id == "spinning_orbs":
		for index in int(spell.stats.orbs) + extra_projectiles:
			var orb := Visual.new()
			orb.position = to_local(spell.caster.global_position)
			add_child(orb)
			orb.build(spell.data.id, spell.data.color, 0.0)
			orb.scale = Vector3.ONE * size_multiplier
			orbs.append(orb)
	elif spell.data.id == "arcane_field":
		field = Visual.new()
		field.position = _field_position(spell.caster)
		add_child(field)
		field.build(spell.data.id, spell.data.color, effective_stat(spell, "size", spell.stats.size))

func _field_position(caster: MageAvatar) -> Vector3:
	var at := to_local(caster.global_position)
	return Vector3(at.x, 0.04, at.z)
