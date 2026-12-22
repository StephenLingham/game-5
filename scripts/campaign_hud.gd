extends CanvasLayer

const Rules = preload("res://scripts/consts.gd")
const Spellbook = preload("res://scripts/spellbook.gd")
const Ultimates = preload("res://scripts/mage_ultimates.gd")
const INK := Color("272349")
const PAPER := Color("fff8e9")
const SECONDARY := Color("ddd3ef")
const GOLD := Color("ffe29a")
const BORDER := Color("746393")

var area_title: Label
var arena_timer: Label
var location_panel: PanelContainer
var wallet: Array[Label] = []
var vitals: PanelContainer
var health: ProgressBar
var experience: ProgressBar
var level_text: Label
var health_text: Label
var weapon_panel: PanelContainer
var weapon_slots: Array[Label] = []
var ultimate_panel: PanelContainer
var ultimate_rows: Array[Label] = []
var cast_all: Label
var status_panel: PanelContainer
var status: Label
var notice: Label
var notice_tween: Tween
var overlay: ColorRect
var panels: BoxContainer
var card: PanelContainer
var dialog: VBoxContainer
var menu_options: Control
var stats_panel: PanelContainer
var actions: Array[Button] = []
var shop_reroll: Button
var upgrade_menu := false

func _ready() -> void:
	location_panel = _corner_panel(Control.PRESET_TOP_LEFT, Vector2(22, 20), Vector2.ZERO)
	var header_content := _column(location_panel)
	area_title = _label(header_content, "", 26, PAPER)
	arena_timer = _label(header_content, "", 24, PAPER)
	arena_timer.hide()
	ultimate_panel = _corner_panel(Control.PRESET_TOP_LEFT, Vector2(22, 81), Vector2(228, 0))
	var abilities := _column(ultimate_panel)
	for index in Rules.MAX_TEAM_SIZE:
		ultimate_rows.append(_label(abilities, "", 15, PAPER))
	cast_all = _label(abilities, "[Q]  Cast all ready", 14, GOLD)
	cast_all.hide()
	ultimate_panel.hide()
	var bank := _corner_panel(Control.PRESET_TOP_RIGHT, Vector2(-304, 20), Vector2(282, 48))
	var balances := GridContainer.new()
	balances.columns = 2
	balances.add_theme_constant_override("h_separation", 18)
	balances.add_theme_constant_override("v_separation", 2)
	bank.add_child(balances)
	for color in Rules.CRYSTAL_COLORS:
		var purse := HBoxContainer.new()
		purse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		balances.add_child(purse)
		_gem_icon(purse, color, 6.0)
		var label := _label(purse, "", 16, color)
		wallet.append(label)

	vitals = _corner_panel(Control.PRESET_BOTTOM_LEFT, Vector2(22, -130), Vector2(264, 85))
	var bars := _column(vitals)
	health_text = _label(bars, "", 15, PAPER)
	health = _bar(bars, Color("f88ca8"))
	health.max_value = Rules.PLAYER_MAX_HEALTH
	level_text = _label(bars, "", 15, PAPER)
	experience = _bar(bars, GOLD)
	weapon_panel = _corner_panel(Control.PRESET_BOTTOM_RIGHT, Vector2(-314, -126), Vector2(292, 82))
	var slots := GridContainer.new()
	slots.columns = 2
	slots.add_theme_constant_override("h_separation", 10)
	slots.add_theme_constant_override("v_separation", 3)
	weapon_panel.add_child(slots)
	for index in Rules.MAX_TEAM_SIZE:
		weapon_slots.append(_label(slots, "", 14, PAPER))

	status_panel = _corner_panel(Control.PRESET_CENTER_BOTTOM, Vector2(-265, -103), Vector2(530, 43))
	status = _label(status_panel, "", 17, PAPER)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice = _label(self, "", 26, GOLD)
	notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice.offset_left = -340
	notice.offset_right = 340
	notice.offset_top = 110
	notice.offset_bottom = 154
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_constant_override("outline_size", 8)
	notice.add_theme_color_override("font_outline_color", INK)
	notice.hide()

	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	panels = BoxContainer.new()
	panels.add_theme_constant_override("separation", 16)
	center.add_child(panels)
	card = PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_theme_stylebox_override("panel", _style(INK, BORDER, 23, 20))
	panels.add_child(card)
	dialog = _column(card)
	dialog.add_theme_constant_override("separation", 9)
	overlay.hide()
	get_viewport().size_changed.connect(_fit_menu)

