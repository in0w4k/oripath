extends Area3D

@export_flags_3d_physics var obstacle_mask: int = 1
@export var speed: float = 16.0
@export var damage: int = 1
@export var hit_radius: float = 0.85
@export var max_lifetime: float = 4.0

var direction: Vector3 = Vector3.FORWARD
var life_timer: float = 0.0
var player: Node3D
var _ray_query: PhysicsRayQueryParameters3D
var _is_active: bool = false
var _owner_pool: ObjectPool = null

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.collision_mask = obstacle_mask
	_ray_query.collide_with_bodies = true
	_ray_query.collide_with_areas = false
	body_entered.connect(_on_body_entered)
	if _owner_pool == null:
		_is_active = true

func set_owner_pool(pool: ObjectPool) -> void:
	_owner_pool = pool

func on_pool_acquire() -> void:
	life_timer = 0.0
	_is_active = true
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")

func on_pool_release() -> void:
	_is_active = false
	life_timer = 0.0
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

func _despawn() -> void:
	if not _is_active:
		return
	_is_active = false
	if _owner_pool != null:
		_owner_pool.release(self)
	else:
		queue_free()

func setup(dir: Vector3, proj_speed: float, proj_damage: int, proj_hit_radius: float = 0.85, proj_lifetime: float = 4.0) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	speed = proj_speed
	damage = proj_damage
	hit_radius = proj_hit_radius
	max_lifetime = proj_lifetime
	life_timer = 0.0

func _physics_process(delta: float) -> void:
	if not _is_active:
		return
	life_timer += delta
	if life_timer >= max_lifetime:
		_despawn()
		return

	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")

	if is_instance_valid(player):
		var flat_dist := Vector2(
			player.global_position.x - global_position.x,
			player.global_position.z - global_position.z
		).length()
		if flat_dist <= hit_radius and absf(player.global_position.y - global_position.y) <= 1.6:
			if JuiceManager:
				JuiceManager.spawn_snowball_impact(global_position)
			_damage_player(player)
			_despawn()
			return

	var next_pos := global_position + direction * speed * delta

	var space_state := get_world_3d().direct_space_state
	_ray_query.from = global_position
	_ray_query.to = next_pos
	_ray_query.collision_mask = obstacle_mask

	var hit := space_state.intersect_ray(_ray_query)
	if not hit.is_empty():
		var collider: Object = hit.get("collider")
		if collider and collider is Node3D:
			var node := collider as Node3D
			if node.is_in_group("player"):
				if JuiceManager:
					JuiceManager.spawn_snowball_impact(hit.get("position", global_position))
				_damage_player(node)
				_despawn()
				return
			elif node.name != "Floor" and node.name != "Ceiling":
				if JuiceManager:
					JuiceManager.spawn_snowball_impact(hit.get("position", global_position))
				_despawn()
				return

	global_position = next_pos

	if is_instance_valid(player):
		var flat_dist_after := Vector2(
			player.global_position.x - global_position.x,
			player.global_position.z - global_position.z
		).length()
		if flat_dist_after <= hit_radius and absf(player.global_position.y - global_position.y) <= 1.6:
			if JuiceManager:
				JuiceManager.spawn_snowball_impact(global_position)
			_damage_player(player)
			_despawn()

func _on_body_entered(body: Node3D) -> void:
	if not _is_active:
		return
	if body.is_in_group("player"):
		if JuiceManager:
			JuiceManager.spawn_snowball_impact(global_position)
		_damage_player(body)
		_despawn()
	elif not body.is_in_group("enemies") and body.name != "Floor" and body.name != "Ceiling":
		if JuiceManager:
			JuiceManager.spawn_snowball_impact(global_position)
		_despawn()

func _damage_player(target: Node3D) -> void:
	var target_health := target.get_node_or_null("Health")
	if target_health and target_health.has_method("take_damage"):
		target_health.take_damage(damage)
