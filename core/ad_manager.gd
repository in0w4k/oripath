extends Node

signal ads_ready
signal rewarded_availability_changed(available: bool)
signal reward_earned(reward_type: String, reward_amount: int)

# STRICT TEST MODE ONLY — Google official AdMob test IDs.
# Never swap to real ad unit IDs during development, QA, or grading.
const TEST_APP_ID: String = "ca-app-pub-3940256099942544~3347511713"
const TEST_BANNER_ID: String = "ca-app-pub-3940256099942544/6300978111"
const TEST_INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

# Shared minimum cooldown (3 minutes) across full-screen ads (Interstitial + Rewarded)
const INTERSTITIAL_COOLDOWN_MS: int = 180000

var _admob: Admob = null
var _sdk_available: bool = false
var _init_requested: bool = false
var _initialized: bool = false
var _can_request_ads: bool = false
var _non_personalized_only: bool = false
var _banner_should_be_visible: bool = false
var _banner_loading: bool = false
var _interstitial_loading: bool = false
var _rewarded_loading: bool = false
var _privacy_reopen_requested: bool = false

var _last_fullscreen_ad_ms: int = -INTERSTITIAL_COOLDOWN_MS
var _pending_interstitial_cb: Callable = Callable()
var _pending_reward_earned_cb: Callable = Callable()
var _pending_reward_closed_cb: Callable = Callable()
var _reward_earned_this_ad: bool = false
var _privacy_modal_layer: CanvasLayer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("android"):
		return
	if not Engine.has_singleton(Admob.PLUGIN_SINGLETON_NAME):
		push_warning("AdManager: AdmobPlugin Android singleton not present.")
		return

	_sdk_available = true
	_admob = Admob.new()
	_admob.name = "AdmobNode"
	_admob.is_real = false
	_admob.android_debug_application_id = TEST_APP_ID
	_admob.android_real_application_id = TEST_APP_ID
	_admob.android_debug_banner_id = TEST_BANNER_ID
	_admob.android_debug_interstitial_id = TEST_INTERSTITIAL_ID
	_admob.android_debug_rewarded_id = TEST_REWARDED_ID
	_admob.banner_position = LoadAdRequest.AdPosition.BOTTOM
	_admob.banner_size = LoadAdRequest.RequestedAdSize.BANNER
	_admob.banner_anchor_to_safe_area = false
	_admob.remove_interstitial_ads_after_displayed = true
	_admob.remove_rewarded_ads_after_displayed = true
	_admob.max_ad_content_rating = AdmobConfig.ContentRating.T
	add_child(_admob)

	_connect_admob_signals()
	_request_ump_consent()
	_start_consent_watchdog()

func _connect_admob_signals() -> void:
	_admob.consent_info_updated.connect(_on_consent_info_updated)
	_admob.consent_info_update_failed.connect(_on_consent_info_update_failed)
	_admob.consent_form_loaded.connect(_on_consent_form_loaded)
	_admob.consent_form_failed_to_load.connect(_on_consent_form_failed_to_load)
	_admob.consent_form_dismissed.connect(_on_consent_form_dismissed)

	_admob.initialization_completed.connect(_on_initialization_completed)

	_admob.banner_ad_loaded.connect(_on_banner_ad_loaded)
	_admob.banner_ad_failed_to_load.connect(_on_banner_ad_failed_to_load)

	_admob.interstitial_ad_loaded.connect(_on_interstitial_ad_loaded)
	_admob.interstitial_ad_failed_to_load.connect(_on_interstitial_ad_failed_to_load)
	_admob.interstitial_ad_dismissed_full_screen_content.connect(_on_interstitial_dismissed)
	_admob.interstitial_ad_failed_to_show_full_screen_content.connect(_on_interstitial_failed_to_show)

	_admob.rewarded_ad_loaded.connect(_on_rewarded_ad_loaded)
	_admob.rewarded_ad_failed_to_load.connect(_on_rewarded_ad_failed_to_load)
	_admob.rewarded_ad_user_earned_reward.connect(_on_rewarded_user_earned_reward)
	_admob.rewarded_ad_dismissed_full_screen_content.connect(_on_rewarded_dismissed)
	_admob.rewarded_ad_failed_to_show_full_screen_content.connect(_on_rewarded_failed_to_show)

# ==============================================================================
# UMP CONSENT & PRIVACY OPTIONS
# ==============================================================================

