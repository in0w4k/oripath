extends Control

const PRIVACY_POLICY_URL: String = "https://in0w4k.github.io/oripath/privacy.html"

@onready var menu_tab_btn: Button = $MenuButton
@onready var settings_tab_btn: Button = $SettingsButton
@onready var chapters_tab_btn: Button = $ChaptersButton

@onready var start_button: Button = $MenuContent/StartButton
@onready var restart_button: Button = $MenuContent/RestartButton
@onready var quit_button: Button = $MenuContent/QuitButton

@onready var master_label: Label = $SettingsContent/LabelInput2
@onready var volume_slider: HSlider = $SettingsContent/VolumeSlider
@onready var music_label: Label = $SettingsContent/MusicLabel
@onready var music_slider: HSlider = $SettingsContent/MusicSlider
@onready var sfx_label: Label = $SettingsContent/SfxLabel
@onready var sfx_slider: HSlider = $SettingsContent/SfxSlider
@onready var fullscreen_check: CheckBox = $SettingsContent/FullscreenCheck
@onready var music_check: CheckBox = $SettingsContent/MusicCheck
@onready var settings_content: VBoxContainer = $SettingsContent
@onready var chapters_content: VBoxContainer = $ChaptersContent

var best_score_label: Label
var level_buttons: Array[Button] = []
var lang_buttons: Dictionary = {}
var lang_label: Label
var privacy_policy_btn: Button
var privacy_options_btn: Button
var reset_button: Button
var confirm_overlay: ColorRect
var confirm_title_label: Label
var confirm_info_label: Label
var cancel_reset_btn: Button
var delete_reset_btn: Button
var _last_sfx_preview_ms: int = 0
var _active_tab: String = "menu"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	start_button.pressed.connect(on_start_pressed)
	restart_button.pressed.connect(on_restart_pressed)
	quit_button.pressed.connect(on_quit_pressed)

	_style_main_buttons()
	_build_language_ui()
	_build_privacy_and_reset_ui()
	_build_level_select_ui()

	volume_slider.value_changed.connect(on_master_volume_changed)
	music_slider.value_changed.connect(on_music_volume_changed)
	sfx_slider.value_changed.connect(on_sfx_volume_changed)
	sfx_slider.drag_ended.connect(on_sfx_drag_ended)
	fullscreen_check.toggled.connect(on_fullscreen_changed)
	music_check.toggled.connect(on_music_changed)

	if GameManager and GameManager.has_signal("save_changed"):
		GameManager.save_changed.connect(_on_save_changed)
	if LocaleManager and LocaleManager.has_signal("language_changed"):
		LocaleManager.language_changed.connect(_on_language_changed)

	_apply_localized_texts()

	if not GameManager.game_started:
		open_menu()
	else:
		hide()

	$AnimationPlayer.play("menu_idle")

func _play_ui_click() -> void:
	if AudioManager:
		AudioManager.play_ui_click()

func _style_ink_button(btn: Button, inverted: bool = false, font_sz: int = 24) -> void:
	if not btn:
		return
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_sz)
	if inverted:
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color.BLACK)
		btn.add_theme_color_override("font_pressed_color", Color.BLACK)
		btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.06, 0.06, 0.07, 0.96), Color.BLACK))
		btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.95, 0.95, 0.94, 1.0), Color.BLACK))
		btn.add_theme_stylebox_override("pressed", _make_button_style(Color(0.82, 0.82, 0.82, 1.0), Color.BLACK))
	else:
		btn.add_theme_color_override("font_color", Color.BLACK)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.97, 0.97, 0.96, 0.96), Color.BLACK))
		btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.08, 0.08, 0.09, 1.0), Color.BLACK))
		btn.add_theme_stylebox_override("pressed", _make_button_style(Color(0.02, 0.02, 0.03, 1.0), Color.BLACK))

func _style_main_buttons() -> void:
	_style_ink_button(start_button, true, 28)
	_style_ink_button(restart_button, false, 26)
	_style_ink_button(quit_button, false, 26)
	_style_tab_buttons()

