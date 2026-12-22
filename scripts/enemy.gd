extends CharacterBody3D

const EnemyConsts = preload("res://scripts/consts.gd")
const MageArt = preload("res://scripts/mage_art.gd")
const DAMAGE_NUMBER_OFFSETS := [0.0, -0.48, 0.48]
const FROST_SLOW_COLOR := Color("54c7ff")

signal died(enemy: Node, position: Vector3, attack_id: int, damage_amount: float)
signal damage_dealt(actual_damage: float, hit_damage: float, weapon_id: String)

var target: Node3D
var health := 300.0
var max_health := 300.0
var move_speed := EnemyConsts.ENEMY_SPEED
var touch_cooldown := 0.0
var contact_damage := EnemyConsts.ENEMY_CONTACT_DAMAGE
var visual: Node3D
var appearance_root: Node3D
var health_bar_root: Node3D
var emerging := false
var emergence_time := 0.0
var flash_timer := 0.0
var health_bar_fill: MeshInstance3D
var health_bar_material: StandardMaterial3D
var health_bar_text: Label3D
var freeze_timer := 0.0
var slow_timer := 0.0
var slow_fraction := 0.0
var campaign_style := false
var campaign_runner := false
var defeated := false
var executing := false
var vortex_hold_timer := 0.0
var vortex_hold_point := Vector3.ZERO
var vortex_source: Node3D
var vortex_orbit_angle := 0.0
var vortex_orbit_radius := 1.0
var vortex_orbit_speed := 0.0
var vortex_orbit_height := 1.5
var vortex_spin := Vector3.ZERO
var enemy_type := 0
var ice_shell: MeshInstance3D
var body_material: StandardMaterial3D
var body_color := Color("ff2020")
var damage_number_index := 0

func setup(player: Node3D, type_index := 0, fixed_health := 100.0, color := Color("ff2020")) -> void:
	target = player
	enemy_type = type_index
	max_health = fixed_health
	health = max_health
	move_speed = EnemyConsts.ENEMY_SPEED
	scale = Vector3.ONE * (1.0 + float(type_index) * 0.035)
	body_color = color
	_update_body_color()
	_update_health_bar()

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2
	_build_cube()
	_update_body_color()

func _build_cube() -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.35, 1.35, 1.35)
	collision.shape = box
	collision.position.y = 0.68
	add_child(collision)
	appearance_root = Node3D.new()
	add_child(appearance_root)
	visual = Node3D.new()
	visual.position.y = 0.68
	appearance_root.add_child(visual)
	if campaign_style:
		_build_familiar()
		_build_health_bar()
		_build_ice_shell()
		return
	var body := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3(1.35, 1.35, 1.35)
	body.mesh = cube
	body_material = _mat(body_color)
	body_material.emission_enabled = true
	body_material.emission_energy_multiplier = 0.35
	body.material_override = body_material
	visual.add_child(body)
	for x in [-0.32, 0.32]:
		var eye := MeshInstance3D.new()
		var eye_mesh := BoxMesh.new()
		eye_mesh.size = Vector3(0.23, 0.28, 0.12)
		eye.mesh = eye_mesh
		eye.position = Vector3(x, 0.18, -0.70)
		eye.material_override = _mat(Color.WHITE)
		visual.add_child(eye)
		var pupil := MeshInstance3D.new()
		var pupil_mesh := BoxMesh.new()
		pupil_mesh.size = Vector3(0.09, 0.13, 0.04)
		pupil.mesh = pupil_mesh
		pupil.position = Vector3(0, 0, -0.08)
		pupil.material_override = _mat(Color("18202a"))
		eye.add_child(pupil)
	_build_health_bar()
	_build_ice_shell()

