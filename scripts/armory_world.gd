extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Art = preload("res://scripts/mage_art.gd")
const Radial = preload("res://scripts/radial_layout.gd")
const MageHall = preload("res://scripts/mage_hall.gd")
const GATE_HALF_WIDTH := 3.1
const GATE_HEIGHT := 4.3
const GATE_DIRECTIONS := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
const AVENUE_HALF := 17.0
const AVENUE_END := -85.0
const ARENA_ENTRIES := [
	Vector3(-AVENUE_HALF, 0, -40), Vector3(AVENUE_HALF, 0, -40),
	Vector3(-AVENUE_HALF, 0, -70), Vector3(AVENUE_HALF, 0, -70),
]
const PAD_POSITIONS := [
	Vector3(-5.4, 0, 5.2), Vector3(5.4, 0, 5.2), Vector3(10.8, 0, 5.2), Vector3(-5.4, 0, 0), Vector3(10.8, 0, 0),
	Vector3(-10.8, 0, -5.2), Vector3(10.8, 0, -5.2), Vector3(-10.8, 0, 0), Vector3(-5.4, 0, -5.2), Vector3(5.4, 0, -5.2),
]
const PAD_STONE := Color("5e4d89")
const SHOP_PORTAL := Vector3(0.0, 0.0, 12.3)
const HALL_PORTAL := Vector3(-6.8, 0.0, 12.3)
const PORTAL_RADIUS := 1.45

var locked_gates: Dictionary = {}
var pad_counts: Array[Label3D] = []
var pad_states: Array[Label3D] = []
var pad_rims: Array[MeshInstance3D] = []
var pad_gems: Array[MeshInstance3D] = []
var material_cache: Dictionary = {}
var mage_hall: MageHall

func build_grounds(open_arenas: int) -> void:
	_light_scene(Color("aaa4ee"), Color("ffe8cf"))
	_build_armory()
	_build_avenue()
	for index in Rules.ARENAS.size():
		_build_arena(index, index >= open_arenas)
	_build_layout_lab()
	mage_hall = MageHall.new()
	add_child(mage_hall)
	_add_portal(HALL_PORTAL, "MAGE HALL")
	_add_portal(MageHall.EXIT, "SPELL SHOP & ARENAS")

static func arena_center(index: int) -> Vector3:
	var entry: Vector3 = ARENA_ENTRIES[index]
	return entry + Vector3(signf(entry.x) * Rules.CAMPAIGN_ARENA_HALF, 0, 20.0 if index < 2 else -20.0)

func arena_at(at: Vector3) -> int:
	for index in ARENA_ENTRIES.size():
		var offset := at - arena_center(index)
		if maxf(absf(offset.x), absf(offset.z)) < Rules.CAMPAIGN_ARENA_HALF:
			return index
	var sector := Radial.sector_at(at)
	return ARENA_ENTRIES.size() + sector if sector >= 0 else -1

func is_lab_room(room: int) -> bool:
	return room >= ARENA_ENTRIES.size()

func room_stage(room: int) -> int:
	@warning_ignore("integer_division")
	return (room - ARENA_ENTRIES.size()) / 2 if is_lab_room(room) else room

func room_center(room: int) -> Vector3:
	return Radial.sector_center(room - ARENA_ENTRIES.size()) if is_lab_room(room) else arena_center(room)

func has_spawn_clearance(room: int, at: Vector3, margin: float) -> bool:
	if is_lab_room(room):
		return Radial.has_spawn_clearance(room - ARENA_ENTRIES.size(), at, margin)
	var offset := at - arena_center(room)
	return maxf(absf(offset.x), absf(offset.z)) < Rules.CAMPAIGN_ARENA_HALF - margin

func lab_spawn_fallback(room: int, at: Vector3) -> Vector3:
	var middle := room_center(room)
	var outward := (middle - Radial.CENTER).normalized()
	var side := -1.0 if (at - middle).dot(outward) > 0.0 else 1.0
	return middle + outward * 14.0 * side + Vector3.UP * 0.06

func in_layout_lab(at: Vector3) -> bool:
	return Radial.contains_hub(at)