func _style_tab_buttons() -> void:
	_style_ink_button(menu_tab_btn, _active_tab == "menu", 16)
	_style_ink_button(settings_tab_btn, _active_tab == "settings", 16)
	_style_ink_button(chapters_tab_btn, _active_tab == "chapters", 16)

func _build_language_ui() -> void:
	var row := HBoxContainer.new()
	row.name = "LanguageRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	settings_content.add_child(row)
	settings_content.move_child(row, 0)

	lang_label = Label.new()
	lang_label.add_theme_color_override("font_color", Color.BLACK)
	lang_label.add_theme_font_size_override("font_size", 18)
	lang_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lang_label)

	var langs := [
		{"code": "kk", "label": "ҚАЗ"},
		{"code": "ru", "label": "РУС"},
		{"code": "en", "label": "ENG"},
	]
	for item in langs:
		var code: String = item["code"]
		var btn := Button.new()
		btn.name = "LangBtn_%s" % code
		btn.text = item["label"]
		btn.custom_minimum_size = Vector2(76, 34)
		btn.pressed.connect(func() -> void: _on_select_language(code))
		row.add_child(btn)
		lang_buttons[code] = btn

func _on_select_language(code: String) -> void:
	_play_ui_click()
	if GameManager and GameManager.has_method("set_language"):
		GameManager.set_language(code)
	elif LocaleManager:
		LocaleManager.set_language(code, true)
	_apply_localized_texts()

func _on_language_changed(_locale_code: String) -> void:
	_apply_localized_texts()

func _apply_localized_texts() -> void:
	if menu_tab_btn:
		menu_tab_btn.text = tr("TAB_MENU")
	if settings_tab_btn:
		settings_tab_btn.text = tr("TAB_SETTINGS")
	if chapters_tab_btn:
		chapters_tab_btn.text = tr("TAB_CHAPTERS")
	if lang_label:
		lang_label.text = tr("SET_LANGUAGE") + ":"
	if fullscreen_check:
		fullscreen_check.text = tr("SET_FULLSCREEN")
	if music_check:
		music_check.text = tr("SET_MUSIC_ON")
	if privacy_policy_btn:
		privacy_policy_btn.text = tr("SET_PRIVACY_POLICY")
	if privacy_options_btn:
		privacy_options_btn.text = tr("SET_PRIVACY_OPTIONS")
	if reset_button:
		reset_button.text = tr("SET_RESET")
	if confirm_title_label:
		confirm_title_label.text = tr("RESET_TITLE")
	if cancel_reset_btn:
		cancel_reset_btn.text = tr("BTN_CANCEL")
	if delete_reset_btn:
		delete_reset_btn.text = tr("BTN_DELETE")

	var cur_lang := LocaleManager.get_language() if LocaleManager else GameManager.language
	for code in lang_buttons.keys():
		var b := lang_buttons[code] as Button
		_style_ink_button(b, code == cur_lang, 16)

	update_menu()
	_sync_settings_ui()
	_refresh_level_select()

func _format_vol_label(title: String, linear_val: float) -> String:
	var clamped := clampf(linear_val, 0.0001, 1.0)
	var pct := int(round(clamped * 100.0)) if clamped > 0.001 else 0
	var db_val := AudioManager.linear_to_mixer_db(clamped)
	var db_str := "0.0 dB" if db_val >= -0.05 else ("−%.1f dB" % absf(db_val))
	return "%s: %d%% (%s)" % [title, pct, db_str]

func _on_save_changed() -> void:
	_sync_settings_ui()
	_refresh_level_select()

func _sync_settings_ui() -> void:
	volume_slider.set_value_no_signal(clampf(GameManager.master_volume, 0.0001, 1.0))
	music_slider.set_value_no_signal(clampf(GameManager.music_volume, 0.0001, 1.0))
	sfx_slider.set_value_no_signal(clampf(GameManager.sfx_volume, 0.0001, 1.0))
	master_label.text = _format_vol_label(tr("SET_MASTER"), GameManager.master_volume)
	music_label.text = _format_vol_label(tr("SET_MUSIC"), GameManager.music_volume)
	sfx_label.text = _format_vol_label(tr("SET_SFX"), GameManager.sfx_volume)
	fullscreen_check.set_pressed_no_signal(GameManager.is_fullscreen)
	fullscreen_check.visible = not (GameManager and GameManager.is_mobile_platform())
	music_check.set_pressed_no_signal(GameManager.is_music_on)

