extends Node

signal player_name_changed(new_name)
@warning_ignore("unused_signal")
signal portal_opened
signal key_collected(key_id: int, total_keys: int)
signal all_keys_collected
signal show_notification(text: String)
signal health_changed(current_hp: int, max_hp: int)
signal device_profile_changed(profile_idx: int)
signal save_changed
@warning_ignore("unused_signal")
signal camera_shake(intensity: float, duration: float)

var device_profile: int = 0

var player_name: String = "Игрок"
var master_volume: float = 0.9
var music_volume: float = 0.75
var sfx_volume: float = 0.9
var is_fullscreen: bool = false
var is_music_on: bool = true
var language: String = "ru"

var game_started: bool = false
var is_game_over: bool = false
var current_session_id: int = 0

var max_health: int = 3
var current_health: int = 3

var collected_keys: Array[int] = []

var save_data: SaveData = SaveData.new()
var level_catalog: Array[LevelData] = []
var selected_level_id: int = 1

const LEVEL_PATHS: Array[String] = [
	"res://data/levels/level_01.tres",
	"res://data/levels/level_02.tres",
	"res://data/levels/level_03.tres"
]

const DEATH_MESSAGES: Array[String] = [
	"Ещё раз?",
	"Серьёзно?",
	"Бывает.",
	"Ну и зачем?",
	"Попробуй открыть глаза.",
	"И это всё, {name}?",
	"Слабовато, {name}.",
	"Ты это специально, {name}?",
	"Соберись.",
	"Почти получилось.",
	"F",
	"Never gonna give you up"
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_level_catalog()
	load_progress()
	if AudioManager:
		AudioManager.play_menu_music(0.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_progress()

func is_mobile_platform() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")

func should_show_touch_controls() -> bool:
	return is_mobile_platform() or device_profile != 0

func _load_level_catalog() -> void:
	level_catalog.clear()
	for path in LEVEL_PATHS:
		var res := load(path)
		if res is LevelData:
			level_catalog.append(res as LevelData)

func get_level_data_by_id(level_id: int) -> LevelData:
	for lvl in level_catalog:
		if lvl.level_id == level_id:
			return lvl
	if not level_catalog.is_empty():
		return level_catalog[0]
	return null

func get_current_level_data() -> LevelData:
	return get_level_data_by_id(selected_level_id)

func get_highest_unlocked_level() -> int:
	var highest := 1
	if save_data:
		for id in save_data.unlocked_levels:
			if id > highest:
				highest = id
	return clampi(highest, 1, maxi(1, level_catalog.size()))

func load_progress() -> void:
	save_data = SaveSystem.load_save()
	player_name = save_data.player_name
	master_volume = save_data.master_volume
	music_volume = save_data.music_volume
	sfx_volume = save_data.sfx_volume
	is_fullscreen = save_data.is_fullscreen
	is_music_on = save_data.is_music_on
	language = save_data.language
	if LocaleManager:
		LocaleManager.set_language(language, true)
	apply_loaded_settings()
	save_changed.emit()

func save_progress() -> void:
	if not save_data:
		save_data = SaveData.new()
	save_data.player_name = player_name
	save_data.master_volume = master_volume
	save_data.music_volume = music_volume
	save_data.sfx_volume = sfx_volume
	save_data.is_fullscreen = is_fullscreen
	save_data.is_music_on = is_music_on
	save_data.language = language
	SaveSystem.save(save_data)

func set_language(lang_code: String) -> void:
	var clean := lang_code.strip_edges().to_lower()
	if not (clean in ["kk", "ru", "en"]):
		clean = "en"
	language = clean
	if LocaleManager:
		LocaleManager.set_language(language, true)
	save_progress()
	save_changed.emit()

func get_arena_level_title(level_id: int) -> String:
	return tr("LVL_%d_TITLE" % clampi(level_id, 1, 3))

func complete_arena_level(level_id: int, run_score: int) -> bool:
	if not save_data:
		save_data = SaveData.new()
	var prev_best := save_data.get_level_best_score(level_id)
	save_data.record_level_complete(level_id, run_score, maxi(3, level_catalog.size()))
	save_progress()
	save_changed.emit()
	return run_score > prev_best

func reset_all_progress() -> void:
	SaveSystem.delete_save()
	save_data = SaveData.new()
	player_name = save_data.player_name
	master_volume = save_data.master_volume
	music_volume = save_data.music_volume
	sfx_volume = save_data.sfx_volume
	is_fullscreen = save_data.is_fullscreen
	is_music_on = save_data.is_music_on
	save_data.language = language
	selected_level_id = 1
	apply_loaded_settings()
	save_changed.emit()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			set_device_profile(0)
		elif event.keycode == KEY_F2:
			set_device_profile(1)
		elif event.keycode == KEY_F3:
			set_device_profile(2)

func set_device_profile(idx: int) -> void:
	device_profile = idx
	if not is_mobile_platform() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		match idx:
			0:
				DisplayServer.window_set_size(Vector2i(1440, 810))
			1:
				DisplayServer.window_set_size(Vector2i(1560, 720))
			2:
				DisplayServer.window_set_size(Vector2i(1200, 900))
	device_profile_changed.emit(device_profile)

func _reset_runtime_state() -> void:
	current_session_id += 1
	if AdManager and AdManager.has_method("hide_banner"):
		AdManager.hide_banner()
	if JuiceManager:
		JuiceManager.reset_time_scale()
		JuiceManager.set_transition_glitch(false)
	Engine.time_scale = 1.0
	is_game_over = false
	reset_keys()
	reset_health()
	get_tree().paused = false

func restart_game() -> void:
	_reset_runtime_state()
	if AudioManager:
		AudioManager.set_paused_snapshot(false)
		AudioManager.play_level_music(1.0)
	get_tree().reload_current_scene()

func reload_current_level() -> void:
	restart_game()

func save_settings() -> void:
	save_progress()

func load_settings() -> void:
	load_progress()

func apply_loaded_settings() -> void:
	if AudioManager:
		AudioManager.apply_volumes(master_volume, music_volume, sfx_volume, is_music_on)
	if not is_mobile_platform() and DisplayServer.get_name() != "headless":
		if is_fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	player_name_changed.emit(player_name)

func collect_key(key_id: int) -> void:
	if not collected_keys.has(key_id):
		collected_keys.append(key_id)
		if AudioManager:
			AudioManager.play_pickup()
		key_collected.emit(key_id, collected_keys.size())
		if collected_keys.size() == 1:
			show_notification.emit(tr("NOTIF_KEY_1"))
		if collected_keys.size() >= 2:
			show_notification.emit(tr("NOTIF_KEY_2"))
			all_keys_collected.emit()

func has_all_keys() -> bool:
	return collected_keys.size() >= 2

func reset_keys() -> void:
	collected_keys.clear()

func take_damage(amount: int = 1) -> void:
	current_health = clampi(current_health - amount, 0, max_health)
	health_changed.emit(current_health, max_health)
	if current_health <= 0:
		trigger_death()

func reset_health() -> void:
	current_health = max_health
	health_changed.emit(current_health, max_health)

func get_death_message() -> String:
	var idx := randi() % 6
	var msg := tr("DEATH_MSG_%d" % idx)
	return msg.replace("{name}", player_name)

func trigger_death() -> void:
	if is_game_over:
		return
	is_game_over = true
	if AudioManager:
		AudioManager.play_death()

	var current_scene := get_tree().current_scene
	var hud := current_scene.find_child("MobileHUD", true, false) if current_scene else null
	if hud:
		if "force_hidden" in hud:
			hud.force_hidden = true
		hud.hide()
	var canvas := current_scene.find_child("CanvasLayer", true, false) if current_scene else null
	var crt := canvas.get_node_or_null("ColorRect") if canvas else null

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)

	var label := Label.new()
	label.text = get_death_message()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 44)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	bg.add_child(label)

	if canvas:
		canvas.add_child(bg)
		if crt:
			canvas.move_child(bg, crt.get_index())
	else:
		get_tree().root.add_child(bg)

	var session := current_session_id
	await get_tree().create_timer(1.1, true, false, true).timeout
	if session == current_session_id:
		restart_game()
	if is_instance_valid(bg):
		bg.queue_free()