func _build_familiar() -> void:
	var shape_size := Vector3(1.38, 1.32, 1.32)
	if campaign_runner:
		shape_size = Vector3(1.12, 1.24, 1.32)
	var body := MageArt.ball(visual, Vector3.ZERO, shape_size, Color.WHITE)
	body_material = _mat(body_color)
	body_material.emission_enabled = true
	body_material.emission_energy_multiplier = 0.20
	body.material_override = body_material
	var belly_color := Color("fff0d2")
	MageArt.ball(visual, Vector3(0, -0.25, -0.46), Vector3(0.67, 0.47, 0.45), belly_color)
	for side in [-1, 1]:
		var ear := MageArt.gem(visual, Vector3(0.39 * side, 0.55, 0), Vector3(0.32, 0.69 if campaign_runner else 0.49, 0.32), Color("f3b9db"))
		ear.rotation.z = -0.40 * side
		MageArt.ball(visual, Vector3(0.24 * side, 0.13, -0.59), Vector3(0.32, 0.34, 0.18), Color("fff8ec"))
		MageArt.ball(visual, Vector3(0.22 * side, 0.12, -0.68), Vector3(0.16, 0.21, 0.08), Color("33304f"))
		MageArt.ball(visual, Vector3(0.34 * side, -0.12, -0.56), Vector3(0.23, 0.12, 0.09), Color("ffafbf"))
		MageArt.ball(visual, Vector3(0.43 * side, -0.48, -0.29), Vector3(0.45, 0.39, 0.48), belly_color)
	MageArt.gem(visual, Vector3(0, 0.43, -0.44), Vector3(0.24, 0.32, 0.18), Color("fff0ad"), true)
	if is_in_group("bosses"):
		MageArt.column(visual, Vector3(0, 0.72, 0), 0.35, 0.41, 0.16, Color("ffc86a"))
		for index in 5:
			var point := Vector3.FORWARD.rotated(Vector3.UP, index * TAU / 5.0) * 0.32
			MageArt.gem(visual, point + Vector3.UP * 0.88, Vector3(0.18, 0.48, 0.18), Color("ffe292"))
	for part: MeshInstance3D in visual.get_children():
		if part != body:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_health_bar() -> void:
	health_bar_root = Node3D.new()
	appearance_root.add_child(health_bar_root)
	var background := MeshInstance3D.new()
	var background_mesh := BoxMesh.new()
	background_mesh.size = Vector3(1.62, 0.22, 0.07)
	background.mesh = background_mesh
	background.position = Vector3(0, 1.66, -0.74)
	background.material_override = _mat(Color("17202a"))
	health_bar_root.add_child(background)

	health_bar_fill = MeshInstance3D.new()
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(1.46, 0.12, 0.08)
	health_bar_fill.mesh = fill_mesh
	health_bar_fill.position = Vector3(0, 1.66, -0.79)
	health_bar_material = _mat(Color("62e36b"))
	health_bar_material.emission_enabled = true
	health_bar_material.emission = Color("36b94b")
	health_bar_material.emission_energy_multiplier = 1.2
	health_bar_fill.material_override = health_bar_material
	health_bar_root.add_child(health_bar_fill)

	health_bar_text = Label3D.new()
	health_bar_text.position = Vector3(0, 1.66, -0.86)
	health_bar_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_bar_text.no_depth_test = true
	health_bar_text.font_size = 30
	health_bar_text.pixel_size = 0.0065
	health_bar_text.modulate = Color.WHITE
	health_bar_text.outline_modulate = Color("111820")
	health_bar_text.outline_size = 10
	health_bar_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_bar_root.add_child(health_bar_text)
	_update_health_bar()

func _update_health_bar() -> void:
	if not is_instance_valid(health_bar_fill):
		return
	var ratio := clampf(health / maxf(1.0, max_health), 0.0, 1.0)
	health_bar_fill.scale.x = ratio
	health_bar_fill.position.x = -0.73 * (1.0 - ratio)
	var bar_color := Color("62e36b")
	if ratio <= 0.25:
		bar_color = Color("ff4f45")
	elif ratio <= 0.55:
		bar_color = Color("ffd45c")
	health_bar_material.albedo_color = bar_color
	health_bar_material.emission = bar_color
	health_bar_text.text = "%d / %d" % [maxi(0, int(ceil(health))), int(round(max_health))]
	if campaign_style:
		health_bar_text.visible = is_in_group("bosses")
		health_bar_root.visible = not emerging and (health < max_health or is_in_group("bosses"))

