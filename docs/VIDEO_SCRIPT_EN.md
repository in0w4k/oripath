# OriPath — 2–3 Minute English Demo Video Script (Assignment 14–15)

**Format:** Screen recording of Android phone (or PC + phone) + **your voice in English**, **2:20–2:55 total**, exported as `.mp4` and uploaded directly as a file.

---

### [0:00 – 0:25] Intro, App Icon, Boot & Consent / Privacy
> "Hello, my name is [Your Name], and this is **OriPath**, a monochrome psychological horror and action-puzzle mobile game built in Godot 4.7.
> Here on my Android home screen you can see our custom adaptive app icon and black boot splash screen.
> On first launch, our `AdManager` checks Google UMP consent before initializing AdMob in test mode. Let's open **Settings** — here you can switch between Kazakh, Russian, and English, open our live HTTPS **Privacy Policy** on GitHub Pages, or reopen **Privacy Options** at any time."

*(Action: Tap OriPath icon → show black splash → Main Menu with test Banner at bottom → open Settings → tap Privacy Policy briefly → return to Settings.)*

### [0:25 – 0:50] Full Localization (`kk / ru / en`) + Kazakh Font
> "Let's test localization live. Right now we are in English. When I tap **ҚАЗ**, the entire interface switches immediately into Kazakh — including all nine special Kazakh letters like Ә, Ғ, Қ, Ң, Ө, Ұ, Ү, Һ, and І, rendered cleanly using our embedded DejaVu Sans font with zero missing boxes. Notice the tabs, sliders, buttons, and all five chapter titles update instantly, and the selected language persists inside `user://save.json` across restarts. Let's switch back to English for gameplay."

*(Action: Tap ҚАЗ → show Settings + Chapters in Kazakh → tap РУС briefly → tap ENG → open Chapters.)*

### [0:50 – 1:45] End-to-End Gameplay, 30+ FPS, Bright Exit & Ads Flow
> "Notice that as soon as we enter gameplay, the banner ad hides completely so it never overlaps the HUD or touch controls.
> Here in Ward 4, look at the FPS counter in the top-left — we are running smoothly above 30 FPS on Redmi Note 11 thanks to our 540p linear rendering path, clean PSX hospital models, and `ObjectPool` recycling bullets, snowballs, particles, and spawn portals with zero mid-combat allocations.
> Let me intentionally take lethal damage to demonstrate our **Rewarded Ad** flow. On the Death Screen, the banner returns and the **+1 LIFE (AD)** button appears only because a test rewarded ad is preloaded. When I watch the test ad to completion, `AdManager` grants the revive strictly inside the `rewarded_ad_user_earned_reward` callback — never on early close — and I revive with brief invincibility.
> Once we survive the wave, the 3D hospital exit doors swing open with a bright radiant white light. Entering the door brings up the Results Screen, and advancing between levels triggers our cooldown-gated test **Interstitial** ad (capped at once every three minutes)."

*(Action: Play Ward 1 briefly showing smooth 30+ FPS & shooting → die → tap `+1 LIFE (AD)` → watch Google Test Rewarded Ad → revive → finish wave → walk through bright glowing White Door → Results screen → Next Chapter.)*

### [1:45 – 2:35] Script Map Walkthrough (Show `docs/script_map.png` on screen!)
> "Finally, here is our **Script Map** showing how OriPath's architecture connects together:
> At the top, six Autoload singletons manage global systems: `LocaleManager` loads `ui.csv` into `TranslationServer`; `AudioManager` handles crossfading music and pooled 3D/UI sound; `JuiceManager` manages pooled `CPUParticles3D`, hit stop, camera shake, and the mobile 540p monochrome dither shader; `LoreScreen` runs narrative transitions; `AdManager` wraps AdMob v7 test ads and UMP consent; and `GameManager` coordinates story progression and atomic JSON saves via `SaveSystem` and `SaveData`.
> On the right, our `ObjectPool` class eliminates runtime `instantiate` and `queue_free` spikes across four pools: bullets in `weapon.gd`, snowballs in `world_4.gd`, spawn portals in `spawner.gd`, and particle bursts in `JuiceManager`.
> At the bottom, our three gameplay worlds — Dream (`world_25d`), Street (`world_3` with batched MultiMesh windows), and the 3-layout Hospital Arena (`world_4`) — load all enemy and level balance from Godot `Resource` files (`.tres`) and share our enemy FSM hierarchy (`Hazard -> Enemy -> Nurse / Orderly / Snowman`).
> Everything is signed with an external keystore into both our Play Store Release `.aab` and QA `.apk`. Thank you for watching!"