func portal_destination(at: Vector3) -> Vector3:
	if at.y > 1.0:
		return Vector3.INF
	var flat := Vector3(at.x, 0.0, at.z)
	if flat.distance_squared_to(HALL_PORTAL) <= PORTAL_RADIUS * PORTAL_RADIUS:
		return MageHall.SPAWN
	if flat.distance_squared_to(MageHall.EXIT) <= PORTAL_RADIUS * PORTAL_RADIUS:
		return HALL_PORTAL + Vector3(0, 0.04, -3.3)
	if flat.distance_squared_to(SHOP_PORTAL) <= PORTAL_RADIUS * PORTAL_RADIUS:
		return Radial.CENTER + Vector3(0.0, 0.04, 5.0)
	if flat.distance_squared_to(Radial.CENTER) <= PORTAL_RADIUS * PORTAL_RADIUS:
		return Vector3(0.0, 0.04, 8.15)
	return Vector3.INF

func _build_layout_lab() -> void:
	var layout := Radial.new()
	layout.name = "LayoutLab"
	add_child(layout)
	layout.build(GATE_HALF_WIDTH)
	for sector in Radial.DOOR_COUNT:
		var stage: Dictionary = Rules.ARENAS[room_stage(ARENA_ENTRIES.size() + sector)]
		_add_arch(Radial.door_center(sector, GATE_HALF_WIDTH), sector * Radial.SECTOR_ANGLE, "", "", stage.accent)
	_add_portal(SHOP_PORTAL, "LAYOUT LAB")
	_add_portal(Radial.CENTER, "SPELL SHOP")

func _add_portal(at: Vector3, title: String) -> void:
	var color := Color("dab4ff")
	Art.sigil(self, at + Vector3.UP * 0.075, PORTAL_RADIUS, color)
	Art.ring(self, at + Vector3.UP * 0.085, PORTAL_RADIUS * 0.71, 0.07, Color("fbdbff"))
	var label := _word(self, title, at + Vector3.UP * 1.24, color, 0.0081)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED

func _build_armory() -> void:
	var half := Rules.ARMORY_HALF
	_build_room(self, half, Color("d8cde4"), Color("f4dabc"), 0)
	_add_arch(Vector3.FORWARD * half, 0, "", "SPELL SHOP", Color("ffe093"))
	_tiled_floor(half, 4.8, Color("bfa5cf"), Color("a68db7"))
	_box(Vector3(4.5, 0.018, 28.0), Vector3(0, 0.036, -1.0), Color("8c67ad"))
	for edge in [-2.21, 2.21]:
		_live_box(Vector3(0.04, 0.019, 27.9), Vector3(edge, 0.047, -1.0), Color("f5cf9d"))
	Art.sigil(self, Vector3(0, 0.056, 8.15), 2.45, Color("ffe6b8"))
	for x in [-12.0, 12.0]:
		for z in [-12.0, 11.0]:
			_lantern(Vector3(x, 0, z), Color("825cb2"), Color("ffe09b"))
		for z in [-8.0, 7.4]:
			_banner(Vector3(x * 1.16, 2.06, z), Color("956bb9"), Color("ffd79b"), signf(x) * -PI * 0.5)
	for side in [-1, 1]:
		_shelf(Vector3(9 * side, 0, -12.4), side)
		_shelf(Vector3(5 * side, 0, -12.4), side)
	for index in PAD_POSITIONS.size():
		_build_pad(index)

