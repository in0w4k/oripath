extends Node

signal fx_toggled(enabled: bool)
signal camera_shake_requested(strength: float, duration: float)
signal enemy_hit_feedback(is_kill: bool)

const BASE_ENEMY_MATERIAL: ShaderMaterial = preload("res://assets/shaders/enemy_hit_dissolve_mat.tres")
const MOBILE_VIGNETTE_SHADER: Shader = preload("res://assets/world/world_mobile_vignette.gdshader")

var fx_enabled: bool = true
var _mobile_post_mat: ShaderMaterial

var _hit_stop_active: bool = false
var _saved_time_scale: float = 1.0
var _hit_stop_token: int = 0

var _spark_mesh: QuadMesh
var _dust_mesh: QuadMesh
var _additive_mat: StandardMaterial3D
var _dust_mat: StandardMaterial3D
var _shrink_curve: Curve
var _dust_scale_curve: Curve

var _spark_gradient: Gradient
var _death_gradient: Gradient
var _explosion_gradient: Gradient
var _heal_gradient: Gradient
var _ammo_gradient: Gradient
var _key_gradient: Gradient
var _dust_gradient: Gradient
var _muzzle_gradient: Gradient
var _win_gradient: Gradient
var _ice_gradient: Gradient
var _particle_pool: ObjectPool = null
var _particle_pool_root: Node3D = null
var _particle_pool_scene_id: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.max_fps = 60
	if OS.has_feature("mobile"):
		# gl_compatibility ignores scaling_3d_scale; render the viewport at 540p (4x fewer pixels
		# than 2400x1080) with content_scale_factor=0.5 so 1920x1080 UI layout stays identical!
		var win := get_window()
		if win:
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
			win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
			win.content_scale_size = Vector2i(960, 540)
			win.content_scale_factor = 0.5
		_mobile_post_mat = ShaderMaterial.new()
		_mobile_post_mat.shader = MOBILE_VIGNETTE_SHADER
		_mobile_post_mat.set_shader_parameter("enable_vignette", fx_enabled)
		_mobile_post_mat.set_shader_parameter("enable_noise", fx_enabled)
	_build_shared_particle_resources()
	get_tree().node_added.connect(_on_node_added)
	apply_post_process_to_scene.call_deferred(get_tree().current_scene)

func _exit_tree() -> void:
	reset_time_scale()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F9:
			toggle_fx()

func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		_apply_to_world_environment(node as WorldEnvironment)
	elif node is ColorRect and node.name == "ColorRect":
		_apply_to_post_rect(node as ColorRect)
	elif OS.has_feature("mobile") and node is Light3D:
		(node as Light3D).shadow_enabled = false

func _build_shared_particle_resources() -> void:
	_additive_mat = StandardMaterial3D.new()
	_additive_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_additive_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_additive_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_additive_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_additive_mat.billboard_keep_scale = true
	_additive_mat.vertex_color_use_as_albedo = true
	_additive_mat.no_depth_test = false
	_additive_mat.disable_receive_shadows = true

	_dust_mat = StandardMaterial3D.new()
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_dust_mat.billboard_keep_scale = true
	_dust_mat.vertex_color_use_as_albedo = true
	_dust_mat.disable_receive_shadows = true

	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2(0.12, 0.12)
	_spark_mesh.material = _additive_mat

	_dust_mesh = QuadMesh.new()
	_dust_mesh.size = Vector2(0.18, 0.18)
	_dust_mesh.material = _dust_mat

	_shrink_curve = Curve.new()
	_shrink_curve.add_point(Vector2(0.0, 1.0))
	_shrink_curve.add_point(Vector2(1.0, 0.0))

	_dust_scale_curve = Curve.new()
	_dust_scale_curve.add_point(Vector2(0.0, 0.65))
	_dust_scale_curve.add_point(Vector2(0.45, 1.15))
	_dust_scale_curve.add_point(Vector2(1.0, 0.1))

	_spark_gradient = _make_gradient(Color(2.3, 2.15, 1.75, 1.0), Color(1.5, 0.9, 0.4, 0.0))
	_death_gradient = _make_gradient(Color(2.4, 1.8, 1.1, 1.0), Color(0.65, 0.35, 0.25, 0.0))
	_explosion_gradient = _make_gradient(Color(2.6, 1.85, 0.9, 1.0), Color(1.1, 0.3, 0.15, 0.0))
	_heal_gradient = _make_gradient(Color(1.4, 2.1, 1.65, 1.0), Color(0.6, 1.2, 0.85, 0.0))
	_ammo_gradient = _make_gradient(Color(2.2, 2.0, 1.35, 1.0), Color(1.3, 1.1, 0.55, 0.0))
	_key_gradient = _make_gradient(Color(2.0, 2.2, 2.4, 1.0), Color(0.9, 1.1, 1.3, 0.0))
	_dust_gradient = _make_gradient(Color(0.84, 0.86, 0.88, 0.5), Color(0.76, 0.78, 0.8, 0.0))
	_muzzle_gradient = _make_gradient(Color(2.4, 2.3, 1.9, 1.0), Color(1.4, 1.1, 0.6, 0.0))
	_win_gradient = _make_gradient(Color(2.4, 2.4, 2.2, 1.0), Color(1.3, 1.4, 1.6, 0.0))
	_ice_gradient = _make_gradient(Color(2.0, 2.1, 2.25, 1.0), Color(0.8, 0.9, 1.0, 0.0))

