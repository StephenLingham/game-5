extends CharacterBody3D

const Rules = preload("res://scripts/consts.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Vfx = preload("res://scripts/vfx/spell_vfx.gd")
const Visual = preload("res://scripts/vfx/spell_visual.gd")

signal landed(enemy: Enemy)

var spell: Dictionary
var stats: Dictionary
var direction: Vector3
var target: Enemy
var shooter: Node3D
var flight_left: float
var bounces: int
var radius: float
var size_multiplier := 1.0
var piercing: bool
var hit: Dictionary = {}
var visual: Visual
var vfx: Vfx
var trail_until_next := 0.0
var trail_spacing: float

static func aim_point(enemy: Enemy) -> Vector3:
	return enemy.global_position + Vector3.UP * 0.68 * enemy.scale.y

static func can_hit(enemy: Enemy) -> bool:
	return is_instance_valid(enemy) and not (enemy.defeated or enemy.emerging or enemy.executing)

static func cast_damage(enemy: Enemy, buffs: Dictionary, origin: Vector3, weapon_id: String) -> void:
	var critical := randf() < float(buffs.crit)
	var amount: float = buffs.damage * (Rules.CRIT_DAMAGE_MULTIPLIER if critical else 1.0)
	enemy.take_damage(amount, critical, -1, false, weapon_id)
	if not enemy.defeated:
		if buffs.has("slow"):
			enemy.slow(buffs.slow, Rules.SPELL_SLOW_DURATION)
		if buffs.has("push"):
			enemy.apply_knockback(origin, float(buffs.push) * (0.35 if enemy.is_in_group("bosses") else 1.0))

func _ready() -> void:
	add_to_group("spell_shots")
	collision_layer = 0
	collision_mask = 1 | 4
	flight_left = (spell.range + 3.0) / spell.speed
	bounces = stats.get("bounces", 0)
	piercing = spell.id in ["fire_blast", "tornado"]
	radius = stats.size if spell.id == "fire_blast" else (0.84 if spell.id == "tornado" else 0.21) * size_multiplier
	var marker := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	marker.shape = sphere
	add_child(marker)
	# Wide spells travel low, but their collision sphere needs floor clearance.
	if piercing:
		position.y = radius + 0.12
		direction.y = 0.0
		direction = direction.normalized()
	visual = Visual.new()
	add_child(visual)
	visual.build(spell.id, spell.color, radius)
	if spell.id != "fire_blast":
		visual.scale = Vector3.ONE * size_multiplier
	trail_spacing = 0.58 if piercing else 0.90
	_orient_visual()

func _physics_process(delta: float) -> void:
	flight_left -= delta
	if flight_left <= 0.0:
		queue_free()
		return
	if is_instance_valid(target) and can_hit(target):
		direction = (aim_point(target) - global_position).normalized()
	else:
		target = null
	_orient_visual()
	var start := global_position
	_travel(direction * float(spell.speed) * delta)
	_leave_trail(start)

func _orient_visual() -> void:
	if not direction.is_zero_approx():
		var up := Vector3.BACK if absf(direction.y) > 0.98 else Vector3.UP
		visual.look_at(visual.global_position + direction, up)

func _travel(motion: Vector3) -> void:
	# Sweep the remaining motion after every piercing hit, including touching enemies.
	while motion.length_squared() > 0.000001:
		var collision := move_and_collide(motion)
		if collision == null:
			return
		var enemy := collision.get_collider() as Enemy
		if enemy == null:
			_impact(collision.get_position(), false)
			_explode()
			queue_free()
			return
		if not piercing:
			_impact(collision.get_position(), false)
		if can_hit(enemy) and not hit.has(enemy.get_instance_id()):
			hit[enemy.get_instance_id()] = true
			if piercing:
				_impact(collision.get_position(), true)
			cast_damage(enemy, stats, shooter.global_position, spell.id)
			landed.emit(enemy)
		if piercing:
			add_collision_exception_with(enemy)
			motion = collision.get_remainder()
			continue
		_explode()
		if bounces > 0:
			target = _next_bounce()
			if target != null:
				bounces -= 1
				add_collision_exception_with(enemy)
				flight_left = maxf(flight_left, Rules.ARCANE_BOUNCE_RANGE / float(spell.speed) + 0.2)
				return
		queue_free()
		return

func _leave_trail(start: Vector3) -> void:
	if vfx == null:
		return
	var motion := global_position - start
	var distance := motion.length()
	if distance <= 0.0:
		return
	var travel := motion / distance
	while trail_until_next < distance:
		vfx.trail(spell.id, start + travel * trail_until_next, travel, radius)
		trail_until_next += trail_spacing
	trail_until_next -= distance

func _impact(contact: Vector3, through: bool) -> void:
	if vfx != null:
		# The fireball blast is centered on the projectile, matching its splash test.
		var at := global_position if spell.id == "fireball" else contact
		vfx.impact(spell.id, at, float(stats.get("radius", 0.0)), through)

func _next_bounce() -> Enemy:
	var nearest: Enemy
	var best := Rules.ARCANE_BOUNCE_RANGE ** 2
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if not can_hit(enemy) or hit.has(enemy.get_instance_id()):
			continue
		var point := aim_point(enemy)
		var distance := global_position.distance_squared_to(point)
		if distance < best:
			var ray := PhysicsRayQueryParameters3D.create(global_position, point, 1)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				nearest = enemy
				best = distance
	return nearest

func _explode() -> void:
	if not stats.has("radius"):
		return
	var blast: float = stats.radius
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if can_hit(enemy) and not hit.has(enemy.get_instance_id()) and global_position.distance_squared_to(aim_point(enemy)) <= blast * blast:
			cast_damage(enemy, stats, shooter.global_position, spell.id)
			landed.emit(enemy)