func _build_avenue() -> void:
	var start := -Rules.ARMORY_HALF
	var middle := (AVENUE_END + start) * 0.5
	var depth := start - AVENUE_END
	_box(Vector3(AVENUE_HALF * 2.0, 0.8, depth), Vector3(0, -0.4, middle), Color("779786"), self, true)
	_box(Vector3(6.0, 0.024, depth), Vector3(0, 0.014, middle), Color("c8ab86"))
	for z in range(-17, int(AVENUE_END), -4):
		_box(Vector3(5.76, 0.020, 3.86), Vector3(0, 0.029, z), Color("e6d9be") if z % 8 == -1 else Color("d9c7a8"))
	for x in [-2.95, 2.95]:
		_box(Vector3(0.16, 0.026, depth), Vector3(x, 0.023, middle), Color("f4dfab"))
	for z in [-40.0, -70.0]:
		_box(Vector3(AVENUE_HALF * 2.0, 0.024, 4.75), Vector3(0, 0.039, z), Color("d4c2a4"))
		Art.sigil(self, Vector3(0, 0.061, z), 2.25, Color("fff1bf"))
		for side in [-1.0, 1.0]:
			_lantern(Vector3(side * 5.8, 0, z + 3.9), Color("63848a"), Color("c7fafa"))
			var index := (0 if z == -40.0 else 2) + (0 if side < 0.0 else 1)
			var stage: Dictionary = Rules.ARENAS[index]
			var branch := Vector3(side * (AVENUE_HALF + 3.3) * 0.5, 0.054, z)
			for trim in [-2.23, 2.23]:
				_box(Vector3(AVENUE_HALF - 3.3, 0.018, 0.12), branch + Vector3.BACK * trim, stage.sky.darkened(0.35))
	_build_wall_section(self, 0, AVENUE_HALF * 2.0, Color("f3dfb8"), Vector3(0, 0, AVENUE_END))
	for side in [-1.0, 1.0]:
		for z in [-28.0, -55.0, -80.0]:
			_avenue_planter(Vector3(side * 11.6, 0.0, z))
		_build_wall_section(self, side * 16.0, 2.0, Color("f4dabc"), Vector3(0, 0, start))
		var divider := Node3D.new()
		divider.position = Vector3(side * AVENUE_HALF, 0, -55.0)
		divider.rotation.y = PI * 0.5
		add_child(divider)
		_build_wall_section(divider, 0.0, 4.0, Color("f3dfb8"))

func _avenue_planter(at: Vector3) -> void:
	_box(Vector3(2.65, 0.56, 2.65), at + Vector3.UP * 0.28, Color("998288"), self, true)
	_box(Vector3(2.32, 0.06, 2.32), at + Vector3.UP * 0.55, Color("6b594e"))
	Art.column(self, at + Vector3.UP * 1.35, 0.23, 0.15, 1.80, Color("866555"), 8)
	Art.ball(self, at + Vector3.UP * 2.25, Vector3(2.8, 2.35, 2.55), Color("608f73"))
	Art.ball(self, at + Vector3(0.38, 3.10, -0.22), Vector3(1.68, 1.55, 1.57), Color("81ab72"))

func _build_arena(index: int, locked: bool) -> void:
	var stage: Dictionary = Rules.ARENAS[index]
	var half := Rules.CAMPAIGN_ARENA_HALF
	var room := Node3D.new()
	room.position = arena_center(index)
	add_child(room)
	var entry: Vector3 = ARENA_ENTRIES[index]
	var facing := -signf(entry.x)
	var wall_offset := (entry.z - room.position.z) * facing
	_build_room(room, half, stage.ground, stage.stone, 1 if facing > 0.0 else 3, wall_offset)
	_tiled_floor(half, 7.15, stage.ground.darkened(0.05), stage.ground.darkened(0.17), room)
	Art.sigil(room, Vector3.UP * 0.055, 7.1, Color(stage.stone.lightened(0.45), 0.75))
	Art.sigil(room, Vector3.UP * 0.057, 2.45, Color(stage.stone.lightened(0.45), 0.75))
	for direction in GATE_DIRECTIONS:
		var across: Vector3 = direction.cross(Vector3.UP)
		for offset in [-26.0, 0.0, 26.0]:
			var at: Vector3 = direction * (half - 1.2) + across * offset
			_lantern(room.position + at, stage.stone, stage.accent, 1.34)
			if absf(direction.z) > 0.0:
				_arena_landmark(index, room.position + at + direction * 2.75, stage)
		if absf(direction.z) > 0.0:
			_cloud(room.position + direction * 45.0 + across * 14.0 + Vector3.UP * 11.0, 2.1)
	var gate := _add_arch(entry, facing * PI * 0.5, "", "", stage.accent)
	if locked:
		_lock_gate(index, gate)

func _tiled_floor(half: float, step: float, first: Color, second: Color, parent: Node3D = self) -> void:
	var count := floori((half - step * 0.5) / step)
	for x in range(-count, count + 1):
		for z in range(-count, count + 1):
			var at := Vector3(x * step, 0.009, z * step)
			_box(Vector3(step - 0.08, 0.018, step - 0.08), at, first if (x + z) % 2 == 0 else second, parent)

