extends CanvasLayer

const PSX_SHADER: Shader = preload("res://assets/world/world_psx.gdshader")
const MOBILE_VIGNETTE_SHADER: Shader = preload("res://assets/world/world_mobile_vignette.gdshader")

var _is_playing: bool = false
var _typewriter_done: bool = false
var _skip_requested: bool = false
var _continue_requested: bool = false

var _bg: ColorRect
var _body_label: Label
var _hint_label: Label
var _post_rect: ColorRect
var _active_token: int = 0

func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.name = "LoreBackdrop"
	_bg.color = Color.BLACK
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_bg.gui_input.connect(_on_backdrop_input)
	add_child(_bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 140)
	margin.add_theme_constant_override("margin_right", 140)
	margin.add_theme_constant_override("margin_top", 90)
	margin.add_theme_constant_override("margin_bottom", 90)
	_bg.add_child(margin)

	_body_label = Label.new()
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_label.add_theme_font_size_override("font_size", 36)
	_body_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.96, 1.0))
	margin.add_child(_body_label)

	_hint_label = Label.new()
	_hint_label.text = "..."
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_top = -76.0
	_hint_label.offset_bottom = -32.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_size_override("font_size", 26)
	_hint_label.add_theme_color_override("font_color", Color(0.65, 0.67, 0.72, 1.0))
	_bg.add_child(_hint_label)

	# Pass the black lore screen through OriPath's own PSX / CRT post-process shader
	_post_rect = ColorRect.new()
	_post_rect.name = "LorePostProcess"
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	if OS.has_feature("mobile"):
		mat.shader = MOBILE_VIGNETTE_SHADER
		mat.set_shader_parameter("enable_vignette", true)
		mat.set_shader_parameter("enable_scanlines", true)
	else:
		mat.shader = PSX_SHADER
		mat.set_shader_parameter("enable_monochrome", true)
		mat.set_shader_parameter("saturation", 0.0)
		mat.set_shader_parameter("enable_pixelation", true)
		mat.set_shader_parameter("target_resolution", Vector2(960, 540))
		mat.set_shader_parameter("enable_dithering", true)
		mat.set_shader_parameter("dither_intensity", 0.14)
		mat.set_shader_parameter("enable_scanlines", true)
		mat.set_shader_parameter("scanline_count", 540.0)
		mat.set_shader_parameter("scanline_opacity", 0.07)
		mat.set_shader_parameter("enable_vignette", true)
		mat.set_shader_parameter("vignette_opacity", 0.5)
	_post_rect.material = mat
	add_child(_post_rect)

func _unhandled_input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_ESCAPE:
			_on_advance_pressed()
			get_viewport().set_input_as_handled()

func _on_backdrop_input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event is InputEventScreenTouch and event.pressed:
		_on_advance_pressed()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_on_advance_pressed()

func _on_advance_pressed() -> void:
	if not _is_playing:
		return
	if not _typewriter_done:
		_skip_requested = true
	else:
		if AudioManager:
			AudioManager.play_ui_click()
		_continue_requested = true

func play_and_transition(_eyebrow: String, body_text: String, on_complete: Callable, _button_label: String = "") -> void:
	_active_token += 1
	var my_token := _active_token

	_is_playing = true
	_typewriter_done = false
	_skip_requested = false
	_continue_requested = false

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if JuiceManager:
		JuiceManager.reset_time_scale()
		JuiceManager.set_transition_glitch(false)
	get_tree().paused = true

	_body_label.text = body_text
	_body_label.visible_characters = 0
	_hint_label.text = tr("LORE_HINT")
	_hint_label.modulate.a = 0.0
	_bg.modulate.a = 0.0
	_post_rect.visible = true
	visible = true

	var fade_in := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(_bg, "modulate:a", 1.0, 0.35)
	await fade_in.finished
	if _active_token != my_token:
		return

	var total_chars := body_text.length()
	var shown := 0
	while shown < total_chars:
		if _active_token != my_token:
			return
		if _skip_requested:
			_body_label.visible_characters = total_chars
			break
		shown += 1
		_body_label.visible_characters = shown
		if shown % 6 == 0 and AudioManager:
			AudioManager.play_ui_click()
		await get_tree().create_timer(0.032, true, false, true).timeout

	_typewriter_done = true
	var hint_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	hint_tw.tween_property(_hint_label, "modulate:a", 0.75, 0.3)

	while not _continue_requested:
		if _active_token != my_token:
			return
		await get_tree().process_frame

	_is_playing = false
	get_tree().paused = false
	if on_complete.is_valid():
		on_complete.call()

	await get_tree().process_frame
	if _active_token != my_token:
		return
	var fade_out := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(_bg, "modulate:a", 0.0, 0.35)
	await fade_out.finished
	if _active_token == my_token:
		_post_rect.visible = false
		visible = false
