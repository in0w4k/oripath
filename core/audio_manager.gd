extends Node

const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"Music"
const BUS_TRACKS: StringName = &"Tracks"
const BUS_SFX: StringName = &"SFX"
const BUS_UI: StringName = &"UI"

const MIN_LINEAR_VOL: float = 0.0001
const MUSIC_MENU_DB: float = -7.0
const MUSIC_LEVEL_DB: float = -6.0
const CROSSFADE_DURATION: float = 1.0

const PAUSE_TRANSITION_TIME: float = 0.3
const NORMAL_TRACKS_DB: float = 0.0
const PAUSED_TRACKS_DB: float = -6.0
const NORMAL_LOWPASS_HZ: float = 20500.0
const PAUSED_LOWPASS_HZ: float = 800.0

const SFX_POOL_SIZE: int = 12
const UI_POOL_SIZE: int = 2

const MUSIC_MENU: AudioStream = preload("res://assets/audio/music_menu.wav")
const MUSIC_LEVEL: AudioStream = preload("res://assets/audio/music_level.wav")

const SFX_JUMP: Array[AudioStream] = [
	preload("res://assets/audio/sfx_jump.wav")
]
const SFX_LAND: Array[AudioStream] = [
	preload("res://assets/audio/sfx_land.wav")
]
const SFX_RELOAD: Array[AudioStream] = [
	preload("res://assets/audio/sfx_reload.wav")
]
const SFX_HIT: Array[AudioStream] = [
	preload("res://assets/audio/sfx_hit_1.wav"),
	preload("res://assets/audio/sfx_hit_2.wav"),
	preload("res://assets/audio/sfx_hit_3.wav")
]
const SFX_HURT: Array[AudioStream] = [
	preload("res://assets/audio/sfx_hurt_1.wav"),
	preload("res://assets/audio/sfx_hurt_2.wav")
]
const SFX_PICKUP: Array[AudioStream] = [
	preload("res://assets/audio/sfx_pickup_1.wav"),
	preload("res://assets/audio/sfx_pickup_2.wav")
]
const SFX_HEAL: Array[AudioStream] = [
	preload("res://assets/audio/sfx_heal.wav")
]
const SFX_ENEMY_DEATH: Array[AudioStream] = [
	preload("res://assets/audio/sfx_enemy_death_1.wav"),
	preload("res://assets/audio/sfx_enemy_death_2.wav")
]
const SFX_PLAYER_DEATH: Array[AudioStream] = [
	preload("res://assets/audio/sfx_death.wav")
]
const SFX_UI_CLICK: Array[AudioStream] = [
	preload("res://assets/audio/sfx_ui_click.wav")
]
const SFX_WIN: Array[AudioStream] = [
	preload("res://assets/audio/sfx_win.wav")
]
const SFX_LOSE: Array[AudioStream] = [
	preload("res://assets/audio/sfx_lose.wav")
]
const SFX_DOOR_OPEN: Array[AudioStream] = [
	preload("res://assets/audio/sfx_door_open.wav")
]
const SFX_GLITCH: Array[AudioStream] = [
	preload("res://assets/audio/sfx_glitch.wav")
]

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current_music: AudioStreamPlayer
var _current_track_key: String = ""
var _current_base_db: float = MUSIC_MENU_DB
var _crossfade_tween: Tween
var _pause_tween: Tween
var _is_paused_snapshot: bool = false
var _tracks_lowpass: AudioEffectLowPassFilter

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _ui_pool: Array[AudioStreamPlayer] = []
var _ui_cursor: int = 0
var _last_clip_idx: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus_layout()
	_configure_music_loops()
	_setup_players()

func _ensure_bus_layout() -> void:
	var tracks_idx := AudioServer.get_bus_index(BUS_TRACKS)
	if tracks_idx >= 0 and AudioServer.get_bus_effect_count(tracks_idx) > 0:
		var eff := AudioServer.get_bus_effect(tracks_idx, 0)
		if eff is AudioEffectLowPassFilter:
			_tracks_lowpass = eff as AudioEffectLowPassFilter
			_tracks_lowpass.cutoff_hz = NORMAL_LOWPASS_HZ
		AudioServer.set_bus_volume_db(tracks_idx, NORMAL_TRACKS_DB)

func _configure_music_loops() -> void:
	for s in [MUSIC_MENU, MUSIC_LEVEL]:
		if s is AudioStreamWAV:
			var wav := s as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))

func _setup_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.name = "MusicPlayerA"
	_music_a.bus = BUS_TRACKS
	_music_a.process_mode = Node.PROCESS_MODE_ALWAYS
	_music_a.volume_db = MUSIC_MENU_DB
	_music_a.finished.connect(func() -> void: _on_music_player_finished(_music_a))
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.name = "MusicPlayerB"
	_music_b.bus = BUS_TRACKS
	_music_b.process_mode = Node.PROCESS_MODE_ALWAYS
	_music_b.volume_db = -80.0
	_music_b.finished.connect(func() -> void: _on_music_player_finished(_music_b))
	add_child(_music_b)

	_current_music = _music_a

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = BUS_SFX
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_pool.append(p)

	for i in range(UI_POOL_SIZE):
		var u := AudioStreamPlayer.new()
		u.name = "UiPlayer_%d" % i
		u.bus = BUS_UI
		u.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(u)
		_ui_pool.append(u)

