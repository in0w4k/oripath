extends Area3D

signal player_entered_door

@export var stay_visible_when_closed: bool = false

@onready var col_shape: CollisionShape3D = $CollisionShape3D
@onready var left_hinge: Node3D = get_node_or_null("DoorModelRoot/LeftHinge")
@onready var right_hinge: Node3D = get_node_or_null("DoorModelRoot/RightHinge")
@onready var glow_portal: MeshInstance3D = get_node_or_null("DoorModelRoot/GlowPortal")
@onready var portal_halo: MeshInstance3D = get_node_or_null("DoorModelRoot/PortalHalo")
@onready var portal_light: OmniLight3D = get_node_or_null("DoorModelRoot/PortalLight")

var is_open: bool = false
var is_transitioning: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_disable_shadows_recursive(self)
	if left_hinge:
		left_hinge.rotation.y = 0.0
	if right_hinge:
		right_hinge.rotation.y = 0.0
	if glow_portal:
		glow_portal.visible = false
	if portal_halo:
		portal_halo.visible = false
	if portal_light:
		portal_light.visible = false
	visible = stay_visible_when_closed
	monitoring = false

func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)

func open_door() -> void:
	if is_open:
		return
	visible = true
	monitoring = true
	is_open = true

	if glow_portal:
		glow_portal.visible = true
		glow_portal.scale = Vector3(0.08, 1.0, 1.0)
	if portal_halo:
		portal_halo.visible = true
		portal_halo.scale = Vector3(0.15, 0.15, 1.0)
	if portal_light:
		portal_light.visible = true
		portal_light.light_energy = 0.0

	if JuiceManager:
		JuiceManager.spawn_win_burst(global_position)

	var tw := create_tween().set_parallel(true)
	if left_hinge:
		tw.tween_property(left_hinge, "rotation:y", deg_to_rad(-102.0), 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if right_hinge:
		tw.tween_property(right_hinge, "rotation:y", deg_to_rad(102.0), 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if glow_portal:
		tw.tween_property(glow_portal, "scale", Vector3.ONE, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if portal_halo:
		tw.tween_property(portal_halo, "scale", Vector3.ONE, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if portal_light:
		tw.tween_property(portal_light, "light_energy", 3.2, 0.75)

func _on_body_entered(body: Node3D) -> void:
	if not is_open or is_transitioning:
		return
	if body.is_in_group("player"):
		is_transitioning = true
		player_entered_door.emit()
