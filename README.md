# OriPath

3D / 2.5D puzzle-platformer mobile game built with Godot Engine 4.
Guide a lost boy through surreal monochrome dreamscapes, night streets, and a ward arena, manipulate perspective, avoid hazards, and collect keys and origami cranes to find the way home.

## Audio Setup

Audio mixer layout (`default_bus_layout.tres`):
- `Master` -> `Music` -> `Tracks` (LowPassFilter for pause)
- `Master` -> `SFX` (player, world, and 3D enemy sounds)
- `Master` -> `UI` (menu clicks)

Main audio scripts:
- `core/audio_manager.gd` (Autoload): dual music players with 1 s crossfade, no restart on reload, pause low-pass transition on `Tracks`, pooled SFX/UI with random pitch (`0.92-1.08`) and clip variation, dB volume conversion (`linear_to_db` / `Log10 * 20`).
- `core/game_manager.gd` + `core/save_data.gd`: saves and loads Master, Music, and SFX volumes in `user://save.json` on startup.
- `ui/main_menu.gd`: volume sliders, UI clicks, and pause snapshot trigger.

## Sounds and music

All audio files below are original audio made for this project (license: own work, free to use).

Music (`Tracks` -> `Music`, stereo WAV):
- `assets/audio/music_menu.wav` - menu loop (76 BPM), synthesized, own work
- `assets/audio/music_level.wav` - level loop (110 BPM), synthesized, own work

Player & gameplay SFX (`SFX`, WAV):
- `assets/chapter_4/shoot_1.wav` - `shoot_5.wav` - weapon shots matched to comic words, own voice recording, own work
- `assets/audio/sfx_jump.wav`, `sfx_land.wav` - jump and landing, synthesized, own work
- `assets/audio/sfx_reload.wav` - weapon reload, synthesized, own work
- `assets/audio/sfx_hit_1.wav` - `sfx_hit_3.wav` - enemy hit impact (3 variants), synthesized, own work
- `assets/audio/sfx_hurt_1.wav`, `sfx_hurt_2.wav` - player damage (2 variants), synthesized, own work
- `assets/audio/sfx_pickup_1.wav`, `sfx_pickup_2.wav`, `sfx_heal.wav` - pickups and medkit heal, synthesized, own work
- `assets/audio/sfx_death.wav` - player death, synthesized, own work
- `assets/audio/sfx_win.wav`, `sfx_lose.wav` - level win and lose, synthesized, own work
- `assets/audio/sfx_door_open.wav`, `sfx_glitch.wav` - door unlock and CRT transition, synthesized, own work
- `assets/audio/sfx_engine_loop.wav` - Street level 3D car engine loop, synthesized, own work

Enemy 3D SFX (`SFX`, WAV):
- `assets/audio/sfx_windup_nurse.wav`, `sfx_enemy_strike.wav` - Nurse wind-up and strike, synthesized, own work
- `assets/audio/sfx_windup_orderly.wav`, `sfx_enemy_boom.wav`, `sfx_enemy_stun.wav` - Orderly wind-up, explosion, and stun, synthesized, own work
- `assets/audio/sfx_windup_snowman.wav`, `sfx_enemy_throw.wav` - Snowman aim wind-up and throw, synthesized, own work
- `assets/audio/sfx_enemy_spawn.wav` - spawn portal telegraph, synthesized, own work
- `assets/audio/sfx_enemy_death_1.wav`, `sfx_enemy_death_2.wav` - enemy death (2 variants), synthesized, own work

UI (`UI`, WAV):
- `assets/audio/sfx_ui_click.wav` - menu buttons and checkboxes, synthesized, own work

## Visual Effects Setup (Week 13 — Juice Pass)

Main VFX scripts and shaders:
- `core/juice_manager.gd` (Autoload): cached particle meshes/materials/curves for 8 gameplay events (`hit`, `enemy death`, `explosion`, `pickup`, `landing dust`, `muzzle flash`, `win / exit door`, `snowball impact`), safe `hit_stop()` with unscaled timer and `_exit_tree()` recovery, `shake_camera()`, and `FX: ON/OFF` switch (`F9` or HUD button).
- `assets/shaders/enemy_hit_dissolve.tres` (`VisualShader`): node-based hit flash (`Mix` with HDR white `flash_color`) and noise death dissolve (`Step` cutout + HDR glowing `edge_color`), paired with `assets/shaders/dissolve_noise.tres` and `assets/shaders/enemy_hit_dissolve_mat.tres`.
- `levels/chapter_4/hazard.gd`: duplicates the base enemy material once in `_ready()`, drives hit flash + squash on hit and dissolve before `queue_free()` on kill.
- `levels/chapter_4/player_4.gd`, `levels/dream/camera_rig.gd`, `levels/street/camera_street.gd`: scaled-time quadratic camera shake on `h_offset`/`v_offset`.
- `ui/fps_counter.gd`, `levels/chapter_4/hud.gd`, `ui/mobile_hud.gd`: unscaled real-time FPS counter and live `FX: ON/OFF` toggle for Before/After comparison.
- `WorldEnvironment` + `assets/world/world_psx.gdshader`: tuned Bloom (`glow_hdr_threshold = 1.15`, Screen blend), Color Adjustments, hospital distance fog, and soft Vignette, with SSAO disabled for 30–60 FPS on mobile.
- Arena & atmosphere polish: ceiling fluorescent light tubes, dark pillar/wall/door trim, exit door beacon light, subtle ambient drifting dust motes across Arena/Street/Dream, and updated monochrome halftone Snowman/Snowball sprites matching Nurse and Orderly.

