extends Control

# Large, responsive floating virtual joystick:
# Covers a generous bottom-left touch zone and snaps directly under the player's thumb on press.
@export var max_radius: float = 122.0
@export var knob_radius: float = 56.0
@export var deadzone: float = 0.10
@export var dynamic_floating: bool = true

var is_dragging: bool = false
var active_finger: int = -1
var stick_origin: Vector2 = Vector2.ZERO
var knob_offset: Vector2 = Vector2.ZERO

func _ready() -> void:
	custom_minimum_size = Vector2(520, 440)
	_reset_origin()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not is_dragging:
		_reset_origin()
	elif what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_dragging:
			_release_stick()

func _reset_origin() -> void:
	var pad := max_radius + 36.0
	stick_origin = Vector2(pad + 18.0, maxf(pad, size.y - pad - 12.0))

func _process(_delta: float) -> void:
	if not is_dragging:
		var input_vec := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		var target_offset := input_vec * max_radius
		if (knob_offset - target_offset).length_squared() > 0.01:
			knob_offset = target_offset
			queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and active_finger == -1:
			active_finger = event.index
			is_dragging = true
			_begin_stick(event.position)
			accept_event()
		elif not event.pressed and event.index == active_finger:
			_release_stick()
			accept_event()
	elif event is InputEventScreenDrag and event.index == active_finger:
		_update_stick(event.position)
		accept_event()
	elif not OS.has_feature("mobile") and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			is_dragging = true
			_begin_stick(event.position)
		else:
			_release_stick()
		accept_event()
	elif not OS.has_feature("mobile") and event is InputEventMouseMotion and is_dragging and active_finger == -1:
		_update_stick(event.position)
		accept_event()

func _begin_stick(local_pos: Vector2) -> void:
	if dynamic_floating:
		var pad := max_radius + 26.0
		stick_origin = Vector2(
			clampf(local_pos.x, pad, maxf(pad, size.x - pad)),
			clampf(local_pos.y, pad, maxf(pad, size.y - pad))
		)
	else:
		_reset_origin()
	_update_stick(local_pos)

func _update_stick(local_pos: Vector2) -> void:
	var delta := (local_pos - stick_origin).limit_length(max_radius)
	knob_offset = delta
	queue_redraw()
	var vec := delta / max_radius
	_apply_axis("ui_left", "ui_right", vec.x)
	_apply_axis("ui_up", "ui_down", vec.y)

func _apply_axis(neg_action: String, pos_action: String, val: float) -> void:
	if val < -deadzone:
		var strength := clampf((-val - deadzone) / (1.0 - deadzone), 0.0, 1.0)
		Input.action_press(neg_action, strength)
		Input.action_release(pos_action)
	elif val > deadzone:
		var strength := clampf((val - deadzone) / (1.0 - deadzone), 0.0, 1.0)
		Input.action_press(pos_action, strength)
		Input.action_release(neg_action)
	else:
		Input.action_release(neg_action)
		Input.action_release(pos_action)

func _release_stick() -> void:
	is_dragging = false
	active_finger = -1
	knob_offset = Vector2.ZERO
	_reset_origin()
	Input.action_release("ui_left")
	Input.action_release("ui_right")
	Input.action_release("ui_up")
	Input.action_release("ui_down")
	queue_redraw()

func _draw() -> void:
	if stick_origin == Vector2.ZERO:
		_reset_origin()
	var base_r := max_radius + 24.0
	var base_alpha := 0.50 if is_dragging else 0.34
	var ring_alpha := 0.95 if is_dragging else 0.78

	draw_circle(stick_origin, base_r, Color(0.04, 0.04, 0.04, base_alpha))
	draw_arc(stick_origin, base_r, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, ring_alpha), 5.0, true)

	var knob_pos := stick_origin + knob_offset
	var knob_col := Color(1.0, 1.0, 1.0, 0.96) if is_dragging else Color(0.88, 0.88, 0.88, 0.82)
	draw_circle(knob_pos, knob_radius, knob_col)
	draw_arc(knob_pos, knob_radius, 0.0, TAU, 36, Color(0.05, 0.05, 0.05, 0.95), 4.0, true)
