extends Node3D

@export var total_cranes: int = 3
var collected_cranes: int = 0

@onready var camera: Camera3D = $Camera3D
@onready var white_door: Area3D = $WhiteDoor
@onready var player: CharacterBody3D = $player_3
@onready var mobile_hud = get_node_or_null("CanvasLayer/MobileHUD")

@export var target_scene: PackedScene

func _ready() -> void:
	GameManager.reset_health()
	if not target_scene:
		target_scene = load("res://levels/chapter_4/world_4.tscn")
	if not mobile_hud:
		mobile_hud = find_child("MobileHUD", true, false)
	if white_door and not white_door.player_entered_door.is_connected(on_door_entered):
		white_door.player_entered_door.connect(on_door_entered)
	if AudioManager:
		AudioManager.set_paused_snapshot(false)
		AudioManager.play_level_music(1.0)
	if JuiceManager:
		JuiceManager.apply_post_process_to_scene(self)
		JuiceManager.spawn_ambient_atmosphere(self, Vector3(2.0, 2.8, 0.0), Vector3(24.0, 2.6, 6.5), 24)
	_optimize_street_scene()
	_update_hud()
	if LocaleManager and LocaleManager.has_signal("language_changed"):
		LocaleManager.language_changed.connect(func(_l: String) -> void: _update_hud())

func _optimize_street_scene() -> void:
	var street_root := get_node_or_null("Street")
	if not street_root:
		return

	# Batch all 331 identical building Window Sprite3D nodes into ONE single MultiMeshInstance3D!
	var buildings := street_root.get_node_or_null("Buildings")
	if buildings:
		var window_sprites: Array[Sprite3D] = []
		for sp in buildings.find_children("*", "Sprite3D", true, false):
			var s3 := sp as Sprite3D
			if s3 and s3.texture and "window" in s3.texture.resource_path.to_lower():
				window_sprites.append(s3)
		if window_sprites.size() > 8:
			var first_sp := window_sprites[0]
			var tex := first_sp.texture
			var tex_size := tex.get_size() * first_sp.pixel_size
			var quad := QuadMesh.new()
			quad.size = tex_size
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = tex
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.45
			mat.vertex_color_use_as_albedo = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			quad.material = mat

			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = quad
			mm.instance_count = window_sprites.size()
			for i in range(window_sprites.size()):
				var sp := window_sprites[i]
				mm.set_instance_transform(i, sp.global_transform)
				mm.set_instance_color(i, sp.modulate)
				sp.queue_free()

			var mmi := MultiMeshInstance3D.new()
			mmi.name = "BatchedWindows"
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			street_root.add_child(mmi)

	# On mobile, disable double-pass outline shaders and keep streetlights lean
	if OS.has_feature("mobile"):
		for csg in street_root.find_children("*", "CSGPrimitive3D", true, false):
			var c := csg as CSGPrimitive3D
			if c and c.material is BaseMaterial3D:
				(c.material as BaseMaterial3D).next_pass = null
		for lamp in street_root.find_children("*", "SpotLight3D", true, false):
			var sl := lamp as SpotLight3D
			sl.shadow_enabled = false
			sl.spot_range = minf(sl.spot_range, 10.0)

func _process(_delta: float) -> void:
	if player and player.global_position.y < -4.0:
		player.respawn(Vector3(0, 1.0, 0))

func collect_crane(_crane_id: int) -> void:
	collected_cranes += 1
	_update_hud()
	if mobile_hud:
		if collected_cranes >= total_cranes:
			mobile_hud.show_notification_text(tr("NOTIF_CRANES_ALL"))
		else:
			mobile_hud.show_notification_text(tr("NOTIF_CRANE") % [collected_cranes, total_cranes])
	
	if collected_cranes >= total_cranes:
		trigger_door_cutscene()

func _update_hud() -> void:
	if mobile_hud:
		mobile_hud.set_score_text(tr("HUD_ORIGAMI") % [collected_cranes, total_cranes])

