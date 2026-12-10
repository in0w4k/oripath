extends Node3D

signal time_updated(seconds_left: float)

@export var fallback_level_data: LevelData

@onready var spawner: Node3D = $Spawner
@onready var white_door: Area3D = $WhiteDoor
@onready var door_hint: Label3D = get_node_or_null("DoorHint")
@onready var exit_area: Area3D = $WhiteDoor/ExitArea
@onready var survival_timer: Timer = $SurvivalTimer
@onready var player: CharacterBody3D = $Player4
@onready var initial_enemies_root: Node3D = $InitialEnemies
@onready var initial_pickups_root: Node3D = $InitialPickups
@onready var lights_root: Node3D = get_node_or_null("Room/Lights")
@onready var ward_layouts_root: Node3D = get_node_or_null("Room/WardLayouts")
@onready var world_env: WorldEnvironment = get_node_or_null("WorldEnvironment")
var flicker_lamp: Node3D = null

const SNOWBALL_SCENE: PackedScene = preload("res://levels/chapter_4/snowball_projectile.tscn")
const UI_FONT: Font = preload("res://assets/fonts/OriPathUI.ttf")

var level_data: LevelData
var snowball_pool: ObjectPool = null
var _snowball_pool_root: Node3D = null
var is_ending: bool = false
var is_player_down: bool = false
var has_revived_this_run: bool = false
var door_opened: bool = false
var kills: int = 0
var run_score: int = 0

var _flicker_timer: float = 2.8
var _saved_time_left: float = 0.0

func _ready() -> void:
	if GameManager and GameManager.has_method("get_current_level_data"):
		level_data = GameManager.get_current_level_data()
	if not level_data:
		level_data = fallback_level_data

	if door_hint:
		door_hint.font = UI_FONT
		door_hint.text = tr("DOOR_HINT_3D")
		door_hint.visible = false
	if LocaleManager and LocaleManager.has_signal("language_changed"):
		LocaleManager.language_changed.connect(_on_language_changed)

	if white_door:
		white_door.player_entered_door.connect(on_door_entered)

	exit_area.monitoring = false
	exit_area.body_entered.connect(_on_exit_area_body_entered)

	var hud := player.get_node_or_null("CanvasLayer") if player else null
	if hud:
		if hud.has_method("_on_time_updated"):
			time_updated.connect(hud._on_time_updated)
		if hud.has_signal("retry_requested"):
			hud.retry_requested.connect(_on_retry_requested)
		if hud.has_signal("next_level_requested"):
			hud.next_level_requested.connect(_on_next_level_requested)
		if hud.has_signal("menu_requested"):
			hud.menu_requested.connect(_on_menu_requested)
		if hud.has_signal("revive_requested"):
			hud.revive_requested.connect(_on_revive_requested)

	var player_health := player.get_node_or_null("Health") if player else null
	if player_health and player_health.has_signal("died"):
		player_health.died.connect(_on_player_died)

	if AudioManager:
		AudioManager.set_paused_snapshot(false)
		AudioManager.play_level_music(1.0)
	if JuiceManager:
		JuiceManager.apply_post_process_to_scene(self)
		JuiceManager.spawn_ambient_atmosphere(self, Vector3(0.0, 2.0, 0.0), Vector3(13.5, 1.8, 13.5), 24)

	_init_snowball_pool()
	_load_from_level_data()

func _init_snowball_pool() -> void:
	if snowball_pool != null:
		return
	_snowball_pool_root = Node3D.new()
	_snowball_pool_root.name = "SnowballPool"
	add_child(_snowball_pool_root)
	snowball_pool = ObjectPool.new(_create_pooled_snowball, _snowball_pool_root, 0, 32)
	snowball_pool.prewarm(16)

func _create_pooled_snowball() -> Node:
	var sb := SNOWBALL_SCENE.instantiate()
	if sb.has_method("set_owner_pool"):
		sb.set_owner_pool(snowball_pool)
	return sb