func _on_music_player_finished(player: AudioStreamPlayer) -> void:
	if player == _current_music and _current_track_key != "" and player.stream:
		player.play()

func linear_to_mixer_db(linear_value: float) -> float:
	return linear_to_db(maxf(clampf(linear_value, MIN_LINEAR_VOL, 1.0), MIN_LINEAR_VOL))

func set_bus_volume_linear(bus_name: StringName, linear_value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped := clampf(linear_value, MIN_LINEAR_VOL, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_mixer_db(clamped))

func apply_volumes(master_lin: float, music_lin: float, sfx_lin: float, music_enabled: bool = true) -> void:
	set_bus_volume_linear(BUS_MASTER, master_lin)
	set_bus_volume_linear(BUS_MUSIC, music_lin)
	set_bus_volume_linear(BUS_SFX, sfx_lin)
	set_music_enabled(music_enabled)

func set_music_enabled(enabled: bool) -> void:
	var idx := AudioServer.get_bus_index(BUS_MUSIC)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, not enabled)

func play_menu_music(fade_time: float = CROSSFADE_DURATION) -> void:
	play_music("menu", MUSIC_MENU, fade_time, MUSIC_MENU_DB)

func play_level_music(fade_time: float = CROSSFADE_DURATION) -> void:
	play_music("level", MUSIC_LEVEL, fade_time, MUSIC_LEVEL_DB)

func play_music(track_key: String, clip: AudioStream, fade_time: float = CROSSFADE_DURATION, target_base_db: float = MUSIC_MENU_DB) -> void:
	if not clip or not _music_a or not _music_b:
		return
	if _current_track_key == track_key and _current_music and _current_music.playing:
		return

	var prev_base_db := _current_base_db
	_current_track_key = track_key
	_current_base_db = target_base_db

	if _crossfade_tween and _crossfade_tween.is_valid():
		_crossfade_tween.kill()

	var from_player := _current_music
	var to_player := _music_b if from_player == _music_a else _music_a
	_current_music = to_player

	to_player.stop()
	to_player.stream = clip
	if not from_player.playing or fade_time <= 0.01:
		from_player.stop()
		to_player.volume_db = target_base_db
		to_player.play()
		return

	to_player.volume_db = -80.0
	to_player.play()

	var from_start_lin := clampf(db_to_linear(from_player.volume_db - prev_base_db), MIN_LINEAR_VOL, 1.0)
	_crossfade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_crossfade_tween.tween_method(
		func(t: float) -> void:
			var out_lin := clampf(from_start_lin * cos(t * PI * 0.5), MIN_LINEAR_VOL, 1.0)
			var in_lin := clampf(sin(t * PI * 0.5), MIN_LINEAR_VOL, 1.0)
			from_player.volume_db = prev_base_db + linear_to_db(out_lin)
			to_player.volume_db = target_base_db + linear_to_db(in_lin),
		0.0,
		1.0,
		fade_time
	)
	_crossfade_tween.tween_callback(func() -> void:
		from_player.stop()
		from_player.volume_db = -80.0
		to_player.volume_db = target_base_db
	)

func stop_music(fade_time: float = 0.4) -> void:
	_current_track_key = ""
	if _crossfade_tween and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	if not _current_music or not _current_music.playing:
		return
	var active := _current_music
	var base_db := _current_base_db
	if fade_time <= 0.01:
		active.stop()
		return
	var start_lin := clampf(db_to_linear(active.volume_db - base_db), MIN_LINEAR_VOL, 1.0)
	_crossfade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_crossfade_tween.tween_method(
		func(t: float) -> void:
			var g := clampf(start_lin * (1.0 - t), MIN_LINEAR_VOL, 1.0)
			active.volume_db = base_db + linear_to_db(g),
		0.0,
		1.0,
		fade_time
	)
	_crossfade_tween.tween_callback(func() -> void:
		active.stop()
		active.volume_db = -80.0
	)

func set_paused_snapshot(is_paused: bool, duration: float = PAUSE_TRANSITION_TIME) -> void:
	if _is_paused_snapshot == is_paused and (_pause_tween == null or not _pause_tween.is_valid()):
		return
	_is_paused_snapshot = is_paused

	var tracks_idx := AudioServer.get_bus_index(BUS_TRACKS)
	if tracks_idx < 0:
		return

	if _pause_tween and _pause_tween.is_valid():
		_pause_tween.kill()

	var target_db := PAUSED_TRACKS_DB if is_paused else NORMAL_TRACKS_DB
	var target_hz := PAUSED_LOWPASS_HZ if is_paused else NORMAL_LOWPASS_HZ
	var start_db := AudioServer.get_bus_volume_db(tracks_idx)
	var start_hz := _tracks_lowpass.cutoff_hz if _tracks_lowpass else NORMAL_LOWPASS_HZ

	_pause_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_pause_tween.tween_method(
		func(t: float) -> void:
			AudioServer.set_bus_volume_db(tracks_idx, lerpf(start_db, target_db, t))
			if _tracks_lowpass:
				var hz := exp(lerpf(log(maxf(start_hz, 80.0)), log(maxf(target_hz, 80.0)), t))
				_tracks_lowpass.cutoff_hz = clampf(hz, 80.0, NORMAL_LOWPASS_HZ),
		0.0,
		1.0,
		maxf(duration, 0.01)
	)

