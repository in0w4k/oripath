extends Control

const FPS_COUNTER_SCRIPT: Script = preload("res://ui/fps_counter.gd")

@export var show_dream_tools: bool = false

@onready var layout: Control = $SafeArea/Layout
@onready var health_label: Label = $SafeArea/Layout/HealthLabel
@onready var score_label: Label = $SafeArea/Layout/ScorePanel/ScoreLabel
@onready var notification_label: Label = $SafeArea/Layout/NotificationLabel
@onready var touch_controls: Control = $SafeArea/Layout/TouchControls
@onready var dream_tools: Control = $SafeArea/Layout/TouchControls/DreamTools
@onready var run_button: Control = $SafeArea/Layout/TouchControls/RunButton
@onready var pause_button: Control = $SafeArea/Layout/TouchControls/PauseButton

var _notice_token: int = 0
var force_hidden: bool = false
var fps_label: Label
var fx_toggle_button: Button

func _ready() -> void:
	if dream_tools:
		dream_tools.visible = show_dream_tools
	if run_button:
		# Street uses intuitive one-thumb auto-sprint on full joystick push (no awkward two-finger grip!)
		run_button.visible = false
	if notification_label:
		notification_label.text = ""

	_build_debug_overlay()
	_sync_touch_visibility()

	GameManager.health_changed.connect(update_health)
	GameManager.show_notification.connect(show_notification_text)
	if GameManager.has_signal("device_profile_changed"):
		GameManager.device_profile_changed.connect(func(_idx: int) -> void: _sync_touch_visibility())
	if LocaleManager and LocaleManager.has_signal("language_changed"):
		LocaleManager.language_changed.connect(_on_language_changed)
	_on_language_changed("")
	update_health(GameManager.current_health, GameManager.max_health)

func _on_language_changed(_lang: String) -> void:
	_refresh_fx_button(JuiceManager.fx_enabled if JuiceManager else true)
	if touch_controls:
		var jump_btn := touch_controls.get_node_or_null("JumpButton")
		if jump_btn and "button_text" in jump_btn:
			jump_btn.button_text = tr("TOUCH_JUMP")
			jump_btn.queue_redraw()

func _sync_touch_visibility() -> void:
	if touch_controls:
		touch_controls.visible = GameManager.should_show_touch_controls() if GameManager else OS.has_feature("mobile")

func _build_debug_overlay() -> void:
	if not layout:
		return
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
	fx_toggle_button.text = tr("HUD_FX_ON") if enabled else tr("HUD_FX_OFF")
	var bg := Color(0.16, 0.36, 0.2, 0.85) if enabled else Color(0.32, 0.14, 0.14, 0.85)
	var border := Color(0.55, 0.95, 0.62, 1.0) if enabled else Color(0.95, 0.5, 0.45, 1.0)
	var style := _make_pill_style(bg, border)
	fx_toggle_button.add_theme_stylebox_override("normal", style)
	fx_toggle_button.add_theme_stylebox_override("hover", style)
	fx_toggle_button.add_theme_stylebox_override("pressed", style)
	fx_toggle_button.add_theme_color_override("font_color", Color.WHITE)

func _process(_delta: float) -> void:
	var menu_node := get_tree().get_first_node_in_group("menu") as Control
	var menu_open := menu_node != null and menu_node.visible
	visible = not force_hidden and not menu_open and not GameManager.is_game_over

func update_health(current_hp: int, max_hp: int) -> void:
	if not health_label:
		return
	var text := ""
	for i in range(max_hp):
		text += "♥ " if i < current_hp else "♡ "
	health_label.text = text.strip_edges()

func set_score_text(text: String) -> void:
	if score_label:
		score_label.text = text

func show_notification_text(text: String) -> void:
	if not notification_label:
		return
	_notice_token += 1
	var my_token := _notice_token
	notification_label.text = text
	if text == "":
		return
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(notification_label) and _notice_token == my_token:
		notification_label.text = ""