func _make_gradient(start_col: Color, end_col: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([start_col, end_col])
	return g

func create_enemy_material(texture: Texture2D, tint: Color = Color.WHITE) -> ShaderMaterial:
	var mat := BASE_ENEMY_MATERIAL.duplicate() as ShaderMaterial
	if texture:
		mat.set_shader_parameter("albedo_tex", texture)
	mat.set_shader_parameter("tint_color", tint)
	mat.set_shader_parameter("flash_amount", 0.0)
	mat.set_shader_parameter("dissolve", 0.0)
	return mat

func toggle_fx() -> void:
	set_fx_enabled(not fx_enabled)

func set_fx_enabled(enabled: bool) -> void:
	fx_enabled = enabled
	if not fx_enabled:
		reset_time_scale()
	apply_post_process_to_scene(get_tree().current_scene)
	fx_toggled.emit(fx_enabled)

func apply_post_process_to_scene(scene_root: Node) -> void:
	if not is_instance_valid(scene_root):
		return
	for node in scene_root.find_children("*", "WorldEnvironment", true, false):
		_apply_to_world_environment(node as WorldEnvironment)
	for rect in scene_root.find_children("ColorRect", "ColorRect", true, false):
		_apply_to_post_rect(rect as ColorRect)
	if OS.has_feature("mobile"):
		var street_spot_idx: int = 0
		for light in scene_root.find_children("*", "Light3D", true, false):
			var l := light as Light3D
			l.shadow_enabled = false
			# Disable redundant indoor DirectionalLight behind Ward ceiling to halve fragment shader light work
			if scene_root.name == "World4" and l is DirectionalLight3D:
				l.visible = false
			elif scene_root.name == "world_3":
				if l is SpotLight3D:
					l.visible = (street_spot_idx % 2 == 0)
					street_spot_idx += 1
				elif l is DirectionalLight3D:
					l.light_energy = maxf(l.light_energy, 0.52)
		# On Street mobile, strip outline next_pass from 200+ static CSG buildings to halve draw calls
		if scene_root.name == "world_3":
			for csg in scene_root.find_children("*", "CSGBox3D", true, false):
				var mat = (csg as CSGBox3D).material
				if mat is BaseMaterial3D and mat.next_pass != null:
					mat.next_pass = null
	for amb in scene_root.find_children("AmbientAtmosphereFX", "CPUParticles3D", true, false):
		var p := amb as CPUParticles3D
		p.visible = fx_enabled
		p.emitting = fx_enabled

func spawn_ambient_atmosphere(scene_root: Node, center: Vector3, extents: Vector3, count: int = 24) -> void:
	if OS.has_feature("mobile"):
		return
	if not is_instance_valid(scene_root):
		return
	if scene_root.get_node_or_null("AmbientAtmosphereFX"):
		return
	var particles := CPUParticles3D.new()
	particles.name = "AmbientAtmosphereFX"
	particles.emitting = false
	particles.amount = count
	particles.lifetime = 5.5
	particles.preprocess = 2.5
	particles.one_shot = false
	particles.mesh = _dust_mesh
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = extents
	particles.direction = Vector3(0.25, -0.6, 0.1)
	particles.spread = 55.0
	particles.gravity = Vector3(0.0, -0.06, 0.0)
	particles.initial_velocity_min = 0.15
	particles.initial_velocity_max = 0.45
	particles.scale_amount_min = 0.22
	particles.scale_amount_max = 0.45
	particles.color_ramp = _make_gradient(Color(0.88, 0.9, 0.94, 0.28), Color(0.82, 0.85, 0.9, 0.0))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position = center
	scene_root.add_child(particles)
	particles.global_position = center
	particles.visible = fx_enabled
	particles.emitting = fx_enabled

func _apply_to_world_environment(world_env: WorldEnvironment) -> void:
	if not is_instance_valid(world_env) or not world_env.environment:
		return
	var env := world_env.environment
	if OS.has_feature("mobile"):
		# CRITICAL for Adreno 610 GLES3:
		# Any non-Linear tonemapper, glow, or color adjustment forces a 64-bit RGBA16F offscreen FBO + blit.
		# Linear + glow/adjustment OFF uses the direct 32-bit RGBA8 hardware tile path (2-3x faster!).
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.glow_enabled = false
		env.adjustment_enabled = false
		if world_env.get_parent() and world_env.get_parent().name == "World4":
			env.ambient_light_energy = 0.72
	else:
		env.glow_enabled = fx_enabled
		env.adjustment_enabled = fx_enabled

func _apply_to_post_rect(rect: ColorRect) -> void:
	if not is_instance_valid(rect):
		return
	if OS.has_feature("mobile"):
		if rect.material is ShaderMaterial and _mobile_post_mat:
			rect.material = _mobile_post_mat
			_mobile_post_mat.set_shader_parameter("enable_vignette", fx_enabled)
			_mobile_post_mat.set_shader_parameter("enable_noise", fx_enabled)
			rect.visible = fx_enabled
		return
	if rect.material is ShaderMaterial:
		var mat := rect.material as ShaderMaterial
		mat.set_shader_parameter("enable_vignette", fx_enabled)

func set_transition_glitch(active: bool) -> void:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene):
		return
	var rect := scene.find_child("ColorRect", true, false) as ColorRect
	if not rect or not (rect.material is ShaderMaterial):
		return
	var mat := rect.material as ShaderMaterial
	if OS.has_feature("mobile"):
		rect.visible = active or fx_enabled
		mat.set_shader_parameter("glitch_flash", 1.0 if active else 0.0)
	else:
		if active:
			mat.set_shader_parameter("enable_monochrome", true)
			mat.set_shader_parameter("saturation", 0.0)
			mat.set_shader_parameter("target_resolution", Vector2(80, 45))
			mat.set_shader_parameter("dither_intensity", 0.6)
		else:
			mat.set_shader_parameter("enable_monochrome", false)
			mat.set_shader_parameter("saturation", 0.08)
			mat.set_shader_parameter("invert_colors", false)
			mat.set_shader_parameter("target_resolution", Vector2(1280, 720))
			mat.set_shader_parameter("dither_intensity", 0.055)
			mat.set_shader_parameter("dither_scale", 1.0)
			mat.set_shader_parameter("enable_vignette", fx_enabled)

