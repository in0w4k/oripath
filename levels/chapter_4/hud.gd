extends CanvasLayer

signal retry_requested
signal next_level_requested
signal menu_requested
signal revive_requested

const FPS_COUNTER_SCRIPT: Script = preload("res://ui/fps_counter.gd")

@onready var weapon_sprite: TextureRect = $WeaponSprite
@onready var crosshair: TextureRect = $Crosshair
@onready var safe_area: MarginContainer = $SafeArea
@onready var layout: Control = $SafeArea/Layout
@onready var ammo_label: Label = $SafeArea/Layout/Ammo
@onready var health_label: Label = $SafeArea/Layout/HealthLabel
@onready var timer_label: Label = $SafeArea/Layout/TimerLabel
@onready var touch_controls: Control = $SafeArea/Layout/TouchControls
@onready var menu: Control = get_node_or_null("Menu")

var last_hp: int = -1
var current_hp: int = 3
var _is_overlay_active: bool = false
var _low_hp_pulse_time: float = 0.0

var damage_flash: ColorRect
var low_hp_overlay: ColorRect
var reticle_label: Label
var hitmarker_label: Label
var _hitmarker_tween: Tween
var top_center_panel: PanelContainer
var level_info_label: Label
var compass_label: Label
var score_panel: PanelContainer
var score_label: Label
var fps_label: Label
var fx_toggle_button: Button
var end_overlay: ColorRect
var _was_menu_open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var crt := get_node_or_null("ColorRect")
	var anchor: Node = menu if menu else crt

	low_hp_overlay = ColorRect.new()
	low_hp_overlay.name = "LowHpOverlay"
	low_hp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	low_hp_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	low_hp_overlay.color = Color(0.75, 0.04, 0.04, 0.0)
	add_child(low_hp_overlay)

	damage_flash = ColorRect.new()
	damage_flash.name = "DamageFlash"
	damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_flash.color = Color(0.85, 0.05, 0.05, 0.0)
	add_child(damage_flash)

	if crosshair:
		crosshair.modulate = Color(1.0, 1.0, 1.0, 0.0)

	reticle_label = Label.new()
	reticle_label.name = "ReticleLabel"
	reticle_label.text = "+"
	reticle_label.set_anchors_preset(Control.PRESET_CENTER)
	reticle_label.offset_left = -24.0
	reticle_label.offset_top = -28.0
	reticle_label.offset_right = 24.0
	reticle_label.offset_bottom = 24.0
	reticle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reticle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reticle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reticle_label.add_theme_font_size_override("font_size", 42)
	reticle_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.96))
	reticle_label.add_theme_constant_override("outline_size", 8)
	reticle_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	add_child(reticle_label)

	hitmarker_label = Label.new()
	hitmarker_label.name = "Hitmarker"
	hitmarker_label.text = "✕"
	hitmarker_label.set_anchors_preset(Control.PRESET_CENTER)
	hitmarker_label.offset_left = -22.0
	hitmarker_label.offset_top = -22.0
	hitmarker_label.offset_right = 22.0
	hitmarker_label.offset_bottom = 22.0
	hitmarker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hitmarker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hitmarker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitmarker_label.add_theme_font_size_override("font_size", 32)
	hitmarker_label.add_theme_constant_override("outline_size", 5)
	hitmarker_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hitmarker_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	add_child(hitmarker_label)

	if anchor:
		move_child(low_hp_overlay, anchor.get_index())
		move_child(damage_flash, anchor.get_index())
		move_child(reticle_label, anchor.get_index())
		move_child(hitmarker_label, anchor.get_index())

	var hud_panel_style := _make_pill_style(Color(0.05, 0.05, 0.05, 0.58), Color(1.0, 1.0, 1.0, 0.5), 12)

	top_center_panel = PanelContainer.new()
	top_center_panel.name = "TopCenterPanel"
	top_center_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_center_panel.anchor_left = 0.5
	top_center_panel.anchor_right = 0.5
	top_center_panel.offset_left = -270.0
	top_center_panel.offset_top = 0.0
	top_center_panel.offset_right = 270.0
	top_center_panel.offset_bottom = 90.0
	top_center_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top_center_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_center_panel.add_theme_stylebox_override("panel", hud_panel_style)
	layout.add_child(top_center_panel)

	var center_vbox := VBoxContainer.new()
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vbox.add_theme_constant_override("separation", 2)
	top_center_panel.add_child(center_vbox)

	if timer_label:
		timer_label.reparent(center_vbox, false)
		timer_label.add_theme_font_size_override("font_size", 36)
		timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	level_info_label = Label.new()
	level_info_label.name = "LevelInfoLabel"
	level_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_info_label.add_theme_font_size_override("font_size", 20)
	level_info_label.add_theme_constant_override("outline_size", 6)
	level_info_label.add_theme_color_override("font_outline_color", Color.BLACK)
	center_vbox.add_child(level_info_label)

	compass_label = Label.new()
	compass_label.name = "DoorCompassLabel"
	compass_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	compass_label.offset_top = 98.0
	compass_label.offset_bottom = 136.0
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass_label.add_theme_font_size_override("font_size", 26)
	compass_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.55, 1.0))
	compass_label.add_theme_constant_override("outline_size", 8)
	compass_label.add_theme_color_override("font_outline_color", Color.BLACK)
	compass_label.visible = false
	layout.add_child(compass_label)

	score_panel = PanelContainer.new()
	score_panel.name = "ScorePanel"
	score_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	score_panel.offset_left = -240.0
	score_panel.offset_top = 0.0
	score_panel.offset_right = 0.0
	score_panel.offset_bottom = 52.0
	score_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	score_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_panel.add_theme_stylebox_override("panel", hud_panel_style)
	layout.add_child(score_panel)

	score_label = Label.new()
	score_label.name = "ScoreLabel"
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_label.add_theme_font_size_override("font_size", 26)
	score_label.add_theme_constant_override("outline_size", 6)
	score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	score_label.text = tr("HUD_SCORE") % 0
	score_panel.add_child(score_label)

	fps_label = Label.new()
	fps_label.name = "FpsLabel"
	fps_label.set_script(FPS_COUNTER_SCRIPT)
	fps_label.offset_left = 4.0
	fps_label.offset_top = 74.0
	fps_label.offset_right = 148.0
	fps_label.offset_bottom = 112.0
	fps_label.add_theme_font_size_override("font_size", 24)
	fps_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.78, 1.0))
	fps_label.add_theme_constant_override("outline_size", 6)
	fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layout.add_child(fps_label)

	fx_toggle_button = Button.new()
	fx_toggle_button.name = "FxToggleButton"
	fx_toggle_button.focus_mode = Control.FOCUS_NONE
	fx_toggle_button.offset_left = 152.0
	fx_toggle_button.offset_top = 70.0
	fx_toggle_button.offset_right = 282.0
	fx_toggle_button.offset_bottom = 114.0
	fx_toggle_button.add_theme_font_size_override("font_size", 18)
	fx_toggle_button.pressed.connect(_on_fx_toggle_pressed)
	layout.add_child(fx_toggle_button)
	_refresh_fx_button(JuiceManager.fx_enabled if JuiceManager else true)

	if JuiceManager:
		JuiceManager.fx_toggled.connect(_refresh_fx_button)
		JuiceManager.enemy_hit_feedback.connect(_on_enemy_hit_feedback)
	if GameManager and GameManager.has_signal("device_profile_changed"):
		GameManager.device_profile_changed.connect(func(_idx: int) -> void: _sync_touch_layout())
	if LocaleManager and LocaleManager.has_signal("language_changed"):
		LocaleManager.language_changed.connect(_on_language_changed)
	if AdManager and AdManager.has_signal("rewarded_availability_changed"):
		AdManager.rewarded_availability_changed.connect(_on_rewarded_availability_changed)

	_sync_touch_layout()
	_refresh_localized_hud()

