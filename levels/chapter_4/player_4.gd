extends CharacterBody3D

@export var stats: PlayerStats

@onready var camera: Camera3D = $Camera3D
@onready var menu: Control = get_node_or_null("CanvasLayer/Menu")
@onready var weapon: Node = get_node_or_null("Weapon")

var is_mobile: bool = false
var input_locked: bool = false
var _look_finger_id: int = -1
var _look_start_ms: int = 0
var _look_drag_dist: float = 0.0
var _was_on_floor: bool = true

var _shake_elapsed: float = 0.0
var _shake_duration: float = 0.0
var _shake_strength: float = 0.0

func _ready() -> void:
	is_mobile = GameManager.is_mobile_platform() if GameManager else OS.has_feature("mobile")
	if not is_mobile:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var fire_btn := get_node_or_null("CanvasLayer/SafeArea/Layout/TouchControls/FireButton")
	if fire_btn and fire_btn.has_signal("drag_moved"):
		fire_btn.drag_moved.connect(_on_fire_button_drag)
	if JuiceManager:
		JuiceManager.camera_shake_requested.connect(_on_camera_shake_requested)
		JuiceManager.fx_toggled.connect(_on_fx_toggled)

func _on_fire_button_drag(relative: Vector2) -> void:
	if input_locked or get_tree().paused or (menu and menu.visible):
		return
	_apply_touch_look(relative)

func _apply_touch_look(relative: Vector2) -> void:
	var touch_sens := stats.touch_look_sensitivity if stats else 0.0045
	# Slightly quicker yaw than pitch feels much more controllable on touchscreens
	rotate_y(-relative.x * touch_sens * 1.25)
	camera.rotate_x(-relative.y * touch_sens * 0.9)
	camera.rotation.x = clampf(camera.rotation.x, -PI / 2.2, PI / 2.2)

func set_input_locked(locked: bool) -> void:
	input_locked = locked
	_look_finger_id = -1
	set_physics_process(not locked)
	if weapon:
		weapon.set_process(not locked)
	if locked:
		velocity = Vector3.ZERO
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not is_mobile and not get_tree().paused and (not menu or not menu.visible):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_camera_shake_requested(strength: float, duration: float) -> void:
	if duration <= 0.0 or strength <= 0.0:
		return
	if _shake_elapsed < _shake_duration and _shake_strength > strength:
		return
	_shake_strength = strength
	_shake_duration = duration
	_shake_elapsed = 0.0

func _on_fx_toggled(enabled: bool) -> void:
	if not enabled:
		_shake_duration = 0.0
		_shake_elapsed = 0.0
		if camera:
			camera.h_offset = 0.0
			camera.v_offset = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_PAUSED:
		_look_finger_id = -1

func _process(delta: float) -> void:
	if not is_mobile and not input_locked and not get_tree().paused:
		if menu and not menu.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_camera_shake(delta)

func _update_camera_shake(delta: float) -> void:
	if not camera:
		return
	if _shake_duration <= 0.0 or _shake_elapsed >= _shake_duration:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	_shake_elapsed += delta
	var t := clampf(_shake_elapsed / _shake_duration, 0.0, 1.0)
	var k := 1.0 - t
	var mag := _shake_strength * k * k
	camera.h_offset = randf_range(-mag, mag)
	camera.v_offset = randf_range(-mag, mag)

func _unhandled_input(event: InputEvent) -> void:
	if input_locked or get_tree().paused or (menu and menu.visible):
		return

	var mouse_sens := stats.mouse_sensitivity if stats else 0.002

	if is_mobile:
		if event is InputEventScreenTouch:
			if event.pressed and _look_finger_id == -1:
				var min_look_x := get_viewport().get_visible_rect().size.x * 0.32
				if event.position.x > min_look_x:
					_look_finger_id = event.index
					_look_start_ms = Time.get_ticks_msec()
					_look_drag_dist = 0.0
			elif not event.pressed and event.index == _look_finger_id:
				var tap_ms := Time.get_ticks_msec() - _look_start_ms
				_look_finger_id = -1
				if tap_ms <= 240 and _look_drag_dist < 28.0:
					if weapon and weapon.has_method("shoot_at_screen_pos"):
						weapon.shoot_at_screen_pos(event.position)
		elif event is InputEventScreenDrag and event.index == _look_finger_id:
			_look_drag_dist += event.relative.length()
			_apply_touch_look(event.relative)
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sens)
		camera.rotate_x(-event.relative.y * mouse_sens)
		camera.rotation.x = clampf(camera.rotation.x, -PI / 2.2, PI / 2.2)

func _physics_process(delta: float) -> void:
	var move_speed := stats.move_speed if stats else 5.2
	var jump_vel := stats.jump_velocity if stats else 4.5

	if not is_on_floor():
		velocity += get_gravity() * delta

	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = jump_vel
		if AudioManager:
			AudioManager.play_jump()
		if JuiceManager:
			JuiceManager.spawn_landing_dust(global_position + Vector3(0.0, -0.60, 0.0))

	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		velocity.z = move_toward(velocity.z, 0.0, move_speed)

	move_and_slide()

	var now_on_floor := is_on_floor()
	if not _was_on_floor and now_on_floor:
		if AudioManager:
			AudioManager.play_land()
		if JuiceManager:
			JuiceManager.spawn_landing_dust(global_position + Vector3(0.0, -0.60, 0.0))
	_was_on_floor = now_on_floor