func _fit_menu() -> void:
	var width := get_viewport().get_visible_rect().size.x
	panels.vertical = width < 895.0
	card.custom_minimum_size.x = minf(530.0, width - 28.0)
	if is_instance_valid(stats_panel):
		stats_panel.custom_minimum_size.x = card.custom_minimum_size.x if panels.vertical else 324.0

func set_location(title: String, in_arena: bool, color: Color) -> void:
	area_title.text = title
	area_title.visible = not title.is_empty()
	area_title.add_theme_color_override("font_color", color)
	arena_timer.visible = in_arena
	location_panel.visible = area_title.visible or in_arena
	location_panel.reset_size()
	vitals.visible = in_arena
	weapon_panel.visible = in_arena
	ultimate_panel.visible = in_arena

func set_ultimates(team: Array[int], ultimates: Ultimates) -> void:
	cast_all.visible = team.size() > 1
	for slot in ultimate_rows.size():
		var label := ultimate_rows[slot]
		label.visible = slot < team.size()
		if label.visible:
			var index := team[slot]
			var mage: Dictionary = Rules.MAGES[index]
			var seconds := ceili(ultimates.remaining(index))
			var ready := "Ready" if seconds == 0 else "%ds" % seconds
			var message := "[%d]  %s  ·  %s" % [slot + 1, mage.ultimate, ready]
			if label.text != message:
				label.text = message
				label.add_theme_color_override("font_color", mage.color if seconds == 0 else SECONDARY)

func set_arena_time(seconds: int) -> void:
	arena_timer.text = "%d:%02d" % [seconds / 60, seconds % 60]

func set_status(message: String) -> void:
	status.text = message
	status_panel.visible = not message.is_empty()

func set_balances(balances: Array[int]) -> void:
	for index in wallet.size():
		wallet[index].text = "%d  %s" % [balances[index], Rules.CRYSTAL_NAMES[index]]

func set_vitals(current_health: float, current_level: int, xp: int, goal: int) -> void:
	health.value = current_health
	health_text.text = "%d / %d HP" % [ceili(current_health), int(Rules.PLAYER_MAX_HEALTH)]
	experience.max_value = goal
	experience.value = xp
	level_text.text = "Level %d   ·   %d / %d XP" % [current_level, mini(xp, goal), goal]

func set_weapons(spells: Array[Dictionary]) -> void:
	for index in weapon_slots.size():
		var slot := weapon_slots[index]
		slot.visible = index < spells.size()
		if slot.visible:
			var spell := spells[index]
			slot.text = "%s  %d" % [spell.data.name, spell.level]
			slot.add_theme_color_override("font_color", spell.data.color)

func hide_notice() -> void:
	if notice_tween and notice_tween.is_valid():
		notice_tween.kill()
	notice.hide()

func flash(message: String, color: Color = GOLD) -> void:
	hide_notice()
	notice.text = message
	notice.add_theme_color_override("font_color", color)
	notice.modulate.a = 1.0
	notice.show()
	notice_tween = create_tween()
	notice_tween.tween_interval(2.2)
	notice_tween.tween_property(notice, "modulate:a", 0.0, 0.4)
	notice_tween.tween_callback(notice.hide)

