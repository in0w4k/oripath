extends Area3D

@export var stats: PickupStats

var _bob_time: float = 0.0
@onready var _label: Label3D = get_node_or_null("Label3D")

func _ready() -> void:
	add_to_group("chapter4_pickups")
	_bob_time = randf() * TAU
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	_bob_time += delta * 2.6
	if _label:
		_label.position.y = 0.48 + sin(_bob_time) * 0.05

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		var w := body.get_node_or_null("Weapon")
		var sfx := body.get_node_or_null("PickupSound")
		var ammo_amount := stats.amount if stats else 8
		if w and w.has_method("add_ammo"):
			w.add_ammo(ammo_amount)
			if JuiceManager:
				JuiceManager.spawn_pickup(global_position + Vector3(0.0, 0.4, 0.0), "ammo")
			if AudioManager:
				AudioManager.play_pickup()
			elif sfx:
				sfx.play()
			queue_free()
