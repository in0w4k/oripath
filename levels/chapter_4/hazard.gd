class_name Hazard
extends Area3D

@export var stats: EnemyStats

var health: int = 1
var is_dead: bool = false

var _sprite: Sprite3D
var _enemy_mat: ShaderMaterial
var _flash_tween: Tween
var _last_texture: Texture2D
var _last_modulate: Color = Color.WHITE

func _ready() -> void:
	if stats:
		health = stats.max_health
	body_entered.connect(_on_body_entered)
	_setup_enemy_shader()

func _process(_delta: float) -> void:
	if not _sprite:
		return
	_sync_sprite_shader()
	_face_camera()

func _setup_enemy_shader() -> void:
	_sprite = get_node_or_null("Sprite3D") as Sprite3D
	if not _sprite or not JuiceManager:
		return
	_last_texture = _sprite.texture
	_last_modulate = _sprite.modulate
	_enemy_mat = JuiceManager.create_enemy_material(_last_texture, _last_modulate)
	_sprite.material_override = _enemy_mat
	_face_camera()

func _sync_sprite_shader() -> void:
	if not _enemy_mat or not _sprite:
		return
	if _sprite.texture != _last_texture:
		_last_texture = _sprite.texture
		if _last_texture:
			_enemy_mat.set_shader_parameter("albedo_tex", _last_texture)
	if _sprite.modulate != _last_modulate:
		_last_modulate = _sprite.modulate
		_enemy_mat.set_shader_parameter("tint_color", _last_modulate)

func _face_camera() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var to_cam := cam.global_position - _sprite.global_position
	to_cam.y = 0.0
	if to_cam.length_squared() > 0.0001:
		_sprite.global_rotation = Vector3(0.0, atan2(to_cam.x, to_cam.z), 0.0)

func get_damage() -> int:
	return stats.damage if stats else 1

func get_score_value() -> int:
	return stats.score_value if stats else 0

func _on_body_entered(body: Node3D) -> void:
	if is_dead:
		return
	if body.is_in_group("player"):
		apply_effect(body)

func apply_effect(target: Node3D) -> void:
	deal_damage(target)

func deal_damage(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	var target_health := target.get_node_or_null("Health")
	if target_health and target_health.has_method("take_damage"):
		target_health.take_damage(get_damage())

func take_damage(amount: int, hit_pos: Vector3 = Vector3.INF) -> void:
	if is_dead:
		return
	health -= amount
	var fx_pos := hit_pos if hit_pos != Vector3.INF else global_position + Vector3(0.0, 1.0, 0.0)
	if AudioManager:
		AudioManager.play_hit()
	if health <= 0:
		if JuiceManager:
			JuiceManager.spawn_hit_sparks(fx_pos, false)
			JuiceManager.notify_enemy_hit(true)
		die(true)
	else:
		flash_hit()
		if JuiceManager:
			JuiceManager.spawn_hit_sparks(fx_pos, false)
			JuiceManager.notify_enemy_hit(false)
			JuiceManager.shake_camera(0.06, 0.12)
			JuiceManager.hit_stop(0.03)

func die(killed_by_player: bool = false) -> void:
	if is_dead:
		return
	is_dead = true
	remove_from_group("enemies")
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if has_method("_clear_aim_beam"):
		call("_clear_aim_beam")
	if killed_by_player:
		_stop_enemy_audio()
		if AudioManager:
			AudioManager.play_enemy_death()
		var scene := get_tree().current_scene
		if scene and scene.has_method("on_enemy_killed"):
			scene.on_enemy_killed(get_score_value())
		if JuiceManager and JuiceManager.fx_enabled and _enemy_mat:
			JuiceManager.spawn_enemy_death(global_position + Vector3(0.0, 1.0, 0.0))
			JuiceManager.shake_camera(0.14, 0.22)
			JuiceManager.hit_stop(0.05)
			_play_dissolve_and_free()
			return
	queue_free()

func _stop_enemy_audio() -> void:
	for child in get_children():
		if child is AudioStreamPlayer3D:
			(child as AudioStreamPlayer3D).stop()

func _play_dissolve_and_free() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_enemy_mat.set_shader_parameter("flash_amount", 1.0)
	var tw := create_tween()
	tw.tween_method(_set_flash_amount, 1.0, 0.0, 0.1)
	tw.parallel().tween_method(_set_dissolve_amount, 0.0, 1.08, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)

func flash_hit() -> void:
	if not JuiceManager or not JuiceManager.fx_enabled:
		return
	if _enemy_mat:
		if _flash_tween and _flash_tween.is_valid():
			_flash_tween.kill()
		_set_flash_amount(1.0)
		_flash_tween = create_tween()
		_flash_tween.tween_interval(0.08)
		_flash_tween.tween_method(_set_flash_amount, 1.0, 0.0, 0.06)
	if _sprite:
		_sprite.scale = Vector3(1.18, 0.86, 1.0)
		var sq := create_tween()
		sq.tween_property(_sprite, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _set_flash_amount(value: float) -> void:
	if _enemy_mat:
		_enemy_mat.set_shader_parameter("flash_amount", value)

func _set_dissolve_amount(value: float) -> void:
	if _enemy_mat:
		_enemy_mat.set_shader_parameter("dissolve", value)