func _lantern(at: Vector3, stone: Color, glow: Color, height_scale := 1.0) -> void:
	Art.column(self, at + Vector3.UP * 0.22, 0.86, 0.68, 0.44, stone.lightened(0.14), 8)
	Art.column(self, at + Vector3.UP * (1.43 * height_scale), 0.51, 0.45, 2.75 * height_scale, stone, 8)
	Art.column(self, at + Vector3.UP * (2.82 * height_scale), 0.55, 0.6, 0.20, Color("dbab71"), 8)
	var top := at + Vector3.UP * (2.82 * height_scale + 0.58)
	Art.gem(self, top, Vector3(0.77, 1.00, 0.77), glow, true)
	Art.ring(self, top, 0.58, 0.056, Color("fff2c2")).rotation.z = -0.24

func _banner(at: Vector3, fabric: Color, edge: Color, angle: float) -> void:
	var post := Node3D.new()
	post.position = at
	post.rotation.y = angle
	add_child(post)
	_box(Vector3(1.44, 0.09, 0.10), Vector3.UP * 0.87, edge, post)
	_box(Vector3(1.13, 1.43, 0.050), Vector3.UP * 0.11, fabric, post)
	var taper := Art.gem(post, Vector3.DOWN * 0.56, Vector3(1.36, 0.84, 0.08), fabric)
	taper.rotation.y = PI * 0.25
	Art.gem(post, Vector3(0, 0.12, 0.05), Vector3(0.42, 0.64, 0.05), edge, true)

func _cloud(at: Vector3, width: float) -> void:
	var tint := Color("fff3e5")
	for index in 3:
		var puff := Art.ball(self, at + Vector3(float(index - 1) * width * 1.6, (index % 2) * width * 0.47, 0), Vector3(2.9, 1.39, 1.65) * width, tint, true)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _shelf(at: Vector3, side: int) -> void:
	_box(Vector3(3.75, 2.85, 0.60), at + Vector3.UP * 1.45, Color("7d547f"))
	for y in [0.42, 1.18, 1.94, 2.70]:
		_box(Vector3(4.04, 0.12, 0.84), at + Vector3(0, y, 0.20), Color("b77e6d"))
		for index in range(5):
			var tint: Color = Rules.WEAPONS[(index + roundi(y * 5.0) * side + 20) % Rules.WEAPONS.size()].color
			var height := 0.25 + float(index % 3) * 0.09
			var book := _box(Vector3(0.23, height, 0.35), at + Vector3((index - 2) * 0.36, y + height * 0.5 + 0.07, 0.49), tint)
			book.rotation.z = float(index % 3 - 1) * 0.14

func _arena_landmark(index: int, at: Vector3, stage: Dictionary) -> void:
	match index:
		0:
			Art.column(self, at + Vector3.UP * 2.45, 0.46, 0.25, 4.9, Color("a77362"), 8)
			Art.ball(self, at + Vector3.UP * 5.0, Vector3(4.5, 4.8, 4.4), Color("89c665"))
			Art.ball(self, at + Vector3(1.15, 5.3, 0.25), Vector3(2.9, 3.1, 3.0), Color("b3d97b"))
		1:
			Art.column(self, at + Vector3.UP * 2.2, 1.35, 0.85, 4.4, Color("b6d5e9"), 8)
			Art.gem(self, at + Vector3.UP * 5.7, Vector3(2.90, 4.1, 2.90), stage.accent)
			Art.gem(self, at + Vector3(1.35, 4.5, 0.4), Vector3(1.4, 2.3, 1.4), Color("d0f5ff"))
		2:
			Art.column(self, at + Vector3.UP * 2.6, 1.28, 1.10, 5.2, Color("aa90c9"), 8)
			Art.column(self, at + Vector3.UP * 5.7, 1.55, 0.06, 2.5, Color("865ca9"), 8)
			Art.ring(self, at + Vector3.UP * 7.10, 0.75, 0.13, Color("fff0bd")).rotation.x = PI * 0.5
		3:
			Art.column(self, at + Vector3.UP * 2.25, 0.87, 1.38, 4.5, Color("d68a75"), 8)
			Art.ball(self, at + Vector3.UP * 5.0, Vector3(3.6, 1.80, 3.6), Color("ed927a"))
			for offset in [-1.0, 0.0, 1.0]:
				Art.gem(self, at + Vector3(offset, 6.05, 0), Vector3(0.90, 2.6 - absf(offset) * 0.8, 0.9), stage.accent, true)