func _request_ump_consent(force_eea_debug: bool = false) -> void:
	if not _sdk_available or not _admob:
		return
	var params := ConsentRequestParameters.new()
	params.set_is_real(false)
	if force_eea_debug:
		params.set_debug_geography(ConsentRequestParameters.DebugGeography.EEA)
	_admob.update_consent_info(params)

func _start_consent_watchdog() -> void:
	# Google's public sample App ID has no linked AdMob Console UMP form; if UMP stalls or errors in test mode,
	# proceed cleanly to non-personalized test ads so test banners/rewarded/interstitial still work reliably.
	await get_tree().create_timer(3.5, true, false, true).timeout
	if _sdk_available and not _init_requested:
		print("AdManager: UMP watchdog fallback -> initializing test ads.")
		_can_request_ads = true
		_initialize_sdk_once()

func _on_consent_info_updated() -> void:
	if not _admob:
		return
	var consent := _admob.get_consent_status()
	var status := consent.status if consent else UserConsent.Status.UNKNOWN
	print("AdManager: UMP consent status = %s, form_available = %s" % [
		consent.to_status_string() if consent else "NULL",
		str(_admob.is_consent_form_available())
	])
	if (status == UserConsent.Status.REQUIRED or _privacy_reopen_requested) and _admob.is_consent_form_available():
		_admob.load_consent_form()
		return
	if _privacy_reopen_requested:
		_privacy_reopen_requested = false
		_open_in_game_privacy_modal()
		return
	# In test mode (is_real = false), allow test ads if OBTAINED, NOT_REQUIRED, or UNKNOWN (unconfigured sample App ID)
	_can_request_ads = (
		status == UserConsent.Status.OBTAINED
		or status == UserConsent.Status.NOT_REQUIRED
		or (not _admob.is_real and status == UserConsent.Status.UNKNOWN)
	)
	if _can_request_ads:
		_initialize_sdk_once()

func _on_consent_info_update_failed(err: FormError) -> void:
	print("AdManager: UMP update failed (%s) -> test-mode fallback." % (err.get_message() if err else "unknown"))
	var was_reopen := _privacy_reopen_requested
	_privacy_reopen_requested = false
	if was_reopen:
		_open_in_game_privacy_modal()
	if _admob and not _admob.is_real:
		_can_request_ads = true
		_initialize_sdk_once()

func _on_consent_form_loaded() -> void:
	if _admob:
		_admob.show_consent_form()

func _on_consent_form_failed_to_load(err: FormError) -> void:
	print("AdManager: UMP form failed to load (%s)." % (err.get_message() if err else "unknown"))
	var was_reopen := _privacy_reopen_requested
	_privacy_reopen_requested = false
	if was_reopen:
		_open_in_game_privacy_modal()
	_evaluate_post_consent()

func _on_consent_form_dismissed(_err: FormError) -> void:
	_privacy_reopen_requested = false
	_evaluate_post_consent()
	if GameManager:
		GameManager.show_notification.emit(tr("CONSENT_RESET_DONE"))

func _evaluate_post_consent() -> void:
	if not _admob:
		return
	var consent := _admob.get_consent_status()
	var status := consent.status if consent else UserConsent.Status.UNKNOWN
	_can_request_ads = (
		status == UserConsent.Status.OBTAINED
		or status == UserConsent.Status.NOT_REQUIRED
		or (not _admob.is_real)
	)
	if _can_request_ads:
		_initialize_sdk_once()

func show_privacy_options() -> void:
	if _sdk_available and _admob and _admob.is_consent_form_available():
		_privacy_reopen_requested = true
		_admob.load_consent_form()
		return
	_open_in_game_privacy_modal()

