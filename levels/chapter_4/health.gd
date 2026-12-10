extends Node3D

signal health_changed(current: int, max_hp: int)
signal died

@export var stats: PlayerStats

var max_health: int = 3
var current_health: int = 3
var is_invincible: bool = false
var is_dead: bool = false
var _inv_token: int = 0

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
		is_dead = true
		is_invincible = true
		if JuiceManager:
			var p := get_parent() as Node3D
			if p:
				JuiceManager.spawn_enemy_death(p.global_position + Vector3(0.0, 0.5, 0.0))
			JuiceManager.shake_camera(0.26, 0.35)
		if AudioManager:
			AudioManager.play_death()
		elif has_node("HurtSound"):
			$HurtSound.bus = &"SFX"
			$HurtSound.play()
		died.emit()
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
		_trigger_invincibility(stats.invincibility_duration if stats else 0.6)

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

func revive(hp_amount: int = 1, invincibility_sec: float = 2.4) -> void:
	max_health = stats.max_health if stats else max_health
	is_dead = false
	current_health = clampi(hp_amount, 1, max_health)
	health_changed.emit(current_health, max_health)
	if AudioManager:
		AudioManager.play_heal()
	_trigger_invincibility(invincibility_sec)

func grant_spawn_protection(duration: float = 2.8) -> void:
	if is_dead:
		return
	_trigger_invincibility(duration)

func _trigger_invincibility(duration: float) -> void:
	_inv_token += 1
	var my_token := _inv_token
	is_invincible = true
	await get_tree().create_timer(maxf(duration, 0.05), false).timeout
	if is_inside_tree() and _inv_token == my_token and not is_dead:
		is_invincible = false
