extends Area3D

@onready var text_label: Label3D = $TextLabel

var speed: float = 25.0
var damage: int = 1
var max_lifetime: float = 2.2
var direction: Vector3 = Vector3.FORWARD

var _ray_query: PhysicsRayQueryParameters3D
var _base_exclude: Array[RID] = []

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.collide_with_areas = true
	_ray_query.collide_with_bodies = true
	_base_exclude = [self.get_rid()]
	var player := get_tree().get_first_node_in_group("player")
	if player is CollisionObject3D:
		_base_exclude.append((player as CollisionObject3D).get_rid())
	get_tree().create_timer(max_lifetime).timeout.connect(queue_free)

func setup(word_text: String, bullet_speed: float = 25.0, bullet_damage: int = 1, bullet_lifetime: float = 2.2) -> void:
	speed = bullet_speed
	damage = bullet_damage
	max_lifetime = bullet_lifetime
	if not text_label:
		text_label = get_node_or_null("TextLabel")
	if text_label:
		text_label.text = word_text

func _physics_process(delta: float) -> void:
	var step_dist := speed * delta
	var next_pos := global_position + direction * step_dist
	if _sweep_step(global_position, next_pos):
		return
	global_position = next_pos

func _sweep_step(from_pos: Vector3, to_pos: Vector3) -> bool:
	var space_state := get_world_3d().direct_space_state
	var exclude_rids: Array[RID] = _base_exclude.duplicate()

	var cursor := from_pos
	for _attempt in range(4):
		_ray_query.from = cursor
		_ray_query.to = to_pos
		_ray_query.exclude = exclude_rids
		var hit := space_state.intersect_ray(_ray_query)
		if hit.is_empty():
			return false

		var collider: Object = hit.get("collider")
		var hit_pos: Vector3 = hit.get("position", to_pos)
		if collider is Hazard and not (collider as Hazard).is_dead:
			global_position = hit_pos
			(collider as Hazard).take_damage(damage, hit_pos)
			queue_free()
			return true

		if collider is Node:
			var n := collider as Node
			if n.is_in_group("player") or n.name == "Floor" or n.name == "Ceiling" or n is Area3D:
				var hit_rid: RID = hit.get("rid", RID())
				if hit_rid.is_valid():
					exclude_rids.append(hit_rid)
				elif collider is CollisionObject3D:
					exclude_rids.append((collider as CollisionObject3D).get_rid())
				cursor = hit_pos + direction * 0.02
				continue

		global_position = hit_pos
		if JuiceManager:
			JuiceManager.spawn_hit_sparks(hit_pos, true)
		queue_free()
		return true

	return false

func _on_area_entered(area: Area3D) -> void:
	if area is Hazard and not (area as Hazard).is_dead:
		(area as Hazard).take_damage(damage, global_position)
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") or body.name == "Floor" or body.name == "Ceiling":
		return
	if JuiceManager:
		JuiceManager.spawn_hit_sparks(global_position, true)
	queue_free()
