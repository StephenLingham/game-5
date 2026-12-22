extends Node3D

const Visual = preload("res://scripts/vfx/spell_visual.gd")
const ParticleShader = preload("res://scripts/vfx/spell_particle.gdshader")
const LightningShader = preload("res://scripts/vfx/spell_lightning.gdshader")

enum Shape { DIAMOND, STAR, PETAL, SHARD, SNOW, STREAK, RUNE, LEAF }

const PROFILES := {
	"zap": [Color("ffc043"), [Shape.STREAK, Shape.STAR, Shape.DIAMOND]],
	"lightning_bolt": [Color("ffe58b"), [Shape.STREAK, Shape.STAR, Shape.DIAMOND]],
	"fireball": [Color("ff7422"), [Shape.PETAL, Shape.STREAK, Shape.STAR], Color("494052")],
	"arcane_missile": [Color("f054c7"), [Shape.STAR, Shape.RUNE, Shape.DIAMOND]],
	"frost_bolt": [Color("279eea"), [Shape.SHARD, Shape.SNOW, Shape.STAR], Color("b4d8f2")],
	"spinning_orbs": [Color("ffc65b"), [Shape.DIAMOND, Shape.STAR, Shape.STREAK]],
	"arcane_bolt": [Color("a65aff"), [Shape.DIAMOND, Shape.RUNE, Shape.STAR], Color("9b70b9")],
	"fire_blast": [Color("ff682d"), [Shape.PETAL, Shape.STREAK, Shape.STAR], Color("675061")],
	"ice_shard": [Color("64c8ff"), [Shape.SHARD, Shape.SHARD, Shape.STAR]],
	"tornado": [Color("42a989"), [Shape.LEAF, Shape.STREAK, Shape.LEAF], Color("93ab98")],
	"arcane_field": [Color("c264ed"), [Shape.RUNE, Shape.DIAMOND, Shape.STAR]],
}

const CHARGE_TIME := 0.19
const ENERGY_LIMIT := 448
const MIST_LIMIT := 48
const TRAIL_LIMIT := 308

class Particle:
	var position: Vector3
	var velocity: Vector3
	var color: Color
	var shape: Shape
	var size: float
	var stretch: float
	var angle: float
	var spin: float
	var lifetime: float
	var age := 0.0

var rng := RandomNumberGenerator.new()
var energy: Array[Particle] = []
var mist: Array[Particle] = []
var energy_mesh: MultiMesh
var mist_mesh: MultiMesh
static var smoke: StandardMaterial3D

func _ready() -> void:
	rng.randomize()
	if smoke == null:
		smoke = StandardMaterial3D.new()
		smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke.vertex_color_use_as_albedo = true
		smoke.albedo_texture = _smoke_texture()
	mist_mesh = _particle_batch(MIST_LIMIT, smoke)
	energy_mesh = _particle_batch(ENERGY_LIMIT, Visual.paint(ParticleShader))
	set_process(false)

func trail(kind: String, at: Vector3, direction: Vector3, radius: float) -> void:
	if energy.size() >= TRAIL_LIMIT:
		return
	var profile: Array = PROFILES[kind]
	var color: Color = profile[0]
	var spread := _random_direction()
	var width := maxf(0.20, radius * 0.75)
	var velocity := spread * rng.randf_range(0.75, 2.1) - direction * rng.randf_range(0.65, 2.0)
	var size := rng.randf_range(0.15, 0.34) * (1.0 + width * 0.48)
	var shape: Shape = profile[1][rng.randi_range(0, 2)]
	var center := at + spread * width * rng.randf_range(0.25, 1.0)
	if kind == "tornado":
		center.y = at.y + rng.randf_range(-0.56, 1.24)
		velocity = Vector3(-spread.z, 0.8, spread.x) * 2.8
	if kind == "zap":
		velocity = direction * 2.2
		shape = Shape.STREAK
		size *= 1.23
	_emit(center, velocity, color, shape, size, 0.23, 2.6 if shape == Shape.STREAK else 1.45)
	if profile.size() == 3 and rng.randf() < 0.32:
		_emit_mist(at, -direction * 2.8 + Vector3.UP * 0.7, profile[2], width)

