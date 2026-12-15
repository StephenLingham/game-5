extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Shot = preload("res://scripts/spell_shot.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Player = preload("res://scripts/player.gd")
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

func equip(index: int) -> void:
	if spells.size() >= Rules.MAX_WEAPONS or has_spell(index):
		return
	var spell: Dictionary = Rules.WEAPONS[index]
	var stats := {}
	for stat in spell.stats:
		stats[stat] = spell.stats[stat][0]
	var entry := {"data": spell, "stats": stats, "level": 1, "clock": 0.0, "charge_checked": false}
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
	var enemies: Array[Node] = get_tree().get_nodes_in_group("enemies")
	for spell in spells:
		if spell.data.id == "spinning_orbs":
			_spin_orbs(spell, enemies, delta)
			continue
		if spell.data.id == "arcane_field":
			field.position = Vector3(player.position.x, 0.04, player.position.z)
		spell.clock = maxf(0.0, spell.clock - delta)
		if spell.clock > 0.0:
			_preview_charge(spell, enemies)
			continue
		var cast := _pulse_field(spell, enemies) if spell.data.id == "arcane_field" else _cast_volley(spell, enemies)
		if cast:
			spell.clock = 1.0 / float(spell.stats.rate)
			spell.charge_checked = false

func _preview_charge(spell: Dictionary, enemies: Array[Node]) -> void:
	var kind: String = spell.data.id
	if spell.charge_checked or spell.clock > Vfx.CHARGE_TIME or kind not in ["fireball", "fire_blast",
			"arcane_bolt", "arcane_missile", "frost_bolt", "ice_shard"]:
		return
	spell.charge_checked = true
	if not _targets(enemies, player.muzzle.global_position, spell.data.range, 1).is_empty():
		vfx.charge(kind, player.focus_gem)

func _cast_volley(spell: Dictionary, enemies: Array[Node]) -> bool:
	var data: Dictionary = spell.data
	var origin := player.muzzle.global_position
	var fan: bool = data.id == "ice_shard"
	var count := int(spell.stats.get("count", 1))
	var targets := _targets(enemies, origin, data.range, 1 if fan else count)
	if targets.is_empty():
		return false
	var aim := (Shot.aim_point(targets[0]) - origin).normalized()
	player.aim_avatar(aim)
	vfx.release(data.id, player.focus_gem.global_position, aim)
	if fan:
		for index in count:
			var spread := minf(8.0, 58.0 / maxf(1, count - 1))
			var angle := deg_to_rad(spread * (index - (count - 1) * 0.5))
			_spawn_shot(spell, origin, aim.rotated(Vector3.UP, angle))
	else:
		for enemy in targets:
			var direction := (Shot.aim_point(enemy) - origin).normalized()
			_spawn_shot(spell, origin, direction, enemy if data.id == "arcane_missile" else null)
	return true

func _targets(enemies: Array[Node], origin: Vector3, radius: float, count: int) -> Array[Enemy]:
	var candidates: Array[Enemy] = []
	for enemy: Enemy in enemies:
		if Shot.can_hit(enemy) and origin.distance_squared_to(Shot.aim_point(enemy)) <= radius * radius:
			candidates.append(enemy)
	candidates.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return origin.distance_squared_to(Shot.aim_point(a)) < origin.distance_squared_to(Shot.aim_point(b)))
	var chosen: Array[Enemy] = []
	for enemy in candidates:
		var ray := PhysicsRayQueryParameters3D.create(origin, Shot.aim_point(enemy), 1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			chosen.append(enemy)
			if chosen.size() == count:
				break
	return chosen

func _spawn_shot(spell: Dictionary, origin: Vector3, direction: Vector3, target: Enemy = null) -> void:
	var shot := Shot.new()
	shot.position = to_local(origin)
	shot.direction = direction
	shot.spell = spell.data
	shot.stats = spell.stats.duplicate()
	shot.target = target
	shot.shooter = player
	shot.vfx = vfx
	add_child(shot)

func _pulse_field(spell: Dictionary, enemies: Array[Node]) -> bool:
	var pulsed := false
	var radius: float = spell.stats.size
	for enemy: Enemy in enemies:
		var offset := enemy.position - player.position
		if Shot.can_hit(enemy) and Vector2(offset.x, offset.z).length_squared() <= radius * radius:
			Shot.cast_damage(enemy, spell.stats, player.global_position)
			pulsed = true
	if pulsed:
		vfx.field_pulse(field.global_position, radius)
	return pulsed

func _spin_orbs(spell: Dictionary, enemies: Array[Node], delta: float) -> void:
	orbit_angle = fposmod(orbit_angle + float(spell.stats.spin) * TAU * delta, TAU)
	orbit_time += delta
	# Prune expired and dead entries so the contact table stays bounded during a run.
	for id in next_orb_hit.keys():
		if next_orb_hit[id] <= orbit_time:
			next_orb_hit.erase(id)
	for index in orbs.size():
		var angle := orbit_angle + TAU * index / orbs.size()
		var spot := to_local(player.global_position) + Vector3.UP * 0.82 + Vector3(cos(angle), 0, sin(angle)) * float(spell.data.range)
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
			if to_global(spot).distance_squared_to(Shot.aim_point(enemy)) < (0.62 + 0.68 * enemy.scale.x) ** 2:
				vfx.impact("spinning_orbs", Shot.aim_point(enemy))
				Shot.cast_damage(enemy, spell.stats, player.global_position)
				next_orb_hit[enemy.get_instance_id()] = orbit_time + 0.30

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
		for index in int(spell.stats.orbs):
			var orb := Visual.new()
			orb.position = to_local(player.global_position)
			add_child(orb)
			orb.build(spell.data.id, spell.data.color, 0.0)
			orbs.append(orb)
	elif spell.data.id == "arcane_field":
		field = Visual.new()
		field.position = Vector3(player.position.x, 0.04, player.position.z)
		add_child(field)
		field.build(spell.data.id, spell.data.color, spell.stats.size)