func _load_from_level_data() -> void:
	if not level_data:
		return

	_activate_ward_layout(level_data.level_id)

	var p_health := player.get_node_or_null("Health") if player else null
	if p_health and p_health.has_method("grant_spawn_protection"):
		p_health.grant_spawn_protection(3.0)

	if spawner and spawner.has_method("set_layout_id"):
		spawner.set_layout_id(level_data.level_id)

	if lights_root:
		for c in lights_root.get_children():
			if c is OmniLight3D:
				(c as OmniLight3D).light_energy *= level_data.light_energy_scale

	if world_env and world_env.environment:
		var env := world_env.environment
		if level_data.level_id == 1:
			env.fog_density = 0.017
			env.fog_light_color = Color(0.065, 0.072, 0.088, 1.0)
		elif level_data.level_id == 2:
			env.fog_density = 0.025
			env.fog_light_color = Color(0.05, 0.062, 0.085, 1.0)
		elif level_data.level_id >= 3:
			env.fog_density = 0.033
			env.fog_light_color = Color(0.035, 0.04, 0.058, 1.0)

	for c in initial_enemies_root.get_children():
		c.queue_free()
	for c in initial_pickups_root.get_children():
		c.queue_free()

	var enemy_count := mini(level_data.initial_enemy_scenes.size(), level_data.initial_enemy_positions.size())
	for i in range(enemy_count):
		var scene := level_data.initial_enemy_scenes[i]
		if not scene:
			continue
		var pos := level_data.initial_enemy_positions[i]
		var inst := scene.instantiate()
		if spawner and spawner.has_method("assign_patrol_route"):
			spawner.assign_patrol_route(inst, pos)
		if inst is Node3D:
			(inst as Node3D).position = pos
		initial_enemies_root.add_child(inst)
		if inst is Node3D:
			(inst as Node3D).global_position = pos

	var pickup_count := mini(level_data.initial_pickup_scenes.size(), level_data.initial_pickup_positions.size())
	for i in range(pickup_count):
		var p_scene := level_data.initial_pickup_scenes[i]
		if not p_scene:
			continue
		var p_pos := level_data.initial_pickup_positions[i]
		var p_inst := p_scene.instantiate()
		if p_inst is Node3D:
			(p_inst as Node3D).position = p_pos
		initial_pickups_root.add_child(p_inst)
		if p_inst is Node3D:
			(p_inst as Node3D).global_position = p_pos

	if spawner and spawner.has_method("configure_from_level"):
		spawner.configure_from_level(level_data)

	survival_timer.wait_time = level_data.time_limit
	survival_timer.one_shot = true
	if not survival_timer.timeout.is_connected(_on_survival_timer_timeout):
		survival_timer.timeout.connect(_on_survival_timer_timeout)
	survival_timer.start()

	var hud := player.get_node_or_null("CanvasLayer") if player else null
	if hud and hud.has_method("setup_level_hud"):
		hud.setup_level_hud(_get_level_title(), _get_goal_text(), run_score)

func _on_language_changed(_lang: String) -> void:
	if door_hint:
		door_hint.text = tr("DOOR_HINT_3D")
	var hud := player.get_node_or_null("CanvasLayer") if player else null
	if hud and hud.has_method("update_goal") and level_data:
		hud.update_goal(_get_level_title(), _get_goal_text())

func _get_level_title() -> String:
	if not level_data:
		return tr("LVL_1_TITLE")
	return tr("LVL_%d_TITLE" % clampi(level_data.level_id, 1, 3))

func _activate_ward_layout(level_id: int) -> void:
	var id := clampi(level_id, 1, 3)
	if ward_layouts_root:
		var target_name := "LayoutWard%d" % id
		for child in ward_layouts_root.get_children():
			if child.name == target_name:
				if child is Node3D:
					(child as Node3D).visible = true
				_disable_shadows_recursive(child)
				flicker_lamp = child.find_child("FlickerLamp", true, false) as Node3D
			else:
				child.queue_free()

	# Align Exit Door, Player Start, and Center Light to each architecture's unique geometry
	var door_z := -12.72
	var player_pos := Vector3(0.0, 0.72, 7.5)
	var light_pos := Vector3(0.0, 3.55, 0.0)
	if id == 2:
		door_z = -14.72
		player_pos = Vector3(0.0, 0.72, 11.5)
		light_pos = Vector3(0.0, 3.25, 0.0)
	elif id == 3:
		door_z = -12.72
		player_pos = Vector3(0.0, 0.72, 9.2)
		light_pos = Vector3(0.0, 2.95, -1.5)

	if white_door:
		white_door.position = Vector3(0.0, 1.5, door_z)
	if door_hint:
		door_hint.position = Vector3(0.0, 3.76, door_z + 0.22)
	if player:
		player.position = player_pos
		player.rotation = Vector3.ZERO
	if lights_root:
		var main_light := lights_root.get_node_or_null("OmniLightCenter") as OmniLight3D
		if main_light:
			main_light.position = light_pos