func _light_scene(dark: Color, horizon: Color) -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = dark
	sky_material.sky_horizon_color = horizon
	sky_material.ground_bottom_color = dark.darkened(0.55)
	sky_material.ground_horizon_color = horizon
	sky_material.sun_angle_max = 12.0
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("f4e9fc")
	environment.ambient_light_energy = 0.52
	world.environment = environment
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58, -30, 0)
	key.light_color = Color("ffead6")
	key.light_energy = 0.55
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 55.0
	add_child(key)

func _build_room(parent: Node3D, half: float, ground: Color, stone: Color, opening: int, offset := 0.0) -> void:
	var full := half * 2.0
	_box(Vector3(full, 0.8, full), Vector3(0, -0.4, 0), ground, parent, true)
	for index in GATE_DIRECTIONS.size():
		var wall := Node3D.new()
		wall.position = GATE_DIRECTIONS[index] * half
		wall.rotation.y = -float(index) * PI * 0.5
		parent.add_child(wall)
		if index == opening:
			var left := -half - 0.45
			var right := half + 0.45
			var gap_left := offset - GATE_HALF_WIDTH
			var gap_right := offset + GATE_HALF_WIDTH
			_build_wall_section(wall, (left + gap_left) * 0.5, gap_left - left, stone)
			_build_wall_section(wall, (gap_right + right) * 0.5, right - gap_right, stone)
		else:
			_build_wall_section(wall, 0.0, full + 0.9, stone)

func _build_wall_section(wall: Node3D, center: float, width: float, stone: Color, offset := Vector3.ZERO) -> void:
	_box(Vector3(width, 2.8, 0.7), offset + Vector3(center, 1.4, 0), stone, wall, true)
	_box(Vector3(width, 0.20, 0.86), offset + Vector3(center, 2.75, 0), stone.lightened(0.24), wall)
	_box(Vector3(width, 0.34, 0.80), offset + Vector3(center, 0.18, 0), stone.darkened(0.23), wall)
	_box(Vector3(width, 0.045, 0.73), offset + Vector3(center, 0.94, 0), stone.lightened(0.16), wall)

func _add_arch(at: Vector3, angle: float, title: String, reverse_title: String, accent: Color) -> Node3D:
	var gate := Node3D.new()
	gate.position = at
	gate.rotation.y = angle
	add_child(gate)
	var frame := Color("685285")
	var width := GATE_HALF_WIDTH * 2.0
	for side in [-1.0, 1.0]:
		var x: float = side * GATE_HALF_WIDTH
		_box(Vector3(0.58, GATE_HEIGHT, 1.0), Vector3(x, GATE_HEIGHT / 2, 0), frame, gate, true)
		_live_box(Vector3(0.10, 3.42, 1.04), Vector3(x, 2.02, 0), accent, gate)
		Art.column(gate, Vector3(x, 0.37, 0), 0.56, 0.47, 0.74, Color("d7a679"), 8)
		Art.gem(gate, Vector3(x, 4.62, 0), Vector3(0.65, 0.76, 0.50), accent, true)
	_box(Vector3(width + 0.58, 0.84, 1.0), Vector3(0, 4.02, 0), frame, gate, true)
	_box(Vector3(width - 0.62, 0.04, 0.94), Vector3(0, 0.026, 0), frame, gate)
	_live_box(Vector3(width - 0.84, 0.018, 0.12), Vector3(0, 0.052, 0), accent, gate)
	Art.gem(gate, Vector3(0, 4.62, 0), Vector3(0.76, 0.83, 0.61), accent, true)
	if not title.is_empty():
		_word(gate, title, Vector3(0, 4.04, 0.53), Color("fff0df"), 0.0094)
	if not reverse_title.is_empty():
		_word(gate, reverse_title, Vector3(0, 4.04, -0.53), Color("fff0df"), 0.0094).rotation.y = PI
	return gate

