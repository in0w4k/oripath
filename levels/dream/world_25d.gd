extends Node3D

@onready var mobile_hud = $CanvasLayer/MobileHUD

func _ready() -> void:
	GameManager.is_game_over = false
	GameManager.reset_health()
	if JuiceManager:
		JuiceManager.apply_post_process_to_scene(self)
		JuiceManager.spawn_ambient_atmosphere(self, Vector3(0.0, 2.6, 0.0), Vector3(13.0, 3.0, 13.0), 22)
	if mobile_hud:
		mobile_hud.set_score_text("Ключи: %d / 2" % GameManager.collected_keys.size())
	GameManager.key_collected.connect(_on_key_collected)

func _on_key_collected(_key_id: int, total_keys: int) -> void:
	if mobile_hud:
		mobile_hud.set_score_text("Ключи: %d / 2" % total_keys)