func charge(kind: String, focus: Node3D) -> void:
	var color: Color = PROFILES[kind][0]
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = focus.global_position
	var rings: Array[MeshInstance3D] = []
	var ring_count := 2 if kind == "frost_bolt" or kind == "ice_shard" else 3
	for index in ring_count:
		var ring := Visual.place(holder, Visual.quad, Visual.paint(Visual.SigilShader))
		ring.material_override.set_shader_parameter("style", 3)
		ring.material_override.set_shader_parameter("tint", color)
		rings.append(ring)
	var halo := Visual.glow(holder, 1.2, color, 0.35)
	var tween := holder.create_tween()
	tween.tween_method(func(progress: float) -> void:
		if not is_instance_valid(focus):
			holder.queue_free()
			return
		holder.global_position = focus.global_position
		holder.scale = Vector3.ONE * lerpf(1.32, 0.52, progress)
		var opacity := 0.98 * sin(PI * progress)
		halo.material_override.set_shader_parameter("strength", opacity * 0.48)
		for index in rings.size():
			var ring := rings[index]
			ring.rotation = Vector3(0.55 + index * 0.72, index * 1.6 + progress * 1.4, index * 0.8)
			ring.scale = Vector3(1.65, 1.06, 1.0)
			ring.material_override.set_shader_parameter("strength", opacity)
			ring.material_override.set_shader_parameter("age", progress * (0.8 + 0.35 * index) + index * 0.33)
	, 0.0, 1.0, CHARGE_TIME)
	tween.tween_callback(holder.queue_free)
	for index in 8:
		var axis := _random_direction()
		var distance := rng.randf_range(0.65, 1.27)
		var at := focus.global_position + axis * distance
		_emit(at, -axis * (distance / CHARGE_TIME) + Vector3.UP * 0.1,
			Color(color.lightened(0.25), 0.85), Shape.STREAK, 0.12, CHARGE_TIME, 3.1)

func release(kind: String, at: Vector3, direction: Vector3) -> void:
	var color: Color = PROFILES[kind][0]
	var count := 7 if kind == "zap" else 10
	for index in count:
		var spray := (direction * 1.2 + _random_direction() * 0.85).normalized()
		_emit(at + spray * 0.17, spray * rng.randf_range(2.5, 5.4), color,
			Shape.STAR if index % 3 == 0 else Shape.STREAK, rng.randf_range(0.12, 0.24), 0.20, 2.6)
	_flash(at, color, 1.55 if kind == "zap" else 2.1, 0.14)