func _make_button_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = border_col
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_right = 6
	sb.corner_radius_bottom_left = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb

func _build_privacy_and_reset_ui() -> void:
	var priv_row := HBoxContainer.new()
	priv_row.name = "PrivacyRow"
	priv_row.alignment = BoxContainer.ALIGNMENT_CENTER
	priv_row.add_theme_constant_override("separation", 8)
	settings_content.add_child(priv_row)

	privacy_policy_btn = Button.new()
	privacy_policy_btn.name = "PrivacyPolicyButton"
	privacy_policy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_ink_button(privacy_policy_btn, false, 14)
	privacy_policy_btn.pressed.connect(_on_privacy_policy_pressed)
	priv_row.add_child(privacy_policy_btn)

	privacy_options_btn = Button.new()
	privacy_options_btn.name = "PrivacyOptionsButton"
	privacy_options_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_ink_button(privacy_options_btn, false, 14)
	privacy_options_btn.pressed.connect(_on_privacy_options_pressed)
	priv_row.add_child(privacy_options_btn)

	reset_button = Button.new()
	reset_button.name = "ResetProgressButton"
	reset_button.focus_mode = Control.FOCUS_NONE
	reset_button.add_theme_font_size_override("font_size", 16)
	reset_button.add_theme_color_override("font_color", Color.WHITE)
	reset_button.add_theme_color_override("font_hover_color", Color.WHITE)
	reset_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	reset_button.add_theme_stylebox_override("normal", _make_button_style(Color(0.75, 0.16, 0.14, 1.0), Color.BLACK))
	reset_button.add_theme_stylebox_override("hover", _make_button_style(Color(0.88, 0.22, 0.18, 1.0), Color.BLACK))
	reset_button.add_theme_stylebox_override("pressed", _make_button_style(Color(0.55, 0.1, 0.1, 1.0), Color.BLACK))
	reset_button.pressed.connect(_on_reset_button_pressed)
	settings_content.add_child(reset_button)

	confirm_overlay = ColorRect.new()
	confirm_overlay.name = "ConfirmResetOverlay"
	confirm_overlay.color = Color(0.0, 0.0, 0.0, 0.72)
	confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_overlay.visible = false
	add_child(confirm_overlay)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(440, 210)
	panel.add_theme_stylebox_override("panel", _make_button_style(Color(0.97, 0.96, 0.94, 1.0), Color.BLACK))
	confirm_overlay.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	confirm_title_label = Label.new()
	confirm_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_title_label.add_theme_font_size_override("font_size", 24)
	confirm_title_label.add_theme_color_override("font_color", Color.BLACK)
	box.add_child(confirm_title_label)

	confirm_info_label = Label.new()
	confirm_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_info_label.add_theme_font_size_override("font_size", 17)
	confirm_info_label.add_theme_color_override("font_color", Color(0.2, 0.2, 0.2, 1.0))
	box.add_child(confirm_info_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)
	box.add_child(btn_row)

	cancel_reset_btn = Button.new()
	cancel_reset_btn.name = "CancelResetButton"
	cancel_reset_btn.custom_minimum_size = Vector2(150, 44)
	_style_ink_button(cancel_reset_btn, true, 18)
	cancel_reset_btn.pressed.connect(_on_cancel_reset_pressed)
	btn_row.add_child(cancel_reset_btn)

	delete_reset_btn = Button.new()
	delete_reset_btn.name = "ConfirmDeleteButton"
	delete_reset_btn.custom_minimum_size = Vector2(150, 44)
	delete_reset_btn.focus_mode = Control.FOCUS_NONE
	delete_reset_btn.add_theme_font_size_override("font_size", 18)
	delete_reset_btn.add_theme_color_override("font_color", Color.WHITE)
	delete_reset_btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.78, 0.16, 0.14, 1.0), Color.BLACK))
	delete_reset_btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.9, 0.22, 0.18, 1.0), Color.BLACK))
	delete_reset_btn.pressed.connect(_on_confirm_delete_pressed)
	btn_row.add_child(delete_reset_btn)

