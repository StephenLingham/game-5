extends Node3D

const Art = preload("res://scripts/mage_art.gd")
const GlowShader = preload("res://scripts/vfx/spell_glow.gdshader")
const SigilShader = preload("res://scripts/vfx/spell_sigil.gdshader")
const WindShader = preload("res://scripts/vfx/spell_wind.gdshader")
const OrbShader = preload("res://scripts/vfx/spell_orb_core.gdshader")
const MoteShader = preload("res://scripts/vfx/spell_motes.gdshader")
const NebulaShader = preload("res://scripts/vfx/spell_vortex.gdshader")

const FIRE_MOTES := 24
const VORTEX_MOTES := 18

static var quad := QuadMesh.new()
static var annulus: ArrayMesh
static var facets: ArrayMesh
static var funnel: ArrayMesh
static var sphere: SphereMesh
static var ice_paint: StandardMaterial3D
static var hex_ring: TorusMesh
static var nebula_core: StandardMaterial3D
static var fire_motes: ArrayMesh
static var vortex_motes: ArrayMesh

var age := 0.0
var spinner: Node3D
var spin := Vector3.ZERO
var surface: ShaderMaterial
var mote_surface: ShaderMaterial
var phase := 0.0

func build(kind: String, color: Color, radius: float) -> void:
	match kind:
		"fireball":
			_fireball()
		"fire_blast":
			_fire(radius)
		"frost_bolt", "ice_shard":
			_crystal(kind == "ice_shard")
		"arcane_bolt", "arcane_missile":
			_arcane(color, kind == "arcane_missile")
		"tornado":
			surface = paint(WindShader)
			place(self, _wind_mesh(), surface).position.y = -radius - 0.08
			var wake := paint(SigilShader)
			wake.set_shader_parameter("style", 1)
			wake.set_shader_parameter("tint", Color("4ab497"))
			wake.set_shader_parameter("strength", 0.74)
			var footprint := place(self, wave_ring(), wake)
			footprint.position.y = -radius - 0.068
			footprint.rotation.x = -PI * 0.5
			footprint.scale = Vector3(1.96, 1.96, 1.0)
		"spinning_orbs":
			_orb()
		"arcane_field":
			surface = paint(SigilShader)
			surface.set_shader_parameter("tint", Color("af48da"))
			var field := place(self, quad, surface)
			field.rotation.x = -PI * 0.5
			field.scale = Vector3(radius * 2.02, radius * 2.02, 1.0)

func _process(delta: float) -> void:
	age += delta
	if surface != null:
		surface.set_shader_parameter("age", age + phase)
	if mote_surface != null:
		mote_surface.set_shader_parameter("age", age)
	if spinner != null:
		spinner.rotation += spin * delta

func _fireball() -> void:
	if fire_motes == null:
		fire_motes = _mote_mesh(FIRE_MOTES)
	_add_motes(fire_motes, false)

func _fire(radius: float) -> void:
	surface = paint(OrbShader)
	var core := place(self, _sphere(), surface)
	core.scale = Vector3(radius * 1.74, radius * 1.74, radius * 2.12)
	core.rotation.x = PI * 0.5
	glow(self, radius * 5.4, Color("ff6c14"), 0.63)

func _crystal(shard: bool) -> void:
	spinner = _pivot()
	spin.z = 7.9 if shard else 5.4
	if ice_paint == null:
		ice_paint = StandardMaterial3D.new()
		ice_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ice_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		ice_paint.vertex_color_use_as_albedo = true
	var core := place(spinner, _ice_mesh(), ice_paint)
	core.scale = Vector3(0.64, 0.64, 1.44) if shard else Vector3.ONE
	glow(self, 1.55 if shard else 1.75, Color("35c8ff"), 0.43)

func _arcane(color: Color, missile: bool) -> void:
	spinner = _pivot()
	spin.z = -6.0 if missile else 4.7
	var width := 0.57 if missile else 0.64
	surface = paint(OrbShader)
	surface.set_shader_parameter("arcane", true)
	surface.set_shader_parameter("tint", Color("d942ab") if missile else Color("9946f5"))
	place(self, _sphere(), surface).scale = Vector3(width, width, width * 1.17)
	if hex_ring == null:
		hex_ring = _ring_mesh(6, 0.43, 0.032)
	var cage := place(spinner, hex_ring, Art.material(color.lightened(0.44), true))
	cage.rotation.x = PI * 0.5
	cage.rotation.y = 0.32 if missile else 0.04
	if missile:
		for index in 3:
			var bearing := Vector3.RIGHT.rotated(Vector3.BACK, TAU * index / 3.0)
			Art.gem(spinner, bearing * 0.45 + Vector3.BACK * 0.17, Vector3(0.13, 0.17, 0.26), Color("fff0fc"), true)
	glow(self, 2.04, Color("f252dc") if missile else Color("9445ff"), 0.79)

