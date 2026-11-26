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