func _pick_varied_clip(clips: Array[AudioStream], key: String) -> AudioStream:
	if clips.is_empty():
		return null
	if clips.size() == 1:
		return clips[0]
	var prev: int = int(_last_clip_idx.get(key, -1))
	var idx := randi() % clips.size()
	if idx == prev:
		idx = (idx + 1) % clips.size()
	_last_clip_idx[key] = idx
	return clips[idx]

func _get_pool_player(pool: Array[AudioStreamPlayer], is_ui: bool) -> AudioStreamPlayer:
	for p in pool:
		if not p.playing:
			return p
	if is_ui:
		_ui_cursor = (_ui_cursor + 1) % pool.size()
		return pool[_ui_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % pool.size()
	return pool[_sfx_cursor]

func play_sfx(
	clips: Array[AudioStream],
	key: String = "",
	volume_db: float = 0.0,
	pitch_min: float = 0.92,
	pitch_max: float = 1.08
) -> void:
	if _sfx_pool.is_empty():
		return
	var clip := _pick_varied_clip(clips, key)
	if not clip:
		return
	var p := _get_pool_player(_sfx_pool, false)
	p.stop()
	p.stream = clip
	p.volume_db = volume_db
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()

func play_ui(
	clips: Array[AudioStream],
	key: String = "ui",
	volume_db: float = -3.0,
	pitch_min: float = 0.95,
	pitch_max: float = 1.05
) -> void:
	if _ui_pool.is_empty():
		return
	var clip := _pick_varied_clip(clips, key)
	if not clip:
		return
	var p := _get_pool_player(_ui_pool, true)
	p.stop()
	p.stream = clip
	p.volume_db = volume_db
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()

func play_node_varied(player_node: Node, pitch_min: float = 0.92, pitch_max: float = 1.08) -> void:
	if not is_instance_valid(player_node):
		return
	if player_node is AudioStreamPlayer3D:
		var p3 := player_node as AudioStreamPlayer3D
		p3.bus = BUS_SFX
		p3.pitch_scale = randf_range(pitch_min, pitch_max)
		p3.play()
	elif player_node is AudioStreamPlayer:
		var p2 := player_node as AudioStreamPlayer
		p2.bus = BUS_SFX
		p2.pitch_scale = randf_range(pitch_min, pitch_max)
		p2.play()

func play_clip_sfx(
	clip: AudioStream,
	volume_db: float = 0.0,
	pitch_min: float = 0.92,
	pitch_max: float = 1.08
) -> void:
	if not clip or _sfx_pool.is_empty():
		return
	var p := _get_pool_player(_sfx_pool, false)
	p.stop()
	p.stream = clip
	p.volume_db = volume_db
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()

func play_jump() -> void:
	play_sfx(SFX_JUMP, "jump", -1.0, 0.94, 1.08)

func play_land() -> void:
	play_sfx(SFX_LAND, "land", -4.0, 0.92, 1.08)

func play_reload() -> void:
	play_sfx(SFX_RELOAD, "reload", -1.5, 0.96, 1.04)

func play_hit() -> void:
	play_sfx(SFX_HIT, "hit", -1.0, 0.92, 1.08)

func play_hurt() -> void:
	play_sfx(SFX_HURT, "hurt", 0.0, 0.92, 1.08)

func play_pickup() -> void:
	play_sfx(SFX_PICKUP, "pickup", 2.5, 0.94, 1.08)

func play_heal() -> void:
	play_sfx(SFX_HEAL, "heal", 1.5, 0.95, 1.05)

func play_enemy_death() -> void:
	play_sfx(SFX_ENEMY_DEATH, "enemy_death", -1.0, 0.92, 1.08)

func play_death() -> void:
	play_sfx(SFX_PLAYER_DEATH, "death", 1.5, 0.97, 1.03)

func play_ui_click() -> void:
	play_ui(SFX_UI_CLICK, "ui_click", -3.0, 0.95, 1.05)

func play_win() -> void:
	play_sfx(SFX_WIN, "win", 0.0, 1.0, 1.0)

func play_lose() -> void:
	play_sfx(SFX_LOSE, "lose", 0.0, 1.0, 1.0)

func play_door_open() -> void:
	play_sfx(SFX_DOOR_OPEN, "door_open", -1.0, 0.98, 1.02)

func play_glitch() -> void:
	play_sfx(SFX_GLITCH, "glitch", -3.0, 0.95, 1.05)
