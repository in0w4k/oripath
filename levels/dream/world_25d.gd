extends Node3D

@onready var mobile_hud = $CanvasLayer/MobileHUD

func _ready() -> void:
	GameManager.is_game_over = false
	GameManager.reset_health()
	if AudioManager:
		AudioManager.set_paused_snapshot(false)
		AudioManager.play_level_music(1.0)
	if JuiceManager:
		JuiceManager.apply_post_process_to_scene(self)
		JuiceManager.spawn_ambient_atmosphere(self, Vector3(0.0, 2.6, 0.0), Vector3(13.0, 3.0, 13.0), 22)
	if GameManager and GameManager.should_show_touch_controls():
		var l1 := get_node_or_null("Label3D") as Label3D
		var l2 := get_node_or_null("Label3D2") as Label3D
		var l3 := get_node_or_null("Label3D3") as Label3D
		if l1: l1.text = "⟲"
		if l2: l2.text = "⟳"
		if l3: l3.text = "↺ ■"
	if mobile_hud:
		mobile_hud.set_score_text(tr("HUD_KEYS") % GameManager.collected_keys.size())
	GameManager.key_collected.connect(_on_key_collected)
	if LocaleManager and LocaleManager.has_signal("language_changed"):
		LocaleManager.language_changed.connect(func(_l: String) -> void:
			if mobile_hud:
				mobile_hud.set_score_text(tr("HUD_KEYS") % GameManager.collected_keys.size())
		)

func _on_key_collected(_key_id: int, total_keys: int) -> void:
	if mobile_hud:
		mobile_hud.set_score_text(tr("HUD_KEYS") % total_keys)