func open_menu(title: String, description: String, opaque := false, upgrades := false) -> void:
	upgrade_menu = upgrades
	if is_instance_valid(stats_panel):
		panels.remove_child(stats_panel)
		stats_panel.queue_free()
		stats_panel = null
	_clear_children(dialog)
	actions.clear()
	shop_reroll = null
	_label(dialog, title, 31, Color.WHITE if upgrade_menu else GOLD)
	var intro := _label(dialog, description, 16, Color.WHITE if upgrade_menu else SECONDARY)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_options = _column(dialog)
	menu_options.add_theme_constant_override("separation", 5)
	_fit_menu()
	overlay.color = INK if opaque else Color(0.14, 0.10, 0.24, 0.65)
	overlay.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_weapon_damage(spells: Array[Dictionary], damage: Dictionary[String, float]) -> void:
	var panel := PanelContainer.new()
	panel.name = "WeaponDamage"
	panel.add_theme_stylebox_override("panel", _style(Color("322951"), BORDER, 13, 10))
	dialog.add_child(panel)
	dialog.move_child(panel, menu_options.get_index())
	var content := _column(panel)
	_label(content, "Weapon damage", 18, GOLD)
	var ranked := spells.duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first: float = damage.get(a.data.id, 0.0)
		var second: float = damage.get(b.data.id, 0.0)
		return first > second if first != second else a.data.name < b.data.name)
	for spell in ranked:
		var row := HBoxContainer.new()
		content.add_child(row)
		_gem_icon(row, spell.data.color, 5.0)
		var weapon := _label(row, spell.data.name, 16, PAPER)
		weapon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		weapon.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var actual: float = damage.get(spell.data.id, 0.0)
		var rounded := roundi(actual)
		_label(row, "<1" if rounded == 0 and actual > 0.0 else str(rounded), 18, PAPER)

func show_stats(spellbook: Spellbook, player_level: int, hp: float) -> void:
	var spells := spellbook.spells
	stats_panel = PanelContainer.new()
	stats_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	stats_panel.add_theme_stylebox_override("panel", _style(INK, BORDER, 17, 16))
	panels.add_child(stats_panel)
	var content := _column(stats_panel)
	_label(content, "Spell stats  ·  Level %d" % player_level, 21, Color.WHITE if upgrade_menu else GOLD)
	_label(content, "%d / %d HP" % [ceili(hp), int(Rules.PLAYER_MAX_HEALTH)], 15, Color.WHITE if upgrade_menu else PAPER)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(408.0, 28.0 * spells.size() + 24.0 * _stat_count(spells))
	content.add_child(scroll)
	var details := _column(scroll)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if spellbook.extra_bounces > 0:
		_label(details, "Dark aura   +%d bounces per spell" % spellbook.extra_bounces, 14, Color.WHITE if upgrade_menu else SECONDARY)
	for spell in spells:
		_label(details, "%s  ·  Lv %d" % [spell.data.name, spell.level], 16, Color.WHITE if upgrade_menu else spell.data.color)
		var grid := GridContainer.new()
		grid.columns = 2
		details.add_child(grid)
		var stats := spellbook.combat_stats(spell)
		for stat in stats:
			var key := _label(grid, Rules.SPELL_STAT_NAMES[stat], 14, Color.WHITE if upgrade_menu else SECONDARY)
			key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var value := _label(grid, Spellbook.stat_text(stat, stats[stat]), 14, Color.WHITE if upgrade_menu else PAPER)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fit_menu()

func _stat_count(spells: Array[Dictionary]) -> int:
	var count := 0
	for spell in spells:
		count += spell.stats.size()
	return count

func clear_options() -> void:
	_clear_children(menu_options)
	actions.clear()

func add_shop_controls(reroll: Callable, skip: Callable) -> void:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	dialog.add_child(footer)
	shop_reroll = _shop_button(footer, "Reroll (1)", reroll)
	_shop_button(footer, "Skip", skip)

func mark_reroll_used() -> void:
	shop_reroll.disabled = true
	shop_reroll.text = "Reroll used"