func load_arena_level(level_id: int) -> void:
	selected_level_id = clampi(level_id, 1, maxi(1, level_catalog.size()))
	load_chapter(load("res://levels/chapter_4/world_4.tscn"))

func load_chapter(scene: PackedScene) -> void:
	if not scene:
		return
	_reset_runtime_state()
	game_started = true
	if AudioManager:
		AudioManager.set_paused_snapshot(false)
		AudioManager.play_level_music(1.0)
	get_tree().change_scene_to_packed(scene)

func load_story_chapter(chapter_key: String, show_lore: bool = true) -> void:
	var eyebrow := ""
	var body := ""
	var action: Callable
	match chapter_key:
		"dream":
			eyebrow = ""
			body = tr("LORE_DREAM")
			action = func() -> void: load_chapter(load("res://levels/dream/world_25d.tscn"))
		"ward_1":
			eyebrow = ""
			body = tr("LORE_WARD1")
			action = func() -> void: load_arena_level(1)
		"street":
			eyebrow = ""
			body = tr("LORE_STREET")
			action = func() -> void: load_chapter(load("res://levels/street/world_3.tscn"))
		"ward_2":
			eyebrow = ""
			body = tr("LORE_WARD2")
			action = func() -> void: load_arena_level(2)
		"ward_3":
			eyebrow = ""
			body = tr("LORE_WARD3")
			action = func() -> void: load_arena_level(3)
		"epilogue":
			eyebrow = ""
			body = tr("LORE_EPILOGUE") % player_name
			action = func() -> void: return_to_main_menu()
		_:
			action = func() -> void: load_arena_level(1)

	if show_lore and LoreScreen and body != "":
		LoreScreen.play_and_transition(eyebrow, body, action)
	else:
		action.call()

func start_new_game() -> void:
	if save_data and save_data.completed_levels.is_empty():
		load_story_chapter("dream", true)
	else:
		var lvl := get_highest_unlocked_level()
		load_story_chapter("ward_%d" % lvl, true)

func return_to_main_menu() -> void:
	_reset_runtime_state()
	game_started = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if AudioManager:
		AudioManager.set_paused_snapshot(false)
		AudioManager.play_menu_music(1.0)
	get_tree().change_scene_to_file("res://levels/dream/world_25d.tscn")