func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)

func _get_goal_text() -> String:
	if not level_data:
		return ""
	if door_opened:
		return tr("GOAL_GO_DOOR")
	if level_data.goal_type == LevelData.GoalType.ELIMINATE:
		return tr("GOAL_ELIMINATE") % [kills, level_data.goal_kills]
	return tr("GOAL_SURVIVE")

func _process(delta: float) -> void:
	if flicker_lamp:
		if JuiceManager and JuiceManager.fx_enabled:
			_flicker_timer -= delta
			if _flicker_timer <= 0.0:
				flicker_lamp.visible = not flicker_lamp.visible
				_flicker_timer = randf_range(0.05, 0.14) if not flicker_lamp.visible else randf_range(2.2, 5.4)
		else:
			flicker_lamp.visible = true

	if is_ending or is_player_down:
		return
	if not survival_timer.is_stopped():
		time_updated.emit(survival_timer.time_left)
	if door_opened and player and white_door:
		var hud := player.get_node_or_null("CanvasLayer")
		if hud and hud.has_method("update_door_compass"):
			hud.update_door_compass(player.global_position, -player.global_transform.basis.z, white_door.global_position)

func on_enemy_killed(points: int) -> void:
	if is_ending or is_player_down or not level_data:
		return
	kills += 1
	run_score += points
	var hud := player.get_node_or_null("CanvasLayer") if player else null
	if hud and hud.has_method("update_score"):
		hud.update_score(run_score)
	if hud and hud.has_method("update_goal"):
		hud.update_goal(_get_level_title(), _get_goal_text())

	if level_data.goal_type == LevelData.GoalType.ELIMINATE and not door_opened:
		if kills >= level_data.goal_kills:
			_open_exit_door()

func _on_player_died() -> void:
	if is_ending or is_player_down:
		return
	is_player_down = true
	if GameManager:
		GameManager.is_game_over = true
	_saved_time_left = survival_timer.time_left
	survival_timer.stop()
	if JuiceManager:
		JuiceManager.reset_time_scale()
	if spawner and spawner.has_method("stop_spawning"):
		spawner.stop_spawning()
	_freeze_combat_for_death(true)
	if player and player.has_method("set_input_locked"):
		player.set_input_locked(true)

	var hud := player.get_node_or_null("CanvasLayer") if player else null
	var quote := GameManager.get_death_message() if GameManager else "ВЫ ПОГИБЛИ"
	var offer_revive := (not has_revived_this_run) and AdManager != null and AdManager.can_show_rewarded()
	if hud and hud.has_method("show_death_screen"):
		hud.show_death_screen(quote, kills, run_score, offer_revive)

func _on_revive_requested() -> void:
	if not is_player_down or is_ending or has_revived_this_run:
		return
	if AdManager and AdManager.can_show_rewarded():
		# Revive is granted STRICTLY inside AdManager's rewarded_ad_user_earned_reward callback.
		AdManager.show_rewarded_revive(revive_player, _on_revive_cancelled)

func _on_revive_cancelled() -> void:
	if is_player_down and AdManager and AdManager.has_method("show_banner"):
		AdManager.show_banner()

func _freeze_combat_for_death(frozen: bool) -> void:
	if frozen:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.has_method("_stop_enemy_audio"):
				enemy._stop_enemy_audio()
	get_tree().paused = frozen
	if AudioManager:
		AudioManager.set_paused_snapshot(frozen)