func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	return mat

func begin_emergence(delay := 0.0) -> void:
	emerging = true
	emergence_time = -maxf(0.0, delay)
	appearance_root.position.y = -EnemyConsts.ENEMY_EMERGENCE_DEPTH
	health_bar_root.visible = false
	# Buried enemies reserve population slots but cannot block or hurt the player.
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	if is_instance_valid(target):
		var direction := target.global_position - global_position
		direction.y = 0.0
		if not direction.is_zero_approx():
			look_at(global_position + direction, Vector3.UP)

func _advance_emergence(delta: float) -> void:
	if not emerging:
		return
	emergence_time += delta
	var progress := clampf(emergence_time / EnemyConsts.ENEMY_EMERGENCE_DURATION, 0.0, 1.0)
	# Smooth acceleration and deceleration make the rise read as digging out.
	var eased := progress * progress * (3.0 - 2.0 * progress)
	appearance_root.position.y = lerpf(-EnemyConsts.ENEMY_EMERGENCE_DEPTH, 0.0, eased)
	if progress >= 1.0:
		emerging = false
		health_bar_root.visible = not campaign_style or health < max_health or is_in_group("bosses")
		collision_layer = 4
		collision_mask = 1 | 2

func _physics_process(delta: float) -> void:
	if executing or defeated or not is_instance_valid(target):
		return
	touch_cooldown = maxf(0.0, touch_cooldown - delta)
	freeze_timer = maxf(0.0, freeze_timer - delta)
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
		if slow_timer == 0.0:
			_update_body_color()
	ice_shell.visible = freeze_timer > 0.0
	var was_held := vortex_hold_timer > 0.0
	vortex_hold_timer = maxf(0.0, vortex_hold_timer - delta)
	if was_held and vortex_hold_timer <= 0.0:
		visual.rotation = Vector3.ZERO
		vortex_source = null
	flash_timer = maxf(0.0, flash_timer - delta)
	visual.scale = Vector3.ONE * (1.08 if flash_timer > 0.0 else 1.0)
	if emerging:
		_advance_emergence(delta)
		velocity = Vector3.ZERO
		return
	if vortex_hold_timer > 0.0:
		velocity = Vector3.ZERO
		return
	if freeze_timer > 0.0:
		if campaign_style:
			velocity = Vector3.ZERO
			return
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= 22.0 * delta
		move_and_slide()
		return
	var offset := target.global_position - global_position
	offset.y = 0
	var contact_radius := 0.7 + 0.675 * scale.x
	if offset.length() > contact_radius:
		var direction := offset.normalized()
		var speed := move_speed * (1.0 - slow_fraction if slow_timer > 0.0 else 1.0)
		velocity.x = move_toward(velocity.x, direction.x * speed, 12.0 * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, 12.0 * delta)
		# Godot's forward axis is -Z, the same face the eyes are attached to.
		look_at(global_position + direction, Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
		if absf(target.global_position.y - global_position.y) < 1.8 * scale.y and touch_cooldown <= 0.0 and target.has_method("take_damage") and not (target.has_method("is_contact_invulnerable") and target.is_contact_invulnerable()):
			target.take_damage(contact_damage)
			touch_cooldown = EnemyConsts.ENEMY_CONTACT_COOLDOWN
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	move_and_slide()

func take_damage(amount: float, is_crit := false, attack_id := -1, arena_ultimate := false, weapon_id := "") -> void:
	if defeated or (executing and not arena_ultimate) or amount <= 0.0:
		return
	# Count health removed, excluding overkill, for every damage source.
	damage_dealt.emit(minf(amount, maxf(0.0, health)), amount, weapon_id)
	health = maxf(0.0, health - amount) if executing else health - amount
	_update_health_bar()
	if campaign_style:
		_show_damage_number(amount, is_crit)
	flash_timer = 0.09
	if is_crit:
		visual.scale = Vector3.ONE * 1.18
	if health <= 0.0 and not executing:
		defeat(attack_id, amount)

func _show_damage_number(amount: float, critical: bool) -> void:
	var text := Label3D.new()
	text.text = ("CRIT %d" if critical else "%d") % roundi(amount)
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.modulate = Color("ffe398") if critical else Color("fff8ec")
	text.outline_modulate = Color("382b4a")
	text.font_size = 36 if critical else 30
	text.outline_size = 7
	text.pixel_size = 0.012
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera != null else Vector3.RIGHT
	var offset := right * float(DAMAGE_NUMBER_OFFSETS[damage_number_index])
	damage_number_index = (damage_number_index + 1) % DAMAGE_NUMBER_OFFSETS.size()
	var height := 2.60 if is_in_group("bosses") else 2.04
	text.position = position + Vector3.UP * (height * scale.y) + offset
	# Keep the number visible after a lethal hit removes the enemy.
	get_parent().add_child(text)
	var rise := text.create_tween().set_parallel()
	rise.tween_property(text, "position", text.position + Vector3.UP * 0.9 + offset * 0.5, 0.49).set_ease(Tween.EASE_OUT)
	rise.tween_property(text, "modulate:a", 0.0, 0.27).set_delay(0.22)
	rise.tween_property(text, "outline_modulate:a", 0.0, 0.27).set_delay(0.22)
	rise.chain().tween_callback(text.queue_free)

func defeat(attack_id := -1, damage_amount := 0.0) -> void:
	if defeated:
		return
	# Star contact and mega fireballs bypass take_damage; count their kills too.
	if health > 0.0:
		damage_dealt.emit(health, maxf(health, damage_amount), "")
	health = 0.0
	defeated = true
	died.emit(self, global_position + Vector3.UP * 0.5, attack_id, damage_amount)
	queue_free()

func apply_knockback(origin: Vector3, force: float) -> void:
	if emerging or executing or (campaign_style and freeze_timer > 0.0):
		return
	var direction := global_position - origin
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		direction = Vector3.FORWARD
	velocity += direction.normalized() * force
	velocity.y = maxf(velocity.y, force * 0.22)

func apply_directional_knockback(direction: Vector3, force: float) -> void:
	if emerging:
		return
	velocity.x = direction.x * force
	velocity.z = direction.z * force

func freeze(duration: float) -> void:
	freeze_timer = maxf(freeze_timer, duration)
	ice_shell.visible = freeze_timer > 0.0

func slow(fraction: float, duration: float) -> void:
	slow_fraction = maxf(slow_fraction if slow_timer > 0.0 else 0.0, fraction)
	slow_timer = maxf(slow_timer, duration)
	_update_body_color()

func _update_body_color() -> void:
	if not is_instance_valid(body_material):
		return
	var color := body_color
	if slow_timer > 0.0 and slow_fraction > 0.0:
		color = body_color.lerp(FROST_SLOW_COLOR, 0.85)
	body_material.albedo_color = color
	body_material.emission = color

func pull_toward(point: Vector3, force: float, delta: float, source: Node3D = null) -> void:
	if defeated or emerging or executing or (campaign_style and freeze_timer > 0.0):
		return
	var body_center := global_position + Vector3.UP * 0.68 * scale.y
	var offset := point - body_center
	var distance := offset.length()
	var capture_radius := EnemyConsts.VORTEX_ORBIT_RADIUS_MAX + 0.1
	if vortex_hold_timer > 0.0 or distance <= capture_radius:
		if vortex_hold_timer <= 0.0 or vortex_source != source:
			vortex_source = source
			vortex_orbit_angle = atan2(body_center.z - point.z, body_center.x - point.x)
			vortex_orbit_radius = randf_range(EnemyConsts.VORTEX_ORBIT_RADIUS_MIN, EnemyConsts.VORTEX_ORBIT_RADIUS_MAX)
			vortex_orbit_speed = randf_range(EnemyConsts.VORTEX_ORBIT_SPEED_MIN, EnemyConsts.VORTEX_ORBIT_SPEED_MAX) * (-1.0 if randf() < 0.5 else 1.0)
			vortex_orbit_height = randf_range(-0.25, 0.25)
			vortex_spin = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		vortex_hold_point = point
		vortex_hold_timer = 0.16
		vortex_orbit_angle += vortex_orbit_speed * delta
		global_position = point + Vector3(cos(vortex_orbit_angle) * vortex_orbit_radius, vortex_orbit_height, sin(vortex_orbit_angle) * vortex_orbit_radius)
		global_position.y = maxf(0.05, global_position.y - 0.68 * scale.y)
		visual.rotation += vortex_spin * delta
		velocity = Vector3.ZERO
		return
	var pull_speed := clampf(distance * 1.8, 12.0, force)
	# Step inside the capture boundary so floating-point rounding cannot leave
	# an enemy stalled just outside the orbit.
	var step := minf(pull_speed * delta, distance - EnemyConsts.VORTEX_ORBIT_RADIUS_MAX)
	global_position += offset.normalized() * step
	global_position.y = maxf(0.05, global_position.y)
	velocity = offset.normalized() * pull_speed

func release_vortex(source: Node3D) -> void:
	if vortex_source != source:
		return
	vortex_source = null
	vortex_hold_timer = 0.0
	visual.rotation = Vector3.ZERO
	velocity = Vector3.ZERO

func take_explosion_damage(amount: float, attack_id: int) -> void:
	if not defeated and amount >= health:
		_spawn_explosion_death_particles()
	take_damage(amount, false, attack_id)

func _spawn_explosion_death_particles() -> void:
	# Detached smoke survives the enemy, then frees itself when it fades away.
	var smoke := CPUParticles3D.new()
	smoke.add_to_group("explosion_death_effects")
	smoke.position = global_position + Vector3.UP * 0.68 * scale.y
	smoke.amount = EnemyConsts.EXPLOSION_DEATH_PARTICLES
	smoke.lifetime = 2.2
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.45 * scale.x
	smoke.direction = Vector3.UP
	smoke.spread = 25.0
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.4
	smoke.gravity = Vector3(0, 0.3, 0)
	smoke.scale_amount_min = 0.55
	smoke.scale_amount_max = 1.0
	var expansion := Curve.new()
	expansion.add_point(Vector2(0.0, 0.4))
	expansion.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_curve = expansion
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.5, 1.0])
	fade.colors = PackedColorArray([Color(0.32, 0.33, 0.36, 0), Color(0.32, 0.33, 0.36, 0.55), Color(0.5, 0.51, 0.54, 0.3), Color(0.65, 0.66, 0.68, 0)])
	smoke.color_ramp = fade
	# A soft radial texture removes hard particle edges.
	var softness := Gradient.new()
	softness.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	softness.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.gradient = softness
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.6, 1.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	smoke.mesh = mesh
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(smoke)
	smoke.finished.connect(smoke.queue_free)
	smoke.restart()

func _build_ice_shell() -> void:
	ice_shell = MeshInstance3D.new()
	ice_shell.name = "FrozenIce"
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 1.6
	ice_shell.mesh = box
	ice_shell.position.y = 0.68
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.25, 0.8, 1.0, 0.45)
	mat.emission_enabled = true
	mat.emission = Color("5bcfff")
	mat.emission_energy_multiplier = 1.2
	ice_shell.material_override = mat
	ice_shell.visible = false
	appearance_root.add_child(ice_shell)
