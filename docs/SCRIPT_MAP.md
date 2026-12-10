# OriPath — Script Map & Architecture

## Autoload Singletons (`project.godot`)
1. **`LocaleManager`** (`core/locale_manager.gd`) — Loads `assets/translations/ui.csv` into Godot `TranslationServer` (`kk / ru / en`), emits `language_changed` on live switch.
2. **`AudioManager`** (`core/audio_manager.gd`) — Dual-player 1 s crossfade music (`Tracks -> Music -> Master`), pause low-pass filter, pooled SFX/UI with random pitch (`0.92–1.08`), dB mixer mapping.
3. **`JuiceManager`** (`core/juice_manager.gd`) — Pooled `CPUParticles3D` bursts (`ObjectPool`), hit stop, quadratic camera shake, mobile 540p Linear RGBA8 + monochrome Bayer dither shader setup, `FX: ON/OFF`.
4. **`LoreScreen`** (`core/lore_screen.gd`) — Fullscreen black-and-white typewriter narrative transitions between chapters.
5. **`AdManager`** (`core/ad_manager.gd`) — Google AdMob v7.0 test-mode wrapper (`ca-app-pub-3940256099942544/...`), UMP consent flow, Banner (menus/results only), Interstitial (≥180 s cooldown between levels), Rewarded (`+1 life` granted strictly in `rewarded_ad_user_earned_reward`).
6. **`GameManager`** (`core/game_manager.gd`) — Story chapter progression, `SaveSystem` + `SaveData` (`user://save.json`), `LevelData` catalog, player health/keys, language persistence.

## Core Data & Infrastructure (`core/`, `data/`)
- **`ObjectPool`** (`core/object_pool.gd`) — Reusable pool (`prewarm`, `acquire`, `release`, `release_all`, O(1) double-release guard). Used by `weapon.gd` (bullets), `world_4.gd` (snowballs), `spawner.gd` (spawn portals), and `juice_manager.gd` (particle bursts).
- **`SaveData` / `SaveSystem`** (`core/save_data.gd`, `core/save_system.gd`) — Atomic JSON saves (`save.tmp` → `save.json`) with schema validation (scores, unlocked/completed levels, volumes, language).
- **Data Resources** (`data/`): `LevelData`, `WaveData`, `EnemyStats`, `PlayerStats`, `WeaponStats`, `PickupStats` (`.tres` assets decouple balance from scripts).

## Scenes & Gameplay Controllers
- **Chapter I — Dream (`levels/dream/world_25d.gd`)**: 2.5D orthographic perspective-rotation puzzle (`player_25d.gd`, `camera_rig.gd`, `key_part.gd`, `keyhole.gd`, `objects/portal.gd`).
- **Chapter III — Street (`levels/street/world_3.gd`)**: 3D night street hallucination with `MultiMeshInstance3D` batched windows (331 → 1 draw call), 3D Doppler cars (`car.gd`), origami cranes, and auto-sprint touch controls (`player_3.gd`).
- **Chapters II, IV, V — Hospital Wards (`levels/chapter_4/world_4.gd`)**: Single scene hosting 3 distinct ward architectures (`LayoutWard1` beamed hall, `LayoutWard2` corridor + 4 side wards, `LayoutWard3` octagonal operating theater) loaded from `level_01..03.tres`.
  - **Player & Combat**: `player_4.gd` (touch look + quick-tap shoot), `weapon.gd` (pooled `bullet.gd` + 10° mobile aim-assist), `health.gd` (spawn protection & revive).
  - **Enemy FSM Hierarchy**: `Hazard` (`hazard.gd`, hit flash/dissolve `VisualShader`) → `Enemy` (`enemy.gd`, patrol + wall avoidance + LOS + spawn grace) → `NurseEnemy`, `OrderlyEnemy`, `SnowmanShooter` (pooled `snowball_projectile.gd`).
  - **Spawning & Exit**: `spawner.gd` (balanced wave caps + pooled `SpawnPortal` telegraphs) + `objects/white_door.gd` (3D hinged double hospital doors + radiant `exit_portal_halo.gdshader`).

## UI Layer (`ui/`, `levels/chapter_4/hud.gd`)
- **`main_menu.gd`**: Localized ink UI (`Menu / Settings / Chapters`), `ҚАЗ / РУС / ENG` switcher, volume sliders, Privacy Policy link, UMP Privacy Options, Reset Progress modal.
- **`hud.gd` & `mobile_hud.gd`**: Unified safe-area HUD, floating `virtual_joystick.gd`, `touch_button.gd`, `fps_counter.gd`, Death Screen (`+1 life (ad)`), and Results Screen.