func notify_enemy_hit(is_kill: bool = false) -> void:
	enemy_hit_feedback.emit(is_kill)

func reset_time_scale() -> void:
	_hit_stop_token += 1
	_hit_stop_active = false
	_saved_time_scale = 1.0
	Engine.time_scale = 1.0

func hit_stop(duration: float = 0.05) -> void:
	if not fx_enabled:
		return
	if _hit_stop_active or get_tree().paused or Engine.time_scale <= 0.01:
		return
	_hit_stop_active = true
	_saved_time_scale = Engine.time_scale
	_hit_stop_token += 1
	var token := _hit_stop_token
	Engine.time_scale = 0.0
	await get_tree().create_timer(duration, true, false, true).timeout
	if _hit_stop_active and token == _hit_stop_token:
		Engine.time_scale = _saved_time_scale
		_hit_stop_active = false

func shake_camera(strength: float = 0.14, duration: float = 0.2) -> void:
	if not fx_enabled:
		return
	camera_shake_requested.emit(strength, duration)
	if GameManager and GameManager.has_signal("camera_shake"):
		GameManager.camera_shake.emit(strength, duration)

func spawn_hit_sparks(pos: Vector3, is_wall: bool = false) -> void:
	if not fx_enabled:
		return
	_spawn_burst({
		"pos": pos,
		"amount": 8 if is_wall else 16,
		"lifetime": 0.22 if is_wall else 0.32,
		"speed_min": 2.5 if is_wall else 4.0,
		"speed_max": 5.0 if is_wall else 8.0,
		"scale_min": 0.55 if is_wall else 0.75,
		"scale_max": 0.9 if is_wall else 1.25,
		"gravity": Vector3(0.0, -9.0, 0.0),
		"direction": Vector3.UP,
		"spread": 180.0,
		"mesh": _spark_mesh,
		"gradient": _spark_gradient,
		"curve": _shrink_curve,
		"radius": 0.08
	})