func _orb() -> void:
	if nebula_core == null:
		nebula_core = Art.material(Color("090515"), true)
	if vortex_motes == null:
		vortex_motes = _mote_mesh(VORTEX_MOTES)
	phase = fposmod(float(get_instance_id() % 97) * 0.137, TAU)
	place(self, _sphere(), nebula_core).scale = Vector3.ONE * 0.765
	surface = paint(NebulaShader)
	surface.set_shader_parameter("age", phase)
	place(self, quad, surface).scale = Vector3(2.65, 2.65, 1.0)
	_add_motes(vortex_motes, true)

func _add_motes(mesh: ArrayMesh, inward: bool) -> void:
	mote_surface = paint(MoteShader)
	mote_surface.set_shader_parameter("inward", inward)
	mote_surface.set_shader_parameter("phase", phase if inward else float(get_instance_id() % 97) * 0.023)
	var layer := place(self, mesh, mote_surface)
	var bounds := 1.42 if inward else 0.78
	layer.custom_aabb = AABB(Vector3.ONE * -bounds, Vector3.ONE * bounds * 2.0)

static func _mote_mesh(count: int) -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each quad carries a seed and index. The vertex shader animates the entire cloud.
	var corners := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	for index in count:
		var seed := fposmod((index + 0.5) * 0.618034, 1.0)
		for corner: Vector2 in corners:
			builder.set_uv(corner)
			builder.set_uv2(Vector2(seed, index))
			builder.add_vertex(Vector3(corner.x - 0.5, 0.5 - corner.y, 0.0))
	return builder.commit()

func _pivot() -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	return pivot

static func glow(parent: Node3D, diameter: float, color: Color, strength: float) -> MeshInstance3D:
	var material := paint(GlowShader)
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("strength", strength)
	var halo := place(parent, quad, material)
	halo.scale = Vector3(diameter, diameter, 1.0)
	return halo

static func paint(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

static func wave_ring() -> ArrayMesh:
	if annulus != null:
		return annulus
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in 48:
		var left := Vector2.RIGHT.rotated(TAU * segment / 48.0)
		var right := Vector2.RIGHT.rotated(TAU * (segment + 1) / 48.0)
		var inner_left := left * 0.38
		var inner_right := right * 0.38
		var outer_left := left * 0.5
		var outer_right := right * 0.5
		for point: Vector2 in [inner_left, outer_left, outer_right, inner_left, outer_right, inner_right]:
			mesh.set_uv(Vector2(point.x + 0.5, 0.5 - point.y))
			mesh.add_vertex(Vector3(point.x, point.y, 0.0))
	annulus = mesh.commit()
	return annulus

static func place(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

static func _sphere() -> SphereMesh:
	if sphere == null:
		sphere = SphereMesh.new()
		sphere.radial_segments = 16
		sphere.rings = 8
	return sphere

static func _ring_mesh(segments: int, radius: float, width: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - width
	mesh.outer_radius = radius + width
	mesh.rings = segments
	mesh.ring_segments = 5
	return mesh

static func _ice_mesh() -> ArrayMesh:
	if facets != null:
		return facets
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := [Color("65c5f3"), Color("d9fcff"), Color("2e95d6"),
		Color("89e3ff"), Color("f1ffff"), Color("3588c7")]
	for index in 6:
		var left := Vector3(0.265, 0, -0.08).rotated(Vector3.BACK, index * TAU / 6.0)
		var right := Vector3(0.265, 0, -0.08).rotated(Vector3.BACK, (index + 1) * TAU / 6.0)
		for point: Vector3 in [left, right, Vector3.FORWARD * 0.67]:
			mesh.set_color(colors[index])
			mesh.add_vertex(point)
		for point: Vector3 in [right, left, Vector3.BACK * 0.47]:
			mesh.set_color(colors[(index + 2) % 6])
			mesh.add_vertex(point)
	facets = mesh.commit()
	return facets

static func _wind_mesh() -> ArrayMesh:
	if funnel != null:
		return funnel
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	for row in 6:
		for column in 24:
			for corner: Vector2 in corners:
				var u := (column + corner.x) / 24.0
				var height := (row + corner.y) / 6.0
				var width := 0.28 + 1.05 * pow(height, 1.34)
				var bend := sin(height * PI * 0.8) * 0.22
				mesh.set_uv(Vector2(u, 1.0 - height))
				mesh.add_vertex(Vector3(cos(u * TAU) * width + bend, height * 2.62, sin(u * TAU) * width))
	funnel = mesh.commit()
	return funnel