var _last_score: int = 0
var _death_revive_btn: Button = null
var _death_can_revive: bool = false

func _on_rewarded_availability_changed(available: bool) -> void:
	if is_instance_valid(_death_revive_btn):
		_death_revive_btn.visible = available and _death_can_revive

func _on_language_changed(_lang: String) -> void:
	_refresh_localized_hud()

func _refresh_localized_hud() -> void:
	update_score(_last_score)
	_refresh_fx_button(JuiceManager.fx_enabled if JuiceManager else true)
	if touch_controls:
		var fire_btn := touch_controls.get_node_or_null("FireButton")
		if fire_btn and "button_text" in fire_btn:
			fire_btn.button_text = tr("TOUCH_FIRE")
			fire_btn.queue_redraw()
		var jump_btn := touch_controls.get_node_or_null("JumpButton")
		if jump_btn and "button_text" in jump_btn:
			jump_btn.button_text = tr("TOUCH_JUMP")
			jump_btn.queue_redraw()
		var rld_btn := touch_controls.get_node_or_null("ReloadButton")
		if rld_btn and "button_text" in rld_btn:
			rld_btn.button_text = tr("TOUCH_RLD")
			rld_btn.queue_redraw()

func _sync_touch_layout() -> void:
	var show_touch := GameManager.should_show_touch_controls() if GameManager else OS.has_feature("mobile")
	if touch_controls:
		touch_controls.visible = show_touch
	if score_panel:
		if show_touch:
			score_panel.offset_left = -356.0
			score_panel.offset_right = -124.0
		else:
			score_panel.offset_left = -240.0
			score_panel.offset_right = 0.0
	if ammo_label:
		if show_touch:
			ammo_label.offset_top = -428.0
			ammo_label.offset_bottom = -364.0
		else:
			ammo_label.offset_top = -76.0
			ammo_label.offset_bottom = -8.0