func impact(kind: String, at: Vector3, radius: float = 0.0, piercing := false) -> void:
	var profile: Array = PROFILES[kind]
	var color: Color = profile[0]
	var footprint := radius if radius > 0.0 else 1.35
	var duration := 0.40
	var count := 16
	match kind:
		"zap", "spinning_orbs":
			footprint = 1.05
			duration = 0.24
			count = 10
		"fireball":
			duration = 0.49
			count = 30
		"fire_blast", "tornado":
			footprint = 0.92 if piercing else 1.55
			count = 8 if piercing else 18
		"ice_shard":
			footprint = 1.06
			duration = 0.30
			count = 12
	var crowded := energy.size() > TRAIL_LIMIT
	if crowded:
		count /= 2
	for index in count:
		var angle := (index + rng.randf_range(-0.5, 0.5)) * TAU / count
		var direction := Vector3(cos(angle), rng.randf_range(-0.16, 0.16), sin(angle))
		var at_edge := at + direction * minf(0.34, footprint * 0.17)
		at_edge.y = maxf(at_edge.y, 0.12)
		var speed := rng.randf_range(1.0, 4.5) * footprint / duration * 0.52
		var size := rng.randf_range(0.14, 0.39) + minf(footprint * 0.038, 0.15)
		var shape: Shape = profile[1][index % 3]
		_emit(at_edge, direction * speed, color, shape, size,
			duration * rng.randf_range(0.70, 1.1), 2.8 if shape == Shape.STREAK else 1.6)
	if not crowded:
		_flash(at, color, minf(footprint * 1.65 + 0.55, 3.9), minf(duration * 0.56, 0.22))
	match kind:
		"arcane_bolt", "arcane_missile":
			if not crowded:
				_wave(at, color, footprint, duration * 0.87)
				_wave(at + Vector3.UP * 0.04, color.lightened(0.28), footprint * 0.67, duration, 1, 0.72)
		"frost_bolt", "ice_shard":
			if not crowded:
				_wave(at, Color("48bbef"), footprint, duration, 2)
		"fireball":
			if not crowded:
				for index in 4:
					var drift := _random_direction()
					_emit_mist(at + drift * 0.34, drift * footprint + Vector3.UP * 0.72, profile[2], footprint * 0.24)
			_wave(Vector3(at.x, maxf(0.048, at.y - 0.52), at.z), color, footprint, duration * 0.73, 1, 0.82)
		"tornado":
			_wave(Vector3(at.x, maxf(0.05, at.y - 0.72), at.z), color.darkened(0.15), footprint, duration * 0.8)

func field_pulse(at: Vector3, radius: float) -> void:
	var color: Color = PROFILES.arcane_field[0]
	_wave(at + Vector3.UP * 0.024, color, radius, 0.37)
	for index in 12:
		var direction := Vector3.RIGHT.rotated(Vector3.UP, (index + rng.randf() * 0.48) * TAU / 12.0)
		var point := at + direction * radius * rng.randf_range(0.60, 0.94)
		var lift := Vector3.UP * rng.randf_range(1.5, 2.8)
		var drift := direction.cross(Vector3.UP) * rng.randf_range(0.7, 1.9)
		_emit(point, lift + drift, color.lightened(0.18), Shape.RUNE if index % 2 == 0 else Shape.DIAMOND,
			rng.randf_range(0.24, 0.40), 0.43)

func frost_nova(at: Vector3, radius: float) -> void:
	_wave(at, Color("7fddff"), radius, 0.80, 2)
	_wave(at + Vector3.UP * 0.07, Color("e2faff"), radius * 0.86, 0.66, 1, 0.8)
	for index in 40:
		var outward := Vector3.RIGHT.rotated(Vector3.UP, TAU * index / 40.0)
		_emit(at + outward * 1.6, outward * rng.randf_range(15.0, 46.0) + Vector3.UP * 2.4,
			Color("d1f4ff"), Shape.SHARD if index % 2 else Shape.SNOW, rng.randf_range(0.28, 0.70), 0.64, 2.1)

func lightning(start: Vector3, end: Vector3, color: Color, width := 0.13) -> void:
	_lightning_mesh([start], [end], color, width, 0.22)

func lightning_volley(points: Array[Vector3], color: Color) -> void:
	if points.is_empty():
		return
	var starts: Array[Vector3] = []
	for point in points:
		starts.append(point + Vector3(2.7, 9.0, -1.4))
		for spark in 7 if energy.size() < TRAIL_LIMIT else 3:
			var axis := _random_direction()
			_emit(point, (axis + Vector3.UP * 0.24) * rng.randf_range(4.0, 9.0), color,
				Shape.STREAK if spark % 3 else Shape.STAR, rng.randf_range(0.16, 0.28), 0.29, 2.8)
	_lightning_mesh(starts, points, color, 0.18, 0.26)