func spawn_enemy_death(pos: Vector3) -> void:
	if not fx_enabled:
		return
	_spawn_burst({
		"pos": pos,
		"amount": 24,
		"lifetime": 0.5,
		"speed_min": 2.5,
		"speed_max": 6.2,
		"scale_min": 0.9,
		"scale_max": 1.65,
		"gravity": Vector3(0.0, 1.5, 0.0),
		"direction": Vector3.UP,
		"spread": 140.0,
		"mesh": _spark_mesh,
		"gradient": _death_gradient,
		"curve": _shrink_curve,
		"radius": 0.25
	})

func spawn_explosion(pos: Vector3) -> void:
	if not fx_enabled:
		return
	_spawn_burst({
		"pos": pos,
		"amount": 28,
		"lifetime": 0.45,
		"speed_min": 4.5,
		"speed_max": 10.0,
		"scale_min": 1.1,
		"scale_max": 2.1,
		"gravity": Vector3(0.0, -5.0, 0.0),
		"direction": Vector3.UP,
		"spread": 180.0,
		"mesh": _spark_mesh,
		"gradient": _explosion_gradient,
		"curve": _shrink_curve,
		"radius": 0.3
	})

func spawn_pickup(pos: Vector3, kind: String = "ammo") -> void:
	if not fx_enabled:
		return
	var grad := _ammo_gradient
	if kind == "heal":
		grad = _heal_gradient
	elif kind == "key":
		grad = _key_gradient
	_spawn_burst({
		"pos": pos,
		"amount": 16,
		"lifetime": 0.45,
		"speed_min": 1.8,
		"speed_max": 4.2,
		"scale_min": 0.8,
		"scale_max": 1.4,
		"gravity": Vector3(0.0, 1.2, 0.0),
		"direction": Vector3.UP,
		"spread": 65.0,
		"mesh": _spark_mesh,
		"gradient": grad,
		"curve": _shrink_curve,
		"radius": 0.22
	})

func spawn_landing_dust(pos: Vector3) -> void:
	if not fx_enabled:
		return
	_spawn_burst({
		"pos": pos,
		"amount": 12,
		"lifetime": 0.36,
		"speed_min": 1.4,
		"speed_max": 3.2,
		"scale_min": 0.7,
		"scale_max": 1.25,
		"gravity": Vector3(0.0, -1.2, 0.0),
		"direction": Vector3.UP,
		"spread": 95.0,
		"flatness": 0.75,
		"mesh": _dust_mesh,
		"gradient": _dust_gradient,
		"curve": _dust_scale_curve,
		"radius": 0.28
	})