func _process(delta: float) -> void:
	var menu_open := menu != null and menu.visible
	if menu_open != _was_menu_open:
		_was_menu_open = menu_open
		_update_hud_visibility()

	if low_hp_overlay:
		var fx_on := JuiceManager.fx_enabled if JuiceManager else true
		if current_hp == 1 and not _is_overlay_active and not menu_open and not get_tree().paused and fx_on:
			_low_hp_pulse_time += delta * 4.5
			low_hp_overlay.color.a = 0.06 + (sin(_low_hp_pulse_time) * 0.5 + 0.5) * 0.11
		else:
			low_hp_overlay.color.a = 0.0

func _update_hud_visibility() -> void:
	var hide_hud := _is_overlay_active or (menu != null and menu.visible)
	if safe_area:
		safe_area.visible = not hide_hud
	if reticle_label:
		reticle_label.visible = not hide_hud
	if crosshair and _is_overlay_active:
		crosshair.visible = false
	if weapon_sprite:
		weapon_sprite.visible = not _is_overlay_active

func _make_pill_style(bg_col: Color, border_col: Color, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = border_col
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _on_fx_toggle_pressed() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if JuiceManager:
		JuiceManager.toggle_fx()

func _refresh_fx_button(enabled: bool) -> void:
	if not is_instance_valid(fx_toggle_button):
		return
	fx_toggle_button.text = tr("HUD_FX_ON") if enabled else tr("HUD_FX_OFF")
	var bg := Color(0.16, 0.36, 0.2, 0.85) if enabled else Color(0.32, 0.14, 0.14, 0.85)
	var border := Color(0.55, 0.95, 0.62, 1.0) if enabled else Color(0.95, 0.5, 0.45, 1.0)
	var style := _make_pill_style(bg, border, 8)
	fx_toggle_button.add_theme_stylebox_override("normal", style)
	fx_toggle_button.add_theme_stylebox_override("hover", style)
	fx_toggle_button.add_theme_stylebox_override("pressed", style)
	fx_toggle_button.add_theme_color_override("font_color", Color.WHITE)

func _on_enemy_hit_feedback(is_kill: bool) -> void:
	if not is_instance_valid(hitmarker_label):
		return
	if _hitmarker_tween and _hitmarker_tween.is_valid():
		_hitmarker_tween.kill()
	hitmarker_label.modulate = Color(1.0, 0.32, 0.25, 1.0) if is_kill else Color(1.0, 1.0, 1.0, 0.95)
	hitmarker_label.scale = Vector2(1.45, 1.45) if is_kill else Vector2(1.18, 1.18)
	hitmarker_label.pivot_offset = hitmarker_label.size * 0.5
	_hitmarker_tween = create_tween()
	_hitmarker_tween.tween_property(hitmarker_label, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hitmarker_tween.parallel().tween_property(hitmarker_label, "modulate:a", 0.0, 0.22 if is_kill else 0.14)

func setup_level_hud(title: String, goal_text: String, score_val: int) -> void:
	if level_info_label:
		level_info_label.text = title + " · " + goal_text
	update_score(score_val)

func update_goal(title: String, goal_text: String) -> void:
	if level_info_label:
		level_info_label.text = title + " · " + goal_text

func update_score(score_val: int) -> void:
	_last_score = score_val
	if score_label:
		score_label.text = tr("HUD_SCORE") % score_val

func _on_weapon_ammo_changed(in_mag: int, reserve: int) -> void:
	if ammo_label:
		ammo_label.text = str(in_mag) + " / " + str(reserve)

func _on_health_changed(current: int, max_hp: int) -> void:
	current_hp = current
	var fx_on := JuiceManager.fx_enabled if JuiceManager else true
	if last_hp != -1 and current < last_hp and damage_flash and fx_on:
		damage_flash.color.a = 0.45
		var tw := create_tween()
		tw.tween_property(damage_flash, "color:a", 0.0, 0.35)
	last_hp = current

	if not health_label:
		return
	var hearts := ""
	for i in range(max_hp):
		hearts += "♥ " if i < current else "♡ "
	health_label.text = hearts.strip_edges()

func _on_time_updated(seconds_left: float) -> void:
	if not timer_label:
		return
	var s := ceili(seconds_left)
	var mins := int(floor(float(s) / 60.0))
	var secs := s % 60
	timer_label.text = "%d:%02d" % [mins, secs]

func update_door_compass(player_pos: Vector3, player_forward: Vector3, door_pos: Vector3) -> void:
	if not is_instance_valid(compass_label):
		return
	compass_label.visible = true
	var to_door := Vector2(door_pos.x - player_pos.x, door_pos.z - player_pos.z)
	var dist := int(round(to_door.length()))
	if to_door.length_squared() < 0.01:
		compass_label.text = tr("DOOR_COMPASS_HERE")
		return
	var fwd := Vector2(player_forward.x, player_forward.z).normalized()
	var dir := to_door.normalized()
	var dot := fwd.dot(dir)
	var cross := fwd.x * dir.y - fwd.y * dir.x
	if dot > 0.65:
		compass_label.text = tr("DOOR_COMPASS_FRONT") % dist
	elif dot < -0.65:
		compass_label.text = tr("DOOR_COMPASS_BACK") % dist
	elif cross > 0.0:
		compass_label.text = tr("DOOR_COMPASS_RIGHT") % dist
	else:
		compass_label.text = tr("DOOR_COMPASS_LEFT") % dist

func show_escape_banner() -> void:
	var banner := Label.new()
	banner.text = tr("DOOR_EXIT_OPEN")
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.add_theme_font_size_override("font_size", 46)
	banner.add_theme_constant_override("outline_size", 10)
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(banner)

	var anchor: Node = menu if menu else get_node_or_null("ColorRect")
	if anchor:
		move_child(banner, anchor.get_index())

	var tw := create_tween().set_loops(4)
	tw.tween_property(banner, "modulate:a", 0.15, 0.22)
	tw.tween_property(banner, "modulate:a", 1.0, 0.22)
	await tw.finished
	await get_tree().create_timer(1.8).timeout
	if is_instance_valid(banner):
		banner.queue_free()

func _make_card_button(label_text: String, accent: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(280, 56)
	btn.add_theme_font_size_override("font_size", 24)
	if accent:
		btn.add_theme_color_override("font_color", Color.BLACK)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		btn.add_theme_stylebox_override("normal", _make_pill_style(Color(0.96, 0.96, 0.96, 1.0), Color.BLACK, 10))
		btn.add_theme_stylebox_override("hover", _make_pill_style(Color(0.16, 0.16, 0.16, 1.0), Color.WHITE, 10))
		btn.add_theme_stylebox_override("pressed", _make_pill_style(Color(0.06, 0.06, 0.06, 1.0), Color.WHITE, 10))
	else:
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color.BLACK)
		btn.add_theme_color_override("font_pressed_color", Color.BLACK)
		btn.add_theme_stylebox_override("normal", _make_pill_style(Color(0.12, 0.12, 0.14, 0.95), Color(0.85, 0.85, 0.85, 0.9), 10))
		btn.add_theme_stylebox_override("hover", _make_pill_style(Color(0.92, 0.92, 0.92, 1.0), Color.BLACK, 10))
		btn.add_theme_stylebox_override("pressed", _make_pill_style(Color(0.78, 0.78, 0.78, 1.0), Color.BLACK, 10))
	return btn

func _create_end_card_root(bg_color: Color) -> VBoxContainer:
	hide_end_overlays()
	_is_overlay_active = true
	_update_hud_visibility()

	end_overlay = ColorRect.new()
	end_overlay.name = "EndOverlay"
	end_overlay.color = bg_color
	end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(end_overlay)

	var crt := get_node_or_null("ColorRect")
	if crt:
		move_child(end_overlay, crt.get_index())

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(540, 340)
	panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.07, 0.07, 0.08, 0.96), Color(0.92, 0.92, 0.92, 0.92), 14))
	end_overlay.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	margin.add_child(box)
	return box

