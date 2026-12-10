extends Area3D

@export var is_final_portal: bool = false
@export var target_scene: PackedScene

@onready var glitch_sound: AudioStreamPlayer = $GlitchSound 

var is_active = false
var is_transitioning = false

func _ready() -> void:
	visible = false
	monitoring = false
	GameManager.portal_opened.connect(activate_portal)

	if get_tree().current_scene and get_tree().current_scene.name == "world_25d":
		is_final_portal = false
		target_scene = preload("res://levels/street/world_3.tscn")

const HALO_SHADER: Shader = preload("res://assets/shaders/exit_portal_halo.gdshader")

func activate_portal() -> void:
	is_active = true
	visible = true
	monitoring = true
	if not get_node_or_null("ExitBeaconLight"):
		var light := OmniLight3D.new()
		light.name = "ExitBeaconLight"
		light.light_color = Color(1.0, 0.99, 0.96, 1.0)
		light.light_energy = 3.0
		light.omni_range = 10.0
		light.omni_attenuation = 1.1
		light.shadow_enabled = false
		light.position = Vector3(0.0, 0.5, 1.0)
		add_child(light)
	if not get_node_or_null("PortalHalo"):
		var halo := MeshInstance3D.new()
		halo.name = "PortalHalo"
		var quad := QuadMesh.new()
		quad.size = Vector2(3.0, 3.6)
		var mat := ShaderMaterial.new()
		mat.shader = HALO_SHADER
		mat.set_shader_parameter("glow_color", Color(1.0, 0.99, 0.96, 0.42))
		mat.set_shader_parameter("intensity", 0.55)
		quad.material = mat
		halo.mesh = quad
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.position = Vector3(0.0, 0.2, 0.35)
		add_child(halo)

func _hide_hud() -> void:
	var current_scene = get_tree().current_scene
	if not current_scene:
		return
	var hud = current_scene.find_child("MobileHUD", true, false)
	if hud:
		if "force_hidden" in hud:
			hud.force_hidden = true
		hud.hide()

func _on_body_entered(body: Node3D) -> void:
	if is_active and not is_transitioning and body.is_in_group("player"):
		is_transitioning = true
		_hide_hud()

		if body is CharacterBody3D:
			body.velocity = Vector3.ZERO
			body.set_physics_process(false)
		
		if is_final_portal:
			trigger_crt_shutdown()
		else:
			trigger_scene_transition()	

func trigger_scene_transition():
	_hide_hud()
	if glitch_sound:
		glitch_sound.bus = &"SFX"
		glitch_sound.play()
	elif AudioManager:
		AudioManager.play_glitch()

	if JuiceManager:
		JuiceManager.set_transition_glitch(true)

	await get_tree().create_timer(0.6, true, false, true).timeout
	
	if glitch_sound:
		glitch_sound.stop()

	reset_shader()

	# Variant 2 story flow: Dream (Chapter I) -> Ward 1 (Chapter II) with lore cutscene
	if get_tree().current_scene and get_tree().current_scene.name == "world_25d":
		GameManager.load_story_chapter("ward_1", true)
		return

	var next = target_scene
	if not next:
		next = load("res://levels/dream/world_25d.tscn")
	GameManager.load_chapter(next)

func trigger_crt_shutdown() -> void:
	_hide_hud()
	if AudioManager:
		AudioManager.play_win()
	if glitch_sound:
		glitch_sound.bus = &"SFX"
		glitch_sound.pitch_scale = 1.1
		glitch_sound.play()
	elif AudioManager:
		AudioManager.play_glitch()

	var current_scene = get_tree().current_scene
	var canvas = current_scene.find_child("CanvasLayer", true, false) if current_scene else null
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
	if glitch_sound:
		glitch_sound.stop()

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

func reset_shader() -> void:
	if JuiceManager:
		JuiceManager.set_transition_glitch(false)