func revive_player() -> void:
	if not is_player_down or is_ending:
		return
	is_player_down = false
	has_revived_this_run = true
	if GameManager:
		GameManager.is_game_over = false
	# Clear any frozen projectiles before unpausing so the player never takes instant hit
	if snowball_pool != null:
		snowball_pool.release_all()
	for child in get_children():
		if child is Area3D and child.get_script() and "snowball_projectile" in String(child.get_script().resource_path):
			child.queue_free()
	_freeze_combat_for_death(false)

	var hud := player.get_node_or_null("CanvasLayer") if player else null
	if hud and hud.has_method("hide_end_overlays"):
		hud.hide_end_overlays()

	if is_instance_valid(player):
		var player_health := player.get_node_or_null("Health")
		if player_health and player_health.has_method("revive"):
			player_health.revive(1, 2.5)
		var weapon := player.get_node_or_null("Weapon")
		if weapon and "current_ammo" in weapon and "reserve_ammo" in weapon and weapon.has_method("add_ammo"):
			if int(weapon.current_ammo) + int(weapon.reserve_ammo) < 4:
				weapon.add_ammo(8)
		var p_pos := player.global_position
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy is Node3D:
				var e3 := enemy as Node3D
				var away := Vector3(e3.global_position.x - p_pos.x, 0.0, e3.global_position.z - p_pos.z)
				if away.length() < 5.0:
					var push_dir := away.normalized() if away.length() > 0.05 else Vector3.BACK
					var nx := clampf(p_pos.x + push_dir.x * 5.5, -11.5, 11.5)
					var nz := clampf(p_pos.z + push_dir.z * 5.5, -11.5, 11.5)
					if level_data and level_data.level_id >= 3 and absf(nx) + absf(nz) > 16.0:
						var s := 16.0 / (absf(nx) + absf(nz))
						nx *= s
						nz *= s
					e3.global_position.x = nx
					e3.global_position.z = nz
		if player.has_method("set_input_locked"):
			player.set_input_locked(false)

	if not door_opened:
		if _saved_time_left > 0.5:
			survival_timer.wait_time = _saved_time_left
			survival_timer.start()
		if spawner and spawner.has_method("configure_from_level") and level_data:
			spawner.configure_from_level(level_data)

func _on_survival_timer_timeout() -> void:
	if door_opened or is_ending or is_player_down:
		return
	time_updated.emit(0.0)
	if level_data and level_data.goal_type == LevelData.GoalType.ELIMINATE and kills < level_data.goal_kills:
		is_player_down = true
		if GameManager:
			GameManager.is_game_over = true
		if AudioManager:
			AudioManager.play_lose()
		if JuiceManager:
			JuiceManager.reset_time_scale()
		if spawner and spawner.has_method("stop_spawning"):
			spawner.stop_spawning()
		_freeze_combat_for_death(true)
		if player and player.has_method("set_input_locked"):
			player.set_input_locked(true)
		var hud := player.get_node_or_null("CanvasLayer") if player else null
		if hud and hud.has_method("show_death_screen"):
			hud.show_death_screen(tr("DEATH_TIME_UP"), kills, run_score, false)
		return
	_open_exit_door()

func _open_exit_door() -> void:
	if door_opened:
		return
	door_opened = true
	survival_timer.stop()
	if AudioManager:
		AudioManager.play_door_open()

	if spawner:
		if spawner.has_method("stop_spawning"):
			spawner.stop_spawning()
		elif spawner.has_node("Timer"):
			spawner.get_node("Timer").stop()

	for child in spawner.get_children():
		if child is Hazard:
			(child as Hazard).die(false)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy.has_method("die"):
			enemy.die(false)

	if white_door and white_door.has_method("open_door"):
		white_door.open_door()
	if white_door and not white_door.get_node_or_null("ExitBeaconLight"):
		var beacon := OmniLight3D.new()
		beacon.name = "ExitBeaconLight"
		beacon.light_color = Color(1.0, 0.99, 0.96, 1.0)
		beacon.light_energy = 8.5
		beacon.omni_range = 20.0
		beacon.omni_attenuation = 0.85
		beacon.shadow_enabled = false
		beacon.position = Vector3(0.0, 0.5, 1.6)
		white_door.add_child(beacon)
	if JuiceManager:
		JuiceManager.shake_camera(0.10, 0.20)

	if door_hint:
		door_hint.visible = true

	var hud := player.get_node_or_null("CanvasLayer") if player else null
	if hud and hud.has_method("update_goal") and level_data:
		hud.update_goal(_get_level_title(), _get_goal_text())
	if hud and hud.has_method("show_escape_banner"):
		hud.show_escape_banner()

	exit_area.monitoring = true

func _on_exit_area_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		on_door_entered()

