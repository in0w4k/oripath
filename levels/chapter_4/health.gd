extends Node3D

signal health_changed(current: int, max_hp: int)
signal died

@export var stats: PlayerStats

var max_health: int = 3
var current_health: int = 3
var is_invincible: bool = false
var is_dead: bool = false

func _ready() -> void:
	max_health = stats.max_health if stats else 3
	current_health = max_health
	health_changed.emit.call_deferred(current_health, max_health)

func take_damage(amount: int) -> void:
	if is_invincible or is_dead or current_health <= 0:
		return

	max_health = stats.max_health if stats else max_health
	current_health = clampi(current_health - amount, 0, max_health)
	health_changed.emit(current_health, max_health)

	if current_health == 0:
		if JuiceManager:
			var p := get_parent() as Node3D
			if p:
				JuiceManager.spawn_enemy_death(p.global_position + Vector3(0.0, 0.5, 0.0))
			JuiceManager.shake_camera(0.26, 0.35)
		_trigger_arena_death()
	else:
		if JuiceManager:
			JuiceManager.shake_camera(0.20, 0.24)
			JuiceManager.hit_stop(0.045)
		if AudioManager:
			AudioManager.play_hurt()
		elif has_node("HurtSound"):
			$HurtSound.bus = &"SFX"
			$HurtSound.pitch_scale = randf_range(0.92, 1.08)
			$HurtSound.play()
		_trigger_invincibility()

func _trigger_arena_death() -> void:
	is_dead = true
	is_invincible = true
	died.emit()

	if AudioManager:
		AudioManager.play_death()
	elif has_node("HurtSound"):
		$HurtSound.bus = &"SFX"
		$HurtSound.play()

	var player_node := get_parent()
	if player_node:
		player_node.set_physics_process(false)
		player_node.set_process(false)
		player_node.set_process_unhandled_input(false)
		var weapon := player_node.get_node_or_null("Weapon")
		if weapon:
			weapon.set_process(false)

	var canvas: CanvasLayer = player_node.get_node_or_null("CanvasLayer") if player_node else null
	var crt: ColorRect = canvas.get_node_or_null("ColorRect") if canvas else null

	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.0, 0.0, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var title := Label.new()
	title.text = GameManager.get_death_message() if GameManager and GameManager.has_method("get_death_message") else "ВЫ ПОГИБЛИ"
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.96, 0.92, 0.92, 1.0))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	bg.add_child(title)

	if canvas:
		canvas.add_child(bg)
		if crt:
			canvas.move_child(bg, crt.get_index())
	else:
		get_tree().root.add_child(bg)

	var tw := create_tween()
	tw.tween_property(bg, "color", Color(0.0, 0.0, 0.0, 1.0), 0.35)

	await get_tree().create_timer(1.05, true, false, true).timeout
	if is_inside_tree():
		get_tree().reload_current_scene()

func heal(amount: int) -> void:
	max_health = stats.max_health if stats else max_health
	if is_dead or current_health <= 0 or current_health >= max_health:
		return
	current_health = clampi(current_health + amount, 0, max_health)
	health_changed.emit(current_health, max_health)
	if AudioManager:
		AudioManager.play_heal()
	elif has_node("HealSound"):
		$HealSound.bus = &"SFX"
		$HealSound.play()

func _trigger_invincibility() -> void:
	var inv_time := stats.invincibility_duration if stats else 0.6
	is_invincible = true
	await get_tree().create_timer(inv_time).timeout
	is_invincible = false