func show_death_screen(quote: String, kills: int, run_score: int, show_revive_offer: bool = false, allow_late_revive: bool = false) -> void:
	if AdManager and AdManager.has_method("show_banner"):
		AdManager.show_banner()
	var box := _create_end_card_root(Color(0.06, 0.0, 0.0, 0.86))
	_death_can_revive = show_revive_offer or allow_late_revive

	var title := Label.new()
	title.text = quote
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.98, 0.92, 0.92, 1.0))
	box.add_child(title)

	var stats_lbl := Label.new()
	stats_lbl.text = tr("DEATH_STATS") % [kills, run_score]
	stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_lbl.add_theme_font_size_override("font_size", 22)
	stats_lbl.add_theme_color_override("font_color", Color(0.76, 0.76, 0.8, 1.0))
	box.add_child(stats_lbl)

	var btn_box := VBoxContainer.new()
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_box.add_theme_constant_override("separation", 12)
	box.add_child(btn_box)

	if _death_can_revive:
		var revive_btn := _make_card_button(tr("BTN_REVIVE_AD"), true)
		revive_btn.visible = show_revive_offer
		revive_btn.pressed.connect(func() -> void:
			if AudioManager:
				AudioManager.play_ui_click()
			revive_requested.emit()
		)
		btn_box.add_child(revive_btn)
		_death_revive_btn = revive_btn

	var retry_btn := _make_card_button(tr("BTN_RETRY"), not show_revive_offer)
	retry_btn.pressed.connect(func() -> void:
		if AudioManager:
			AudioManager.play_ui_click()
		retry_requested.emit()
	)
	btn_box.add_child(retry_btn)

	var menu_btn := _make_card_button(tr("BTN_MENU"), false)
	menu_btn.pressed.connect(func() -> void:
		if AudioManager:
			AudioManager.play_ui_click()
		menu_requested.emit()
	)
	btn_box.add_child(menu_btn)

