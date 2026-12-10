extends Node

signal ads_ready
signal rewarded_availability_changed(available: bool)
signal reward_earned(reward_type: String, reward_amount: int)

# STRICT TEST MODE ONLY — Google official AdMob test IDs.
# Never swap to real ad unit IDs during development, QA, or grading.
const TEST_APP_ID: String = "ca-app-pub-3940256099942544~3347511713"
const TEST_BANNER_ID: String = "ca-app-pub-3940256099942544/2014213617"
const TEST_INTERSTITIAL_ID: String = "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID: String = "ca-app-pub-3940256099942544/5224354917"

# Shared minimum cooldown (3 minutes) across full-screen ads (Interstitial + Rewarded)
const INTERSTITIAL_COOLDOWN_MS: int = 180000

var _admob: Admob = null
var _sdk_available: bool = false
var _initialized: bool = false
var _can_request_ads: bool = false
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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("android"):
		return
	if not Engine.has_singleton(Admob.PLUGIN_SINGLETON_NAME):
		push_warning("AdManager: AdmobPlugin Android singleton not present (running without native ads).")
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
	_admob.banner_anchor_to_safe_area = true
	_admob.remove_interstitial_ads_after_displayed = true
	_admob.remove_rewarded_ads_after_displayed = true
	_admob.max_ad_content_rating = AdmobConfig.ContentRating.T
	add_child(_admob)

	_connect_admob_signals()
	_request_ump_consent()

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

func _on_consent_info_updated() -> void:
	if not _admob:
		return
	var consent := _admob.get_consent_status()
	var status := consent.status if consent else UserConsent.Status.UNKNOWN
	if status == UserConsent.Status.REQUIRED or _privacy_reopen_requested:
		if _admob.is_consent_form_available():
			_admob.load_consent_form()
			return
	_privacy_reopen_requested = false
	_can_request_ads = (status == UserConsent.Status.OBTAINED or status == UserConsent.Status.NOT_REQUIRED)
	if _can_request_ads:
		_initialize_sdk_once()

func _on_consent_info_update_failed(_err: FormError) -> void:
	_privacy_reopen_requested = false
	# Fail gracefully offline without blocking gameplay
	if not _initialized and _admob:
		var consent := _admob.get_consent_status()
		if consent and (consent.status == UserConsent.Status.OBTAINED or consent.status == UserConsent.Status.NOT_REQUIRED):
			_can_request_ads = true
			_initialize_sdk_once()

func _on_consent_form_loaded() -> void:
	if _admob:
		_admob.show_consent_form()

func _on_consent_form_failed_to_load(_err: FormError) -> void:
	_privacy_reopen_requested = false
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
	_can_request_ads = (status == UserConsent.Status.OBTAINED or status == UserConsent.Status.NOT_REQUIRED)
	if _can_request_ads:
		_initialize_sdk_once()

func show_privacy_options() -> void:
	if not _sdk_available or not _admob:
		if GameManager:
			GameManager.show_notification.emit(tr("CONSENT_STATUS_OK"))
		return
	_privacy_reopen_requested = true
	_admob.reset_consent_info()
	_request_ump_consent(true)

func _initialize_sdk_once() -> void:
	if _initialized or not _admob:
		return
	_initialized = true
	_admob.initialize()

func _on_initialization_completed(_status: InitializationStatus) -> void:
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
		_admob.load_banner_ad()

func hide_banner() -> void:
	_banner_should_be_visible = false
	if not _sdk_available or not _admob:
		return
	if _admob.is_banner_ad_loaded():
		_admob.hide_banner_ad()

func _on_banner_ad_loaded(_info: AdInfo, _resp: ResponseInfo) -> void:
	_banner_loading = false
	if _banner_should_be_visible and _admob:
		_admob.show_banner_ad()
	elif _admob:
		_admob.hide_banner_ad()

func _on_banner_ad_failed_to_load(_info: AdInfo, _err: LoadAdError) -> void:
	_banner_loading = false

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

func _on_interstitial_ad_failed_to_load(_info: AdInfo, _err: LoadAdError) -> void:
	_interstitial_loading = false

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
	rewarded_availability_changed.emit(true)

func _on_rewarded_ad_failed_to_load(_info: AdInfo, _err: LoadAdError) -> void:
	_rewarded_loading = false
	rewarded_availability_changed.emit(false)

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