func thunderstorm(points: Array[Vector3], color: Color) -> void:
	var starts: Array[Vector3] = []
	for point in points:
		starts.append(point + Vector3(rng.randf_range(-3.0, 3.0), 13.0, rng.randf_range(-3.0, 3.0)))
	_lightning_mesh(starts, points, color, 0.22, 0.36)
	for index in mini(points.size(), 24):
		var point := points[index]
		for spark in 4:
			_emit(point, _random_direction() * rng.randf_range(3.0, 12.0), color, Shape.STREAK, 0.28, 0.30, 3.0)

func _lightning_mesh(starts: Array[Vector3], ends: Array[Vector3], color: Color, width: float, duration: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var view_axis := camera.global_basis.z if camera != null else Vector3.UP
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in ends.size():
		var start := starts[index]
		var end := ends[index]
		var amplitude := clampf(start.distance_to(end) * 0.15, 0.25, 1.5)
		var path: Array[Vector3] = [start]
		for step in range(1, 7):
			var progress := step / 7.0
			path.append(start.lerp(end, progress) + _random_direction() * amplitude * sin(progress * PI))
		path.append(end)
		var fork := path[5]
		_bolt_ribbon(mesh, path, width, view_axis)
		_bolt_ribbon(mesh, [fork, fork.lerp(end, 0.72) + _random_direction() * amplitude], width * 0.48, view_axis)
	mesh.surface_end()
	var paint := Visual.paint(LightningShader)
	paint.set_shader_parameter("tint", color)
	var bolt := Visual.place(self, mesh, paint)
	# The endpoints are already in world coordinates.
	bolt.global_position = Vector3.ZERO
	var tween := bolt.create_tween()
	tween.tween_method(func(strength: float) -> void:
		paint.set_shader_parameter("strength", strength)
	, 1.0, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(bolt.queue_free)

func _bolt_ribbon(mesh: ImmediateMesh, path: Array[Vector3], width: float, view_axis: Vector3) -> void:
	var previous_offset := Vector3.ZERO
	for index in path.size():
		var point := path[index]
		var incoming := (point - path[maxi(index - 1, 0)]).normalized()
		var outgoing := (path[mini(index + 1, path.size() - 1)] - point).normalized()
		var across := (incoming + outgoing).cross(view_axis).normalized()
		if across.is_zero_approx():
			across = previous_offset.normalized() if index > 0 else Vector3.RIGHT
		var offset := across * width * 1.35
		if index > 0:
			var last := path[index - 1]
			var vertices := [last - previous_offset, point - offset, point + offset,
				last - previous_offset, point + offset, last + previous_offset]
			for corner in vertices.size():
				mesh.surface_set_uv(Vector2(1.0 if corner in [2, 4, 5] else 0.0, 0.0))
				mesh.surface_add_vertex(vertices[corner])
		previous_offset = offset

func _wave(at: Vector3, color: Color, radius: float, duration: float, style := 1, strength := 1.0) -> void:
	var material := Visual.paint(Visual.SigilShader)
	material.set_shader_parameter("style", style)
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("strength", strength)
	var ring := Visual.place(self, Visual.wave_ring() if style == 1 else Visual.quad, material)
	ring.global_position = at
	ring.rotation.x = -PI * 0.5
	var tween := ring.create_tween()
	tween.tween_method(func(progress: float) -> void:
		var width := radius * 2.0 * lerpf(0.22, 1.0, 1.0 - (1.0 - progress) ** 2.5)
		ring.scale = Vector3(width, width, 1.0)
		material.set_shader_parameter("age", progress)
		material.set_shader_parameter("strength", strength * (1.0 - progress) ** 1.3)
	, 0.0, 1.0, duration)
	ring.scale = Vector3(radius * 0.44, radius * 0.44, 1.0)
	tween.tween_callback(ring.queue_free)

func _flash(at: Vector3, color: Color, diameter: float, duration: float) -> void:
	var halo := Visual.glow(self, diameter, color, 1.0)
	halo.global_position = at
	var tween := halo.create_tween().set_parallel()
	tween.tween_property(halo, "scale", Vector3(diameter * 1.25, diameter * 1.25, 1.0), duration)
	tween.tween_property(halo.material_override, "shader_parameter/strength", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(halo.queue_free)

func _emit(at: Vector3, velocity: Vector3, color: Color, shape: Shape, size: float, lifetime: float, stretch := 1.0) -> void:
	if energy.size() >= ENERGY_LIMIT:
		return
	energy.append(_particle(at, velocity, color, shape, size, lifetime, stretch))
	set_process(true)

func _emit_mist(at: Vector3, velocity: Vector3, color: Color, radius: float) -> void:
	if mist.size() >= MIST_LIMIT:
		return
	var width := maxf(0.32, radius * rng.randf_range(1.05, 1.65))
	mist.append(_particle(at, velocity, Color(color, 0.31), Shape.DIAMOND, width, 0.49, 1.0))
	set_process(true)

func _particle(at: Vector3, velocity: Vector3, color: Color, shape: Shape, size: float, lifetime: float, stretch: float) -> Particle:
	var particle := Particle.new()
	particle.position = to_local(at)
	particle.velocity = velocity
	particle.color = color
	particle.shape = shape
	particle.size = size
	particle.stretch = stretch
	particle.angle = rng.randf_range(0.0, TAU)
	particle.spin = rng.randf_range(-9.0, 9.0)
	particle.lifetime = lifetime
	return particle

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var view := global_basis.inverse() * camera.global_basis
	_render_batch(energy, energy_mesh, view, delta, false)
	_render_batch(mist, mist_mesh, view, delta, true)
	if energy.is_empty() and mist.is_empty():
		set_process(false)

func _render_batch(batch: Array[Particle], mesh: MultiMesh, view: Basis, delta: float, is_mist: bool) -> void:
	var index := 0
	var drag := exp(-delta * (1.6 if is_mist else 4.0))
	while index < batch.size():
		var piece := batch[index]
		piece.age += delta
		if piece.age >= piece.lifetime:
			batch[index] = batch.back()
			batch.pop_back()
			continue
		var life := piece.age / piece.lifetime
		piece.position += piece.velocity * delta
		piece.velocity *= drag
		var angle := piece.angle + piece.spin * piece.age
		if piece.shape == Shape.STREAK:
			angle = atan2(piece.velocity.dot(view.y), piece.velocity.dot(view.x))
		var size := piece.size * (lerpf(0.55, 1.9, life) if is_mist else lerpf(1.0, 0.20, life))
		var basis := view * Basis(Vector3.BACK, angle) * Basis.from_scale(Vector3(size * piece.stretch, size, 1.0))
		var alpha := piece.color.a * (sin(PI * life) if is_mist else (1.0 - life) ** 1.28)
		mesh.set_instance_transform(index, Transform3D(basis, piece.position))
		mesh.set_instance_color(index, Color(piece.color, alpha))
		if not is_mist:
			mesh.set_instance_custom_data(index, Color(float(piece.shape) / 8.0, 0.0, 0.0, 1.0))
		index += 1
	mesh.visible_instance_count = index

func _particle_batch(limit: int, material: Material) -> MultiMesh:
	var buffer := MultiMesh.new()
	buffer.transform_format = MultiMesh.TRANSFORM_3D
	buffer.use_colors = true
	buffer.use_custom_data = material is ShaderMaterial
	buffer.mesh = Visual.quad
	buffer.instance_count = limit
	buffer.visible_instance_count = 0
	# One batch covers the whole visit, including trails left behind moving projectiles.
	buffer.custom_aabb = AABB(Vector3.ONE * -512.0, Vector3.ONE * 1024.0)
	var display := MultiMeshInstance3D.new()
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.material_override = material
	display.multimesh = buffer
	add_child(display)
	return buffer

static func _smoke_texture() -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 48
	texture.height = 48
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.72, 1.0])
	texture.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.78), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
	return texture

func _random_direction() -> Vector3:
	var axis := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	return axis.normalized()