func _on_privacy_policy_pressed() -> void:
	_play_ui_click()
	OS.shell_open(PRIVACY_POLICY_URL)

func _on_privacy_options_pressed() -> void:
	_play_ui_click()
	var ad_mgr := get_node_or_null("/root/AdManager")
	if ad_mgr and ad_mgr.has_method("show_privacy_options"):
		ad_mgr.show_privacy_options()

func _on_reset_button_pressed() -> void:
	_play_ui_click()
	if not confirm_overlay:
		return
	var best := GameManager.save_data.best_score if GameManager.save_data else 0
	var unlocked_cnt := GameManager.save_data.unlocked_levels.size() if GameManager.save_data else 1
	var total_cnt := maxi(3, GameManager.level_catalog.size())
	confirm_info_label.text = tr("RESET_INFO") % [best, unlocked_cnt, total_cnt]
	confirm_overlay.visible = true

func _on_cancel_reset_pressed() -> void:
	_play_ui_click()
	if confirm_overlay:
		confirm_overlay.visible = false

func _on_confirm_delete_pressed() -> void:
	_play_ui_click()
	if confirm_overlay:
		confirm_overlay.visible = false
	GameManager.reset_all_progress()
	_apply_localized_texts()
	if GameManager.game_started:
		GameManager.return_to_main_menu()

func _build_level_select_ui() -> void:
	chapters_content.offset_left = -235.0
	chapters_content.offset_right = 235.0
	chapters_content.offset_top = -185.0
	chapters_content.offset_bottom = 185.0
	chapters_content.add_theme_constant_override("separation", 8)

	for child in chapters_content.get_children():
		child.queue_free()

	best_score_label = Label.new()
	best_score_label.name = "BestScoreLabel"
	best_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	best_score_label.add_theme_font_size_override("font_size", 20)
	best_score_label.add_theme_color_override("font_color", Color.BLACK)
	chapters_content.add_child(best_score_label)

	level_buttons.clear()
	var story_entries: Array[Dictionary] = [
		{"key": "dream", "tr_key": "CH_DREAM", "arena_id": 0},
		{"key": "ward_1", "tr_key": "CH_WARD1", "arena_id": 1},
		{"key": "street", "tr_key": "CH_STREET", "arena_id": 0},
		{"key": "ward_2", "tr_key": "CH_WARD2", "arena_id": 2},
		{"key": "ward_3", "tr_key": "CH_WARD3", "arena_id": 3}
	]
	for entry in story_entries:
		var btn := Button.new()
		btn.name = "ChapterButton_%s" % String(entry["key"])
		btn.custom_minimum_size = Vector2(440, 44)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 17)
		btn.add_theme_color_override("font_color", Color.BLACK)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.42, 0.42, 1.0))
		btn.add_theme_stylebox_override("normal", _make_button_style(Color(1.0, 1.0, 1.0, 0.92), Color.BLACK))
		btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.12, 0.12, 0.12, 1.0), Color.BLACK))
		btn.add_theme_stylebox_override("pressed", _make_button_style(Color(0.05, 0.05, 0.05, 1.0), Color.BLACK))
		btn.add_theme_stylebox_override("disabled", _make_button_style(Color(0.8, 0.8, 0.8, 0.72), Color(0.45, 0.45, 0.45, 1.0)))
		btn.set_meta("chapter_key", String(entry["key"]))
		btn.set_meta("tr_key", String(entry["tr_key"]))
		btn.set_meta("arena_id", int(entry["arena_id"]))
		var key_copy := String(entry["key"])
		var arena_id_copy := int(entry["arena_id"])
		btn.pressed.connect(func() -> void: _on_story_chapter_selected(key_copy, arena_id_copy))
		chapters_content.add_child(btn)
		level_buttons.append(btn)

	_refresh_level_select()