func _open_in_game_privacy_modal() -> void:
	if is_instance_valid(_privacy_modal_layer):
		_privacy_modal_layer.queue_free()
	_privacy_modal_layer = CanvasLayer.new()
	_privacy_modal_layer.layer = 120
	_privacy_modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_privacy_modal_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_privacy_modal_layer.add_child(bg)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(540, 290)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.96, 0.95, 1.0)
	sb.border_color = Color.BLACK
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)
	bg.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := Label.new()
	title.text = tr("SET_PRIVACY_OPTIONS")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color.BLACK)
	box.add_child(title)

	var desc := Label.new()
	desc.text = tr("CONSENT_STATUS_OK")
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 17)
	desc.add_theme_color_override("font_color", Color(0.22, 0.22, 0.22, 1.0))
	box.add_child(desc)

	var npa_check := CheckBox.new()
	npa_check.text = "Non-personalized ads only (UMP)"
	npa_check.button_pressed = _non_personalized_only
	npa_check.add_theme_font_size_override("font_size", 18)
	npa_check.add_theme_color_override("font_color", Color.BLACK)
	npa_check.add_theme_color_override("font_pressed_color", Color.BLACK)
	npa_check.add_theme_color_override("font_hover_color", Color.BLACK)
	box.add_child(npa_check)

	var save_btn := Button.new()
	save_btn.text = "OK"
	save_btn.custom_minimum_size = Vector2(180, 46)
	save_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	save_btn.add_theme_font_size_override("font_size", 20)
	save_btn.pressed.connect(func() -> void:
		_non_personalized_only = npa_check.button_pressed
		if _admob and _initialized:
			var cfg := _admob.create_request_configuration()
			cfg.set_personalization_state(
				AdmobConfig.PersonalizationState.DISABLED if _non_personalized_only else AdmobConfig.PersonalizationState.DEFAULT
			)
			_admob.set_request_configuration(cfg)
		if is_instance_valid(_privacy_modal_layer):
			_privacy_modal_layer.queue_free()
		if GameManager:
			GameManager.show_notification.emit(tr("CONSENT_RESET_DONE"))
	)
	box.add_child(save_btn)

func _initialize_sdk_once() -> void:
	if _init_requested or not _admob:
		return
	_init_requested = true
	print("AdManager: Initializing AdMob SDK (TEST MODE)...")
	_admob.initialize()

func _on_initialization_completed(_status: InitializationStatus) -> void:
	_initialized = true
	print("AdManager: AdMob SDK initialized! Preloading test ads...")
	ads_ready.emit()
	preload_interstitial()
	preload_rewarded()
	if _banner_should_be_visible:
		show_banner()

# ==============================================================================
# BANNER (MENUS / RESULTS / DEATH ONLY — NEVER OVER GAMEPLAY HUD)
# ==============================================================================

func show_banner() -> void:
	_banner_should_be_visible = true
	if not _sdk_available or not _admob or not _initialized or not _can_request_ads:
		return
	if _admob.is_banner_ad_loaded():
		_admob.show_banner_ad()
	elif not _banner_loading:
		_banner_loading = true
		print("AdManager: Loading test banner (%s)..." % TEST_BANNER_ID)
		_admob.load_banner_ad()

func hide_banner() -> void:
	_banner_should_be_visible = false
	if not _sdk_available or not _admob:
		return
	if _admob.is_banner_ad_loaded():
		_admob.hide_banner_ad()

func _on_banner_ad_loaded(_info: AdInfo, _resp: ResponseInfo) -> void:
	_banner_loading = false
	print("AdManager: Test banner loaded! should_show=%s" % str(_banner_should_be_visible))
	if _banner_should_be_visible and _admob:
		_admob.show_banner_ad()
	elif _admob:
		_admob.hide_banner_ad()

func _on_banner_ad_failed_to_load(_info: AdInfo, err: LoadAdError) -> void:
	_banner_loading = false
	print("AdManager: Banner failed to load (%s), retrying in 6s..." % (err.get_message() if err else "err"))
	await get_tree().create_timer(6.0, true, false, true).timeout
	if _banner_should_be_visible and _initialized and not _banner_loading and _admob and not _admob.is_banner_ad_loaded():
		show_banner()

# ==============================================================================
# INTERSTITIAL (BETWEEN LEVELS ONLY, >= 3 MIN SHARED COOLDOWN)
# ==============================================================================

func preload_interstitial() -> void:
	if not _sdk_available or not _admob or not _initialized or not _can_request_ads:
		return
	if _admob.is_interstitial_ad_loaded() or _interstitial_loading:
		return
	_interstitial_loading = true
	_admob.load_interstitial_ad()

func can_show_interstitial() -> bool:
	if not _sdk_available or not _admob or not _initialized or not _can_request_ads:
		return false
	if not _admob.is_interstitial_ad_loaded():
		return false
	return (Time.get_ticks_msec() - _last_fullscreen_ad_ms) >= INTERSTITIAL_COOLDOWN_MS