func on_door_entered() -> void:
	if is_ending or is_player_down:
		return
	is_ending = true
	if GameManager:
		GameManager.is_game_over = true
	if AudioManager:
		AudioManager.play_win()
	if JuiceManager and white_door:
		JuiceManager.spawn_win_burst(white_door.global_position)

	var lvl_id := level_data.level_id if level_data else 1
	var lvl_title := _get_level_title()
	var bonus := level_data.completion_bonus if level_data else 300
	var time_bonus := int(survival_timer.time_left) * 5 if level_data and level_data.goal_type == LevelData.GoalType.ELIMINATE else 0
	var final_score := run_score + bonus + time_bonus

	var is_new_record := false
	if GameManager and GameManager.has_method("complete_arena_level"):
		is_new_record = GameManager.complete_arena_level(lvl_id, final_score)

	if player:
		if player.has_method("set_input_locked"):
			player.set_input_locked(true)
		var health := player.get_node_or_null("Health")
		if health:
			health.is_invincible = true

	if spawner:
		if spawner.has_method("stop_spawning"):
			spawner.stop_spawning()
		elif spawner.has_node("Timer"):
			spawner.get_node("Timer").stop()

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.queue_free()

	for child in get_children():
		if child is Hazard:
			child.queue_free()

	trigger_crt_shutdown(lvl_id, lvl_title, bonus, time_bonus, final_score, is_new_record)

func trigger_crt_shutdown(
	lvl_id: int,
	lvl_title: String,
	bonus: int,
	time_bonus: int,
	final_score: int,
	is_new_record: bool
) -> void:
	if AudioManager:
		AudioManager.play_glitch()

	var canvas: CanvasLayer = player.get_node_or_null("CanvasLayer") if player else null
	var crt: ColorRect = canvas.get_node_or_null("ColorRect") if canvas else null
	var screen_size := get_viewport().get_visible_rect().size

	if canvas:
		for c in canvas.get_children():
			if c != crt and c is CanvasItem:
				(c as CanvasItem).hide()

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)

	var crt_line := ColorRect.new()
	crt_line.color = Color.WHITE
	crt_line.set_anchors_preset(Control.PRESET_FULL_RECT)
	crt_line.pivot_offset = screen_size / 2.0
	bg.add_child(crt_line)

	if canvas:
		canvas.add_child(bg)
		if crt:
			canvas.move_child(bg, crt.get_index())
	else:
		var overlay := CanvasLayer.new()
		overlay.layer = 100
		add_child(overlay)
		overlay.add_child(bg)

	if AudioManager:
		AudioManager.stop_music(0.5)

	var tween := create_tween()
	tween.tween_property(crt_line, "scale", Vector2(1.0, 0.003), 0.24).from(Vector2(1.0, 1.0))
	tween.tween_property(crt_line, "scale", Vector2(0.003, 0.003), 0.24)
	tween.tween_property(crt_line, "modulate:a", 0.0, 0.18)
	await tween.finished
	crt_line.queue_free()

	await get_tree().create_timer(0.45, true, false, true).timeout
	if is_instance_valid(bg):
		bg.queue_free()

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var has_next := lvl_id < maxi(3, GameManager.level_catalog.size()) if GameManager else lvl_id < 3
	if canvas and canvas.has_method("show_results_screen"):
		canvas.show_results_screen(lvl_id, lvl_title, kills, run_score, bonus, time_bonus, final_score, is_new_record, has_next)
	elif GameManager:
		GameManager.return_to_main_menu()

func _finish_results_action(action: Callable, allow_interstitial: bool = true) -> void:
	# Interstitial ONLY between levels (from results screen) and strictly gated by >= 3 min shared cooldown.
	if allow_interstitial and AdManager and AdManager.has_method("show_interstitial_if_ready"):
		AdManager.show_interstitial_if_ready(action)
	else:
		action.call()

func _on_retry_requested() -> void:
	_finish_results_action(func() -> void:
		if GameManager:
			GameManager.reload_current_level()
	, is_ending)

func _on_next_level_requested() -> void:
	var cur_id := level_data.level_id if level_data else 1
	_finish_results_action(func() -> void:
		if not GameManager:
			return
		# Variant 2 story flow: Ward 1 -> Street (hallucination) -> Ward 2 -> Ward 3 -> Epilogue
		if cur_id == 1:
			GameManager.load_story_chapter("street", true)
		elif cur_id == 2:
			GameManager.load_story_chapter("ward_3", true)
		else:
			GameManager.load_story_chapter("epilogue", true)
	, true)

func _on_menu_requested() -> void:
	_finish_results_action(func() -> void:
		if GameManager:
			GameManager.return_to_main_menu()
	, is_ending)
