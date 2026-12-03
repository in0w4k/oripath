extends CanvasLayer

const FPS_COUNTER_SCRIPT: Script = preload("res://ui/fps_counter.gd")

@onready var ammo_label: Label = $Ammo
@onready var health_label: Label = $HealthLabel
@onready var timer_label: Label = $TimerLabel
@onready var menu: Control = get_node_or_null("Menu")

var last_hp: int = -1
var damage_flash: ColorRect
var level_info_label: Label
var score_label: Label
var pause_button: Button
var fps_label: Label
var fx_toggle_button: Button
var _was_menu_open: bool = false

func _ready() -> void:
	var crt := get_node_or_null("ColorRect")

	damage_flash = ColorRect.new()
	damage_flash.name = "DamageFlash"
	damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_flash.color = Color(0.85, 0.05, 0.05, 0.0)
	add_child(damage_flash)

	level_info_label = Label.new()
	level_info_label.name = "LevelInfoLabel"
	level_info_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	level_info_label.offset_top = 62.0
	level_info_label.offset_bottom = 96.0
	level_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_info_label.add_theme_font_size_override("font_size", 22)
	level_info_label.add_theme_constant_override("outline_size", 6)
	level_info_label.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(level_info_label)

	score_label = Label.new()
	score_label.name = "ScoreLabel"
	score_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	score_label.offset_left = -260.0
	score_label.offset_top = 24.0
	score_label.offset_right = -28.0
	score_label.offset_bottom = 66.0
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.add_theme_font_size_override("font_size", 28)
	score_label.add_theme_constant_override("outline_size", 7)
	score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	score_label.text = "ОЧКИ: 0"
	add_child(score_label)

	fps_label = Label.new()
	fps_label.name = "FpsLabel"
	fps_label.set_script(FPS_COUNTER_SCRIPT)
	fps_label.offset_left = 30.0
	fps_label.offset_top = 80.0
	fps_label.offset_right = 175.0
	fps_label.offset_bottom = 116.0
	fps_label.add_theme_font_size_override("font_size", 24)
	fps_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.78, 1.0))
	fps_label.add_theme_constant_override("outline_size", 6)
	fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(fps_label)

	fx_toggle_button = Button.new()
	fx_toggle_button.name = "FxToggleButton"
	fx_toggle_button.focus_mode = Control.FOCUS_NONE
	fx_toggle_button.offset_left = 180.0
	fx_toggle_button.offset_top = 76.0
	fx_toggle_button.offset_right = 312.0
	fx_toggle_button.offset_bottom = 120.0
	fx_toggle_button.add_theme_font_size_override("font_size", 18)
	fx_toggle_button.pressed.connect(_on_fx_toggle_pressed)
	add_child(fx_toggle_button)
	_refresh_fx_button(JuiceManager.fx_enabled if JuiceManager else true)
	if JuiceManager:
		JuiceManager.fx_toggled.connect(_refresh_fx_button)

	var is_mobile := OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios")
	if is_mobile:
		pause_button = Button.new()
		pause_button.name = "PauseButton"
		pause_button.focus_mode = Control.FOCUS_NONE
		pause_button.text = "МЕНЮ"
		pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		pause_button.offset_left = -130.0
		pause_button.offset_top = 74.0
		pause_button.offset_right = -28.0
		pause_button.offset_bottom = 118.0
		pause_button.add_theme_font_size_override("font_size", 20)
		pause_button.pressed.connect(_on_pause_pressed)
		add_child(pause_button)

	var anchor: Node = menu if menu else crt
	if anchor:
		move_child(damage_flash, anchor.get_index())
		move_child(level_info_label, anchor.get_index())
		move_child(score_label, anchor.get_index())
		move_child(fps_label, anchor.get_index())
		move_child(fx_toggle_button, anchor.get_index())
		if pause_button:
			move_child(pause_button, anchor.get_index())

	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	var menu_open := menu != null and menu.visible
	if menu_open == _was_menu_open:
		return
	_was_menu_open = menu_open
	if level_info_label:
		level_info_label.visible = not menu_open
	if score_label:
		score_label.visible = not menu_open
	if fps_label:
		fps_label.visible = not menu_open
	if fx_toggle_button:
		fx_toggle_button.visible = not menu_open
	if pause_button:
		pause_button.visible = not menu_open
	if ammo_label:
		ammo_label.visible = not menu_open
	if health_label:
		health_label.visible = not menu_open
	if timer_label:
		timer_label.visible = not menu_open

func _make_pill_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = border_col
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_right = 8
	sb.corner_radius_bottom_left = 8
	return sb

func _on_fx_toggle_pressed() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if JuiceManager:
		JuiceManager.toggle_fx()

func _refresh_fx_button(enabled: bool) -> void:
	if not is_instance_valid(fx_toggle_button):
		return
	fx_toggle_button.text = "FX: ON" if enabled else "FX: OFF"
	var bg := Color(0.16, 0.36, 0.2, 0.85) if enabled else Color(0.32, 0.14, 0.14, 0.85)
	var border := Color(0.55, 0.95, 0.62, 1.0) if enabled else Color(0.95, 0.5, 0.45, 1.0)
	var style := _make_pill_style(bg, border)
	fx_toggle_button.add_theme_stylebox_override("normal", style)
	fx_toggle_button.add_theme_stylebox_override("hover", style)
	fx_toggle_button.add_theme_stylebox_override("pressed", style)
	fx_toggle_button.add_theme_color_override("font_color", Color.WHITE)

func _on_pause_pressed() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if menu and menu.has_method("open_menu"):
		menu.open_menu()

func setup_level_hud(title: String, goal_text: String, score_val: int) -> void:
	if level_info_label:
		level_info_label.text = title + " · " + goal_text
	update_score(score_val)

func update_goal(title: String, goal_text: String) -> void:
	if level_info_label:
		level_info_label.text = title + " · " + goal_text

func update_score(score_val: int) -> void:
	if score_label:
		score_label.text = "ОЧКИ: " + str(score_val)

func _on_weapon_ammo_changed(in_mag: int, reserve: int) -> void:
	if ammo_label:
		ammo_label.text = str(in_mag) + " / " + str(reserve)

func _on_health_changed(current: int, max_hp: int) -> void:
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

func show_escape_banner() -> void:
	var banner := Label.new()
	banner.text = "ВЫХОД ОТКРЫТ!"
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.add_theme_font_size_override("font_size", 42)
	banner.add_theme_constant_override("outline_size", 8)
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(banner)

	var anchor: Node = menu if menu else get_node_or_null("ColorRect")
	if anchor:
		move_child(banner, anchor.get_index())

	var tw := create_tween().set_loops(4)
	tw.tween_property(banner, "modulate:a", 0.1, 0.25)
	tw.tween_property(banner, "modulate:a", 1.0, 0.25)
	await tw.finished
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(banner):
		banner.queue_free()
