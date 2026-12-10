extends Area3D

@export var stats: PickupStats

var _bob_time: float = 0.0
@onready var _sprite: Sprite3D = get_node_or_null("Sprite3D")

func _ready() -> void:
	add_to_group("chapter4_pickups")
	_bob_time = randf() * TAU
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if _sprite:
		_bob_time += delta * 2.6
		_sprite.position.y = 0.44 + sin(_bob_time) * 0.08

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		var h := body.get_node_or_null("Health")
		var sfx := body.get_node_or_null("PickupSound")
		var heal_amount := stats.amount if stats else 2
		if h and h.has_method("heal"):
			if h.current_health < h.max_health:
				h.heal(heal_amount)
				if JuiceManager:
					JuiceManager.spawn_pickup(global_position + Vector3(0.0, 0.4, 0.0), "heal")
				if not AudioManager and sfx:
					sfx.play()
				queue_free()