func spawn_muzzle_flash(pos: Vector3, forward_dir: Vector3) -> void:
	if not fx_enabled:
		return
	_spawn_burst({
		"pos": pos,
		"amount": 10,
		"lifetime": 0.14,
		"speed_min": 3.5,
		"speed_max": 7.0,
		"scale_min": 0.45,
		"scale_max": 0.85,
		"gravity": Vector3.ZERO,
		"direction": forward_dir.normalized() if forward_dir.length_squared() > 0.001 else Vector3.FORWARD,
		"spread": 32.0,
		"mesh": _spark_mesh,
		"gradient": _muzzle_gradient,
		"curve": _shrink_curve,
		"radius": 0.04
	})

func spawn_win_burst(pos: Vector3) -> void:
	if not fx_enabled:
		return
	_spawn_burst({
		"pos": pos,
		"amount": 26,
		"lifetime": 0.75,
		"speed_min": 2.0,
		"speed_max": 5.5,
		"scale_min": 0.9,
		"scale_max": 1.7,
		"gravity": Vector3(0.0, 1.0, 0.0),
		"direction": Vector3.UP,
		"spread": 85.0,
		"mesh": _spark_mesh,
		"gradient": _win_gradient,
		"curve": _shrink_curve,
		"radius": 0.65
	})

func spawn_snowball_impact(pos: Vector3) -> void:
	if not fx_enabled:
		return
	_spawn_burst({
		"pos": pos,
		"amount": 14,
		"lifetime": 0.3,
		"speed_min": 2.5,
		"speed_max": 5.5,
		"scale_min": 0.7,
		"scale_max": 1.2,
		"gravity": Vector3(0.0, -7.5, 0.0),
		"direction": Vector3.UP,
		"spread": 180.0,
		"mesh": _spark_mesh,
		"gradient": _ice_gradient,
		"curve": _shrink_curve,
		"radius": 0.1
	})

func _ensure_particle_pool(scene: Node) -> ObjectPool:
	var sid := scene.get_instance_id()
	if _particle_pool != null and is_instance_valid(_particle_pool_root) and _particle_pool_scene_id == sid:
		return _particle_pool
	_particle_pool_scene_id = sid
	_particle_pool_root = Node3D.new()
	_particle_pool_root.name = "ParticleBurstPool"
	scene.add_child(_particle_pool_root)
	_particle_pool = ObjectPool.new(_create_pooled_particle, _particle_pool_root, 0, 32)
	_particle_pool.prewarm(16)
	return _particle_pool

func _create_pooled_particle() -> Node:
	var particles := CPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.randomness = 0.25
	particles.damping_min = 1.5
	particles.damping_max = 3.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.finished.connect(_on_pooled_particle_finished.bind(particles))
	return particles

func _on_pooled_particle_finished(particles: CPUParticles3D) -> void:
	if is_instance_valid(particles):
		particles.emitting = false
		if _particle_pool != null:
			_particle_pool.release(particles)

func _spawn_burst(cfg: Dictionary) -> void:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene):
		return

	var pool := _ensure_particle_pool(scene)
	var particles := pool.acquire() as CPUParticles3D
	if not is_instance_valid(particles):
		return

	var spawn_pos: Vector3 = cfg.get("pos", Vector3.ZERO)
	particles.emitting = false
	particles.amount = int(cfg.get("amount", 16))
	particles.lifetime = float(cfg.get("lifetime", 0.35))
	particles.mesh = cfg.get("mesh", _spark_mesh)
	particles.direction = cfg.get("direction", Vector3.UP)
	particles.spread = float(cfg.get("spread", 180.0))
	particles.flatness = float(cfg.get("flatness", 0.0))
	particles.gravity = cfg.get("gravity", Vector3(0.0, -9.0, 0.0))
	particles.initial_velocity_min = float(cfg.get("speed_min", 3.0))
	particles.initial_velocity_max = float(cfg.get("speed_max", 7.0))
	particles.scale_amount_min = float(cfg.get("scale_min", 0.8))
	particles.scale_amount_max = float(cfg.get("scale_max", 1.3))
	particles.scale_amount_curve = cfg.get("curve", _shrink_curve)
	particles.color_ramp = cfg.get("gradient", _spark_gradient)
	particles.emission_sphere_radius = float(cfg.get("radius", 0.1))
	particles.global_position = spawn_pos
	particles.restart()
	particles.emitting = true