func trigger_door_cutscene() -> void:
	if player:
		player.can_move = false
	if mobile_hud:
		mobile_hud.force_hidden = true
		mobile_hud.hide()
	
	if camera and camera.has_method("swoop_to_door") and white_door:
		camera.swoop_to_door(white_door.global_position, 2.0)
	
	await get_tree().create_timer(2.0, false).timeout
	
	if white_door and white_door.has_method("open_door"):
		if AudioManager:
			AudioManager.play_door_open()
		white_door.open_door()
	
	await get_tree().create_timer(2.2, false).timeout
	
	if camera and camera.has_method("swoop_back_to_player"):
		camera.swoop_back_to_player(1.8)
	
	await get_tree().create_timer(1.8, false).timeout
	
	if mobile_hud:
		mobile_hud.force_hidden = false
	if player:
		player.can_move = true

func on_door_entered() -> void:
	if player:
		player.can_move = false
		player.velocity = Vector3.ZERO
	if mobile_hud:
		mobile_hud.force_hidden = true
		mobile_hud.hide()

	if target_scene:
		trigger_scene_transition()
	else:
		trigger_crt_shutdown()

func trigger_crt_shutdown() -> void:
	if mobile_hud:
		mobile_hud.force_hidden = true
		mobile_hud.hide()

	if AudioManager:
		AudioManager.play_win()
		AudioManager.play_glitch()

	var canvas = find_child("CanvasLayer", true, false)
	var crt = canvas.get_node_or_null("ColorRect") if canvas else null
	var screen_size = get_viewport().get_visible_rect().size

	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)

	var crt_line = ColorRect.new()
	crt_line.color = Color.WHITE
	crt_line.set_anchors_preset(Control.PRESET_FULL_RECT)
	crt_line.pivot_offset = screen_size / 2.0
	bg.add_child(crt_line)

	if canvas:
		canvas.add_child(bg)
		if crt:
			canvas.move_child(bg, crt.get_index())
	else:
		get_tree().root.add_child(bg)
	if AudioManager:
		AudioManager.stop_music(0.5)

	var tween = create_tween()
	tween.tween_property(crt_line, "scale", Vector2(1.0, 0.003), 0.24).from(Vector2(1.0, 1.0))
	tween.tween_property(crt_line, "scale", Vector2(0.003, 0.003), 0.24)
	tween.tween_property(crt_line, "modulate:a", 0.0, 0.18)
	await tween.finished
	crt_line.queue_free()

	await get_tree().create_timer(1.2, true, false, true).timeout

	var end_label = Label.new()
	end_label.text = tr("END_TEXT")
	end_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_label.add_theme_font_size_override("font_size", 54)
	end_label.add_theme_constant_override("outline_size", 10)
	end_label.add_theme_color_override("font_outline_color", Color.BLACK)
	end_label.modulate.a = 0.0
	bg.add_child(end_label)

	var tween2 = create_tween()
	tween2.tween_property(end_label, "modulate:a", 1.0, 0.8)
	await tween2.finished

	await get_tree().create_timer(2.0, true, false, true).timeout

	reset_shader()
	bg.queue_free()
	GameManager.return_to_main_menu()

func trigger_scene_transition():
	if mobile_hud:
		mobile_hud.force_hidden = true
		mobile_hud.hide()

	if AudioManager:
		AudioManager.play_glitch()

	if JuiceManager:
		JuiceManager.set_transition_glitch(true)

	await get_tree().create_timer(0.6, true, false, true).timeout

	reset_shader()
	# Variant 2 story flow: Street hallucination (Chapter III) -> Isolation Wing (Chapter IV / Level 2)
	if GameManager and GameManager.has_method("load_story_chapter"):
		if GameManager.save_data and not GameManager.save_data.is_level_unlocked(2):
			GameManager.save_data.unlocked_levels.append(2)
			GameManager.save_data.unlocked_levels.sort()
			GameManager.save_progress()
		GameManager.load_story_chapter("ward_2", true)
	else:
		GameManager.load_chapter(target_scene)

func reset_shader() -> void:
	if JuiceManager:
		JuiceManager.set_transition_glitch(false)