func show_results_screen(
	level_id: int,
	level_title: String,
	kills: int,
	kill_score: int,
	completion_bonus: int,
	time_bonus: int,
	total_score: int,
	is_new_record: bool,
	has_next_level: bool
) -> void:
	if AdManager and AdManager.has_method("show_banner"):
		AdManager.show_banner()
	var box := _create_end_card_root(Color(0.02, 0.02, 0.03, 0.92))

	var title := Label.new()
	title.text = (tr("RES_LEVEL_CLEAR") % level_id) if has_next_level else tr("RES_TRIAL_CLEAR")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(title)

	var sub := Label.new()
	sub.text = level_title
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.72, 0.75, 0.8, 1.0))
	box.add_child(sub)

	var breakdown_lines := tr("RES_BREAKDOWN") % [kills, kill_score, completion_bonus]
	if time_bonus > 0:
		breakdown_lines += tr("RES_TIME_BONUS") % time_bonus
	var breakdown := Label.new()
	breakdown.text = breakdown_lines
	breakdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	breakdown.add_theme_font_size_override("font_size", 20)
	breakdown.add_theme_color_override("font_color", Color(0.82, 0.84, 0.88, 1.0))
	box.add_child(breakdown)

	var total_lbl := Label.new()
	total_lbl.text = tr("RES_TOTAL") % [total_score, tr("RES_NEW_RECORD") if is_new_record else ""]
	total_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total_lbl.add_theme_font_size_override("font_size", 30)
	total_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.42, 1.0) if is_new_record else Color.WHITE)
	box.add_child(total_lbl)

	var btn_box := VBoxContainer.new()
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_box.add_theme_constant_override("separation", 12)
	box.add_child(btn_box)

	var primary_text := tr("BTN_NEXT_CHAPTER") if has_next_level else tr("BTN_WAKE_UP")
	var next_btn := _make_card_button(primary_text, true)
	next_btn.pressed.connect(func() -> void:
		if AudioManager:
			AudioManager.play_ui_click()
		next_level_requested.emit()
	)
	btn_box.add_child(next_btn)

	var retry_btn := _make_card_button(tr("BTN_RETRY"), false)
	retry_btn.pressed.connect(func() -> void:
		if AudioManager:
			AudioManager.play_ui_click()
		retry_requested.emit()
	)
	btn_box.add_child(retry_btn)

	var menu_btn := _make_card_button(tr("BTN_MENU"), false)
	menu_btn.pressed.connect(func() -> void:
		if AudioManager:
			AudioManager.play_ui_click()
		menu_requested.emit()
	)
	btn_box.add_child(menu_btn)

func hide_end_overlays() -> void:
	_is_overlay_active = false
	_death_revive_btn = null
	_death_can_revive = false
	if AdManager and AdManager.has_method("hide_banner"):
		AdManager.hide_banner()
	if is_instance_valid(end_overlay):
		end_overlay.queue_free()
		end_overlay = null
	_update_hud_visibility()
	if crosshair:
		crosshair.visible = true