func _refresh_level_select() -> void:
	if not GameManager or not GameManager.save_data:
		return
	var sd: SaveData = GameManager.save_data
	if best_score_label:
		best_score_label.text = tr("BEST_SCORE") % [sd.best_score, GameManager.player_name]

	for btn in level_buttons:
		var tr_key: String = String(btn.get_meta("tr_key", ""))
		var base_label: String = tr(tr_key)
		var arena_id: int = int(btn.get_meta("arena_id", 0))
		if arena_id <= 0:
			btn.disabled = false
			btn.text = base_label
			continue
		var unlocked := sd.is_level_unlocked(arena_id)
		var completed := sd.is_level_completed(arena_id)
		btn.disabled = not unlocked
		if not unlocked:
			btn.text = "× " + base_label
		elif completed:
			var lvl_best := sd.get_level_best_score(arena_id)
			btn.text = "✓ %s (%d)" % [base_label, lvl_best]
		else:
			btn.text = base_label

func _on_story_chapter_selected(chapter_key: String, arena_id: int) -> void:
	if arena_id > 0 and not GameManager.save_data.is_level_unlocked(arena_id):
		return
	_play_ui_click()
	close_menu()
	GameManager.load_story_chapter(chapter_key, true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if confirm_overlay and confirm_overlay.visible:
			_play_ui_click()
			confirm_overlay.visible = false
			get_viewport().set_input_as_handled()
			return
		if visible:
			if GameManager.game_started:
				_play_ui_click()
				close_menu()
		elif not GameManager.is_game_over:
			_play_ui_click()
			open_menu()
		get_viewport().set_input_as_handled()

func on_start_pressed() -> void:
	_play_ui_click()
	if GameManager.game_started:
		close_menu()
	else:
		show_name_prompt()

func on_restart_pressed() -> void:
	_play_ui_click()
	close_menu()
	GameManager.restart_game()

func on_quit_pressed() -> void:
	_play_ui_click()
	GameManager.save_progress()
	get_tree().quit()

func open_menu() -> void:
	_show_menu_tab()
	_apply_localized_texts()
	show()
	if JuiceManager:
		JuiceManager.reset_time_scale()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ad_mgr := get_node_or_null("/root/AdManager")
	if ad_mgr and ad_mgr.has_method("show_banner"):
		ad_mgr.show_banner()
	if AudioManager:
		if GameManager.game_started:
			AudioManager.set_paused_snapshot(true)
		else:
			AudioManager.set_paused_snapshot(false)
			AudioManager.play_menu_music(1.0)

func close_menu() -> void:
	if confirm_overlay:
		confirm_overlay.visible = false
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ad_mgr := get_node_or_null("/root/AdManager")
	if ad_mgr and ad_mgr.has_method("hide_banner"):
		ad_mgr.hide_banner()
	if AudioManager:
		AudioManager.set_paused_snapshot(false)

func update_menu() -> void:
	if GameManager.game_started:
		start_button.text = tr("BTN_CONTINUE")
		restart_button.text = tr("BTN_RESTART")
		restart_button.visible = true
	else:
		start_button.text = tr("BTN_PLAY")
		restart_button.visible = false
	quit_button.text = tr("BTN_QUIT")

func on_name_changed(new_name: String) -> void:
	GameManager.player_name = new_name.strip_edges()
	GameManager.player_name_changed.emit(GameManager.player_name)
	GameManager.save_settings()

func on_master_volume_changed(value: float) -> void:
	var norm_val := clampf(value, 0.0001, 1.0)
	GameManager.master_volume = norm_val
	master_label.text = _format_vol_label(tr("SET_MASTER"), norm_val)
	if AudioManager:
		AudioManager.set_bus_volume_linear(AudioManager.BUS_MASTER, norm_val)
	GameManager.save_settings()

func on_music_volume_changed(value: float) -> void:
	var norm_val := clampf(value, 0.0001, 1.0)
	GameManager.music_volume = norm_val
	music_label.text = _format_vol_label(tr("SET_MUSIC"), norm_val)
	if AudioManager:
		AudioManager.set_bus_volume_linear(AudioManager.BUS_MUSIC, norm_val)
	GameManager.save_settings()

func on_sfx_volume_changed(value: float) -> void:
	var norm_val := clampf(value, 0.0001, 1.0)
	GameManager.sfx_volume = norm_val
	sfx_label.text = _format_vol_label(tr("SET_SFX"), norm_val)
	if AudioManager:
		AudioManager.set_bus_volume_linear(AudioManager.BUS_SFX, norm_val)
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_sfx_preview_ms >= 180:
			_last_sfx_preview_ms = now_ms
			AudioManager.play_pickup()
	GameManager.save_settings()

func on_sfx_drag_ended(value_changed: bool) -> void:
	if value_changed and AudioManager:
		AudioManager.play_pickup()

func on_fullscreen_changed(checked: bool) -> void:
	_play_ui_click()
	GameManager.is_fullscreen = checked
	if not (GameManager and GameManager.is_mobile_platform()) and DisplayServer.get_name() != "headless":
		if checked:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	GameManager.save_settings()

func on_music_changed(checked: bool) -> void:
	_play_ui_click()
	GameManager.is_music_on = checked
	if AudioManager:
		AudioManager.set_music_enabled(checked)
	GameManager.save_settings()

func on_chapter_selected(scene: PackedScene) -> void:
	_play_ui_click()
	close_menu()
	GameManager.load_chapter(scene)

func show_name_prompt() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	bg.add_child(vbox)

	var prompt_label := Label.new()
	prompt_label.text = tr("PROMPT_NAME_TITLE")
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 42)
	prompt_label.visible_characters = 0
	vbox.add_child(prompt_label)

	var default_names := ["Игрок", "Player", "Ойыншы"]
	var input := LineEdit.new()
	input.custom_minimum_size = Vector2(340, 52)
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.placeholder_text = tr("PROMPT_NAME_PLACEHOLDER")
	input.text = GameManager.player_name if not (GameManager.player_name in default_names) else ""
	input.max_length = 16
	input.add_theme_font_size_override("font_size", 28)
	input.modulate.a = 0.0
	vbox.add_child(input)

	var hint := Button.new()
	hint.text = tr("PROMPT_NAME_HINT")
	hint.flat = true
	hint.add_theme_font_size_override("font_size", 20)
	hint.modulate = Color(1, 1, 1, 0.0)
	vbox.add_child(hint)

	for i in range(prompt_label.text.length()):
		if not is_instance_valid(prompt_label):
			return
		prompt_label.visible_characters = i + 1
		await get_tree().create_timer(0.055, true, false, true).timeout

	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(input, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(hint, "modulate:a", 0.75, 0.3)
	input.grab_focus()

	var submit_fn := func(entered_text: String):
		_play_ui_click()
		var clean_name := entered_text.strip_edges()
		if clean_name != "":
			GameManager.player_name = clean_name
		else:
			GameManager.player_name = tr("DEFAULT_PLAYER_NAME")
		GameManager.player_name_changed.emit(GameManager.player_name)
		GameManager.save_settings()
		if is_instance_valid(bg):
			bg.queue_free()
		close_menu()
		GameManager.start_new_game()

	input.text_submitted.connect(submit_fn)
	hint.pressed.connect(func(): submit_fn.call(input.text))

func _show_menu_tab() -> void:
	_active_tab = "menu"
	_style_tab_buttons()
	$AnimationPlayer.play("menu_idle")
	$SettingsContent.hide()
	$ChaptersContent.hide()
	$MenuContent.show()

func _on_menu_button_pressed() -> void:
	_play_ui_click()
	_show_menu_tab()

func _on_settings_button_pressed() -> void:
	_play_ui_click()
	_active_tab = "settings"
	_style_tab_buttons()
	$AnimationPlayer.play("settings_idle")
	$MenuContent.hide()
	$ChaptersContent.hide()
	_sync_settings_ui()
	$SettingsContent.show()

func _on_chapters_button_pressed() -> void:
	_play_ui_click()
	_active_tab = "chapters"
	_style_tab_buttons()
	$AnimationPlayer.play("chapters_idle")
	$MenuContent.hide()
	$SettingsContent.hide()
	_refresh_level_select()
	$ChaptersContent.show()