func _shop_button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 38
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _style(Color("312949"), BORDER, 10, 4))
	button.add_theme_stylebox_override("hover", _style(Color("51416f"), BORDER, 10, 4))
	button.add_theme_stylebox_override("pressed", _style(Color("594379"), BORDER, 10, 4))
	button.add_theme_stylebox_override("disabled", _style(Color("2d2842"), Color("4b4264"), 10, 4))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, Color.WHITE, 0, 0))
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func add_option(title: String, description: String, color: Color, action: Callable, badge := "", rarity_color := Color.TRANSPARENT, legendary := false) -> void:
	var button := _option(menu_options, title, description, color, action, badge, rarity_color, legendary)
	if actions.size() == 1:
		button.grab_focus()

func _option(parent: Control, title: String, description: String, color: Color, action: Callable, badge: String, rarity_color: Color, legendary: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 52 if description.is_empty() else 72)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ranked := rarity_color.a > 0.0
	var accent := rarity_color if ranked else color
	var border := Color("685781")
	if ranked:
		border = border.lerp(accent, 0.55)
	button.add_theme_stylebox_override("normal", _style(Color("383058"), border))
	button.add_theme_stylebox_override("hover", _style(Color("51416f"), accent))
	button.add_theme_stylebox_override("pressed", _style(Color("594379"), accent))
	button.add_theme_stylebox_override("disabled", _style(Color("312b48"), Color("4b4264")))
	var focus := _style(Color.TRANSPARENT, accent if upgrade_menu else GOLD, 0, 0)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(action)
	parent.add_child(button)
	actions.append(button)
	if legendary:
		_add_legendary_glow(button, accent)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -12
	row.offset_top = 5
	row.offset_bottom = -5
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	button.add_child(row)
	_gem_icon(row, accent, 7.0)
	var body := _column(row)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_theme_constant_override("separation", 0)
	var heading_row := HBoxContainer.new()
	heading_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(heading_row)
	var title_label := _label(heading_row, title, 17, accent)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not badge.is_empty():
		_label(heading_row, badge, 14, accent if upgrade_menu else PAPER)
	if not description.is_empty():
		var detail := _label(body, description, 14, accent if upgrade_menu else SECONDARY)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button

func _add_legendary_glow(button: Button, color: Color) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var surface := button.get_theme_stylebox(state) as StyleBoxFlat
		surface.bg_color = surface.bg_color.lerp(color, 0.09)
		surface.shadow_color = Color(color, 0.28)
		surface.shadow_size = 9
	var pulse := Panel.new()
	pulse.name = "LegendaryPulse"
	pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pulse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var halo := _style(Color.TRANSPARENT, Color(color, 0.55), 0, 0)
	halo.shadow_color = Color(color, 0.22)
	halo.shadow_size = 16
	pulse.add_theme_stylebox_override("panel", halo)
	button.add_child(pulse)
	var animation := pulse.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	animation.tween_property(pulse, "modulate:a", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.tween_callback(pulse.hide)

func _gem_icon(parent: Control, color: Color, radius: float) -> void:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2.ONE * (radius * 2.0 + 2.0)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(slot)
	var gem := Polygon2D.new()
	gem.position = slot.custom_minimum_size * 0.5
	gem.polygon = PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT])
	gem.scale = Vector2.ONE * radius
	gem.color = color
	slot.add_child(gem)

func choose_option(index: int) -> void:
	if index >= 0 and index < actions.size() and not actions[index].disabled:
		actions[index].pressed.emit()

func close_menu() -> void:
	overlay.hide()

func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _corner_panel(anchor: int, offset: Vector2, dimensions: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(anchor)
	panel.position = offset
	panel.custom_minimum_size = dimensions
	panel.add_theme_stylebox_override("panel", _style(Color(INK, 0.95), BORDER))
	add_child(panel)
	return panel

func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	parent.add_child(column)
	return column

func _label(parent: Node, value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _bar(parent: Control, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.add_theme_stylebox_override("background", _style(Color("544568"), Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", _style(color, Color.TRANSPARENT, 0, 0))
	parent.add_child(bar)
	return bar

func _style(color: Color, border: Color, margin_x := 15, margin_y := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style