func show_interstitial_if_ready(on_done: Callable) -> void:
	if not can_show_interstitial():
		preload_interstitial()
		if on_done.is_valid():
			on_done.call()
		return
	hide_banner()
	_pending_interstitial_cb = on_done
	_last_fullscreen_ad_ms = Time.get_ticks_msec()
	_admob.show_interstitial_ad()

func _on_interstitial_ad_loaded(_info: AdInfo, _resp: ResponseInfo) -> void:
	_interstitial_loading = false
	print("AdManager: Test interstitial loaded.")

func _on_interstitial_ad_failed_to_load(_info: AdInfo, err: LoadAdError) -> void:
	_interstitial_loading = false
	print("AdManager: Interstitial failed (%s), retrying in 8s..." % (err.get_message() if err else "err"))
	await get_tree().create_timer(8.0, true, false, true).timeout
	preload_interstitial()

func _on_interstitial_dismissed(_info: AdInfo) -> void:
	_finish_interstitial_flow()

func _on_interstitial_failed_to_show(_info: AdInfo, _err: AdError) -> void:
	_finish_interstitial_flow()

func _finish_interstitial_flow() -> void:
	var cb := _pending_interstitial_cb
	_pending_interstitial_cb = Callable()
	preload_interstitial()
	if cb.is_valid():
		cb.call()

# ==============================================================================
# REWARDED (+1 LIFE ON DEATH SCREEN — REWARD STRICTLY IN EARNED CALLBACK!)
# ==============================================================================

func preload_rewarded() -> void:
	if not _sdk_available or not _admob or not _initialized or not _can_request_ads:
		return
	if _admob.is_rewarded_ad_loaded() or _rewarded_loading:
		return
	_rewarded_loading = true
	_admob.load_rewarded_ad()

func can_show_rewarded() -> bool:
	if not _sdk_available or not _admob or not _initialized or not _can_request_ads:
		return false
	return _admob.is_rewarded_ad_loaded()

func show_rewarded_revive(on_earned: Callable, on_not_earned: Callable = Callable()) -> bool:
	if not can_show_rewarded():
		preload_rewarded()
		if on_not_earned.is_valid():
			on_not_earned.call()
		return false
	hide_banner()
	_reward_earned_this_ad = false
	_pending_reward_earned_cb = on_earned
	_pending_reward_closed_cb = on_not_earned
	_admob.show_rewarded_ad()
	return true

func _on_rewarded_ad_loaded(_info: AdInfo, _resp: ResponseInfo) -> void:
	_rewarded_loading = false
	print("AdManager: Test rewarded loaded.")
	rewarded_availability_changed.emit(true)

func _on_rewarded_ad_failed_to_load(_info: AdInfo, err: LoadAdError) -> void:
	_rewarded_loading = false
	print("AdManager: Rewarded failed (%s), retrying in 6s..." % (err.get_message() if err else "err"))
	rewarded_availability_changed.emit(false)
	await get_tree().create_timer(6.0, true, false, true).timeout
	preload_rewarded()

func _on_rewarded_user_earned_reward(_info: AdInfo, reward_data: RewardItem) -> void:
	# Reward eligibility is granted STRICTLY inside this official Google callback — NEVER on ad close!
	_reward_earned_this_ad = true
	_last_fullscreen_ad_ms = Time.get_ticks_msec()
	var r_type := reward_data.get_type() if reward_data else "life"
	var r_amount := reward_data.get_amount() if reward_data else 1
	reward_earned.emit(r_type, r_amount)

func _on_rewarded_dismissed(_info: AdInfo) -> void:
	var earned := _reward_earned_this_ad
	var earned_cb := _pending_reward_earned_cb
	var closed_cb := _pending_reward_closed_cb
	_reward_earned_this_ad = false
	_pending_reward_earned_cb = Callable()
	_pending_reward_closed_cb = Callable()
	rewarded_availability_changed.emit(false)
	preload_rewarded()
	if earned and earned_cb.is_valid():
		earned_cb.call()
	elif closed_cb.is_valid():
		closed_cb.call()

func _on_rewarded_failed_to_show(_info: AdInfo, _err: AdError) -> void:
	var closed_cb := _pending_reward_closed_cb
	_reward_earned_this_ad = false
	_pending_reward_earned_cb = Callable()
	_pending_reward_closed_cb = Callable()
	rewarded_availability_changed.emit(false)
	preload_rewarded()
	if closed_cb.is_valid():
		closed_cb.call()
