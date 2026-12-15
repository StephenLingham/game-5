extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Art = preload("res://scripts/mage_art.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Region = preload("res://scripts/armory_world.gd")
const Vortex = preload("res://scripts/vortex.gd")
const Vfx = preload("res://scripts/vfx/spell_vfx.gd")
const Visual = preload("res://scripts/vfx/spell_visual.gd")
const Shot = preload("res://scripts/spell_shot.gd")

var player: Node3D
var world: Region
var room: int
var vfx: Vfx
var cooldowns: Dictionary = {}
var shared_cooldown := 0.0

func prepare(team: Array[int]) -> void:
	for index in team:
		cooldowns[index] = Rules.MAGE_ULTIMATE_WARMUP

func step(delta: float) -> void:
	shared_cooldown = maxf(0.0, shared_cooldown - delta)
	for index in cooldowns:
		cooldowns[index] = maxf(0.0, cooldowns[index] - delta)

func remaining(index: int) -> float:
	return maxf(cooldowns.get(index, 0.0), shared_cooldown)

func cast(index: int) -> bool:
	if not cooldowns.has(index) or remaining(index) > 0.0:
		return false
	var enemies := _living_enemies()
	if enemies.is_empty():
		return false
	var color: Color = Rules.MAGES[index].color
	match index:
		0: _meteor_shower(enemies, color)
		1: _frost_nova(enemies)
		2: _gravity_well()
		3: _thunder_judgment(enemies, color)
		4: _soul_reap(enemies.pick_random(), color)
	cooldowns[index] = Rules.MAGES[index].cooldown
	shared_cooldown = Rules.MAGE_SHARED_COOLDOWN
	return true

func _living_enemies() -> Array[Enemy]:
	var enemies: Array[Enemy] = []
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.get_parent() == get_parent() and not (enemy.defeated or enemy.executing):
			enemies.append(enemy)
	return enemies

func _meteor_shower(enemies: Array[Enemy], color: Color) -> void:
	var origin := player.global_position
	var centers: Array[Vector3] = []
	var candidates: Array[Enemy] = enemies.duplicate()
	for index in Rules.MAGE_METEOR_COUNT:
		if candidates.is_empty():
			candidates = enemies.duplicate()
		var target: Enemy
		var best_score := INF
		for candidate in candidates:
			var at := candidate.global_position
			var score := at.distance_to(origin)
			for center in centers:
				score += maxf(0.0, Rules.MAGE_METEOR_RADIUS - at.distance_to(center)) * 3.0
			if score < best_score:
				best_score = score
				target = candidate
		candidates.erase(target)
		var at := _ground(target.global_position + target.velocity * 0.26)
		if not world.has_spawn_clearance(room, at, 0.4):
			at = _ground(target.global_position)
		centers.append(at)
		_meteor(at, index * 0.15, color)

func _meteor(at: Vector3, delay: float, color: Color) -> void:
	var marker := Art.sigil(self, at, Rules.MAGE_METEOR_RADIUS, color)
	var charcoal := Color("514053")
	var path := Vector3(-6.5, 16.0, 3.5)
	var rock := Visual.new()
	marker.add_child(rock)
	rock.position = path
	rock.build("fire_blast", color, 1.4)
	rock.look_at(marker.global_position)
	Art.gem(rock, Vector3.FORWARD * 0.36, Vector3(1.9, 1.8, 2.3), charcoal)
	for index in 3:
		var tail := Art.gem(rock, Vector3(0.36 * (index - 1), 0, 1.6), Vector3(0.36, 0.32, 4.1 - 0.56 * index), color, true)
		tail.rotation.y = (index - 1) * 0.12
	var fall := marker.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fall.tween_property(rock, "position", Vector3.ZERO, 0.53).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(func() -> void:
		vfx.impact("fireball", at + Vector3.UP * 0.48, Rules.MAGE_METEOR_RADIUS)
		for enemy in _living_enemies():
			if _ground(enemy.global_position).distance_squared_to(at) <= Rules.MAGE_METEOR_RADIUS ** 2:
				enemy.take_damage(Rules.MAGE_METEOR_DAMAGE)
		marker.queue_free()
	)

func _frost_nova(enemies: Array[Enemy]) -> void:
	var at := _ground(player.global_position)
	var radius := 13.0
	for enemy in enemies:
		radius = maxf(radius, _ground(enemy.global_position).distance_to(at) + 3.0)
		enemy.freeze(Rules.MAGE_NOVA_FREEZE)
		enemy.take_damage(Rules.MAGE_NOVA_DAMAGE)
	vfx.frost_nova(at, radius)

func _gravity_well() -> void:
	var here := _ground(player.global_position)
	var ahead := here - player.global_basis.z * 9.0
	var center := _ground(world.room_center(room))
	if not world.has_spawn_clearance(room, ahead, 5.0):
		ahead = here.move_toward(center, 10.0)
		if not world.has_spawn_clearance(room, ahead, 5.0):
			ahead = center
	var vortex := Vortex.new()
	vortex.position = ahead + Vector3.UP * 1.9
	vortex.travel_timer = 0.0
	vortex.campaign_visit = get_parent()
	add_child(vortex)
	var sigil := Art.sigil(self, ahead, 4.3, Rules.MAGES[2].color)
	var hold := sigil.create_tween()
	hold.tween_property(sigil, "rotation:y", TAU, Vortex.ACTIVE_TIME)
	hold.tween_callback(sigil.queue_free)

func _thunder_judgment(enemies: Array[Enemy], color: Color) -> void:
	var points: Array[Vector3] = []
	for enemy in enemies:
		points.append(Shot.aim_point(enemy))
		enemy.take_damage(enemy.max_health * Rules.MAGE_THUNDER_FRACTION)
	vfx.thunderstorm(points, color)

func _soul_reap(enemy: Enemy, color: Color) -> void:
	enemy.executing = true
	enemy.velocity = Vector3.ZERO
	enemy.set_deferred("collision_layer", 0)
	var at := _ground(enemy.global_position)
	var sigil := Art.sigil(self, at, 2.5 * enemy.scale.x, color)
	var point := Shot.aim_point(enemy)
	var core := Art.gem(sigil, Vector3.UP * (point.y - at.y + 2.2), Vector3(0.65, 1.6, 0.65), Color("241635"), true)
	var halo := Art.ring(sigil, core.position, 1.45, 0.10, color)
	halo.rotation.x = 0.94
	var sweep := Node3D.new()
	sweep.position.y = point.y - at.y
	sweep.rotation.y = -1.5
	sigil.add_child(sweep)
	var blade := _reap_blade(sweep, color)
	blade.scale = Vector3.ONE * clampf(enemy.scale.x, 1.0, 1.65)
	blade.rotation.x = 0.42
	var tween := sigil.create_tween().set_parallel()
	tween.tween_property(sigil, "rotation:y", TAU * 0.65, Rules.MAGE_REAP_DELAY)
	tween.tween_property(sweep, "rotation:y", 2.5, Rules.MAGE_REAP_DELAY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(core, "position:y", point.y - at.y, Rules.MAGE_REAP_DELAY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(halo, "scale", Vector3.ONE * 0.12, Rules.MAGE_REAP_DELAY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(enemy.appearance_root, "scale", Vector3.ONE * 0.30, Rules.MAGE_REAP_DELAY).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		vfx.lightning(point + Vector3(0.0, 5.8, 0.8), point, color, 0.29)
		vfx.impact("arcane_bolt", point, 3.3)
		if is_instance_valid(enemy) and not enemy.defeated:
			enemy.executing = false
			enemy.take_damage(enemy.health)
		sigil.queue_free()
	)

func _reap_blade(parent: Node3D, color: Color) -> Node3D:
	var blade := Node3D.new()
	parent.add_child(blade)
	for edge in [false, true]:
		var mesh := ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for segment in 23:
			var progress := segment / 22.0
			var direction := Vector3.RIGHT.rotated(Vector3.UP, lerpf(-1.4, 1.4, progress))
			var outer := direction * (2.18 + sin(progress * PI) * 0.18)
			var thickness := sin(progress * PI) * (0.065 if edge else 0.68)
			mesh.surface_add_vertex(outer + Vector3.UP * (0.015 if edge else 0.0))
			mesh.surface_add_vertex(outer - direction * thickness + Vector3.UP * (0.015 if edge else 0.0))
		mesh.surface_end()
		var paint := Art.material(color.lightened(0.3) if edge else Color("2b1048"), true).duplicate() as StandardMaterial3D
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		Visual.place(blade, mesh, paint)
	return blade

func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.08, at.z)