## 3D Environment Assets & Credits

Hospital ward props (`assets/models/hospital/*.glb`) used across the 3 Ward Arena layouts (`levels/chapter_4/world_4.tscn`):
- **PSX Abandoned Hospital Pack by Nickben12** (`Bed_Hospital_01`, `Wheelchair_01`, `Folding_Screen_01`, `IV_Stand_01`, `Oxygen_Tank_01`, `Nightstand_01`, `Bin_Biohazard_01`, `Pill_Bottles_01`, `Clipboard_01`, `Blood_Pool_01`, `Sign_Exit_01`, `Light_Fluorescent_01`, `Door_Ward_01`) — royalty-free license.
- **PSX Horror Vol. 2 Starter - Hospital Room by Mossbyte** (`Door_Hospital_01`, `Gurney_01`, `Decal_Handprints_01`) — licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## Release Sprint (Weeks 14–15)

### Performance & Object Pooling
- `core/object_pool.gd` (`ObjectPool`): generic node pool with `prewarm()`, `acquire()`, `release()`, `release_all()`, and double-release protection.
- Pooled entities: player bullets (`levels/chapter_4/weapon.gd` / `bullet.gd`), Snowman snowballs (`world_4.gd` / `snowball_projectile.gd`), one-shot `CPUParticles3D` bursts (`core/juice_manager.gd`), and `SpawnPortal` telegraphs (`levels/chapter_4/spawner.gd`).
- Mobile GLES3 optimizations: `960×540` `CONTENT_SCALE_MODE_VIEWPORT` (`content_scale_factor = 0.5`), `TONE_MAPPER_LINEAR` (no 64-bit `RGBA16F` FBO), zero-copy animated monochrome film-noise & vignette shader (`assets/world/world_mobile_vignette.gdshader`, no `hint_screen_texture` GMEM stall), pre-desaturated monochrome hospital textures (`assets/models/hospital/*.png`), Street window batching (331 `Sprite3D` → 1 `MultiMeshInstance3D`), and reduced mobile light/outline passes on Street & Ward 4.

### Localization (`kk / ru / en`)
- `core/locale_manager.gd` + `assets/translations/ui.csv`: full UI, HUD, lore cutscenes, death/results screens, and notifications localized into Kazakh (`kk`), Russian (`ru`), and English (`en`).
- Font: `assets/fonts/OriPathUI.ttf` (**DejaVu Sans**, open-source license, 757 KB) verified to include all 18 Kazakh letters (`Ә ә Ғ ғ Қ қ Ң ң Ө ө Ұ ұ Ү ү Һ һ І і`) and all HUD symbols (`♥`, `♡`, `★`, `✓`, `↑↓←→`).
- Language preference persisted in `user://save.json` (`SaveData` v2) and switchable live in Settings (`ҚАЗ / РУС / ENG`).

### Monetization (AdMob Test Mode) & Privacy
- `core/ad_manager.gd` + `addons/AdmobPlugin` v7.0: strictly **Test Mode** (`is_real = false`, Google official `ca-app-pub-3940256099942544/...` App and Ad Unit IDs).
- **UMP Consent**: requested on launch before ad initialization; `Privacy Options` button in Settings reopens consent preferences.
- **Banner**: displayed only on Menus, Death, and Results screens (hidden during active gameplay).
- **Interstitial**: shown only between Arena levels with a shared **180 s (3 min)** cooldown.
- **Rewarded**: optional `+1 life (ad)` on Death Screen (shown only when preloaded); revive granted strictly inside `rewarded_ad_user_earned_reward`.
- **Privacy Policy**: hosted at `https://in0w4k.github.io/oripath/privacy.html` (source in `docs/privacy.html`) and linked inside Settings.

### Android Release Build & Store Assets
- Signed Release `.aab` (`builds/oripath-release.aab`) and QA `.apk` (`builds/oripath-qa.apk`) built via Gradle (`arm64-v8a`, Min SDK 24, Target SDK 36, Version Code `2`, Version Name `1.0.0`).
- External PKCS12 keystore stored outside the repository; `*.keystore`, `*.jks`, and `export_credentials.cfg` are excluded in `.gitignore`.
- Store page materials: `assets/store/icon_512.png`, `assets/store/feature_graphic_1024x500.png`, `docs/OriPath_Store_Page_Draft.pdf`, and architecture `docs/script_map.png`.