func _lock_gate(index: int, gate: Node3D) -> void:
	var grate := Node3D.new()
	gate.add_child(grate)
	locked_gates[index] = grate
	var width := GATE_HALF_WIDTH * 2.0
	_box(Vector3(width, 3.62, 0.28), Vector3(0, 1.81, 0), Color("383348"), grate, true)
	for x in range(-4, 5):
		_box(Vector3(0.075, 3.28, 0.055), Vector3(x * 0.61, 1.78, 0.16), Color("715c80"), grate)
	_word(grate, "LOCKED", Vector3(0, 2.19, 0.23), Color("e7cfee"), 0.011)

func unlock_arena(index: int) -> void:
	var grate: Node3D = locked_gates[index]
	locked_gates.erase(index)
	grate.queue_free()

func _build_pad(index: int) -> void:
	var weapon: Dictionary = Rules.WEAPONS[index]
	var size := Rules.ARMORY_PAD_SIZE
	var pad := Node3D.new()
	pad.position = PAD_POSITIONS[index]
	add_child(pad)
	pad_rims.append(_live_box(Vector3(size, 0.06, size), Vector3(0, 0.025, 0), weapon.color.darkened(0.26), pad))
	_box(Vector3(size - 0.17, 0.075, size - 0.17), Vector3(0, 0.029, 0), PAD_STONE, pad)
	Art.ring(pad, Vector3(0, 0.078, -0.15), 0.59, 0.037, weapon.color)
	pad_gems.append(Art.gem(pad, Vector3(0, 0.46, -0.15), Vector3(0.49, 0.67, 0.49), weapon.color, true))
	var title := _word(pad, weapon.name.to_upper(), Vector3(0, 0.075, -1.04), weapon.color, 0.0092)
	title.rotation.x = -PI * 0.5
	var count := _word(pad, "", Vector3(0, 0.076, 0.66), Rules.CRYSTAL_COLORS[weapon.currency], 0.023)
	count.rotation.x = -PI * 0.5
	pad_counts.append(count)
	var state := _word(pad, "", Vector3(0, 0.077, 1.37), Color("e5d9ec"), 0.0075)
	state.rotation.x = -PI * 0.5
	pad_states.append(state)

func update_pad(index: int, remaining: int, active: bool) -> void:
	var weapon: Dictionary = Rules.WEAPONS[index]
	pad_counts[index].text = str(remaining) if remaining > 0 else ""
	pad_states[index].text = "UNLOCKED" if remaining == 0 else "%s CRYSTALS" % Rules.CRYSTAL_NAMES[weapon.currency].to_upper()
	pad_rims[index].material_override = _material(weapon.color if active else weapon.color.darkened(0.28), true)
	pad_gems[index].material_override = _material(weapon.color if active or remaining == 0 else weapon.color.darkened(0.30), true)

func word(text: String, color: Color, pixel_size: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 49
	label.pixel_size = pixel_size
	label.modulate = color
	label.outline_modulate = Color("232134")
	label.outline_size = 10
	return label

func _word(parent: Node3D, text: String, at: Vector3, color: Color, pixel_size: float) -> Label3D:
	var label := word(text, color, pixel_size)
	label.position = at
	parent.add_child(label)
	return label

func crystal_mesh() -> SphereMesh:
	var crystal := SphereMesh.new()
	crystal.radius = 0.15
	crystal.height = 0.48
	crystal.radial_segments = 4
	crystal.rings = 1
	return crystal

func _live_box(size: Vector3, at: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var piece := _box(size, at, color, parent)
	piece.material_override = _material(color, true)
	return piece

func _box(size: Vector3, at: Vector3, color: Color, parent: Node3D = self, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _material(color)
	if solid:
		var base := StaticBody3D.new()
		base.position = at
		base.collision_mask = 0
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		base.add_child(collision)
		base.add_child(piece)
		parent.add_child(base)
	else:
		piece.position = at
		parent.add_child(piece)
	return piece

func _material(color: Color, glow := false) -> StandardMaterial3D:
	var key := color.to_html() + str(glow)
	if not material_cache.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.87
		if glow:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material_cache[key] = material
	return material_cache[key]
