# RING SHIFT

A Godot 4 desktop recreation of the classic handheld **water ring-toss toy**, made for
**GitHub Game Off 2026 (theme: SHIFT)**.

Pump the water with **LEFT SHIFT** and **RIGHT SHIFT**, tumble real 3D plastic rings through
the chamber and thread them onto the poles. Drag the game window to slosh the water.

> **Status honesty:** this project was written in a sandbox that had **no Godot binary and no
> way to download one**. Every script passes a GDScript 4 syntax parse (`gdparse`), but the game
> has **not been run in Godot yet**. See *Testing* below: run the included self-test first and
> expect to fix a few small runtime issues on first launch.

## Requirements

* **Godot 4.4 or newer** (standard build, GDScript only, no C#). Download: <https://godotengine.org/download>
* Renderer: *GL Compatibility* (set in `project.godot`; runs on low-end hardware).
* Physics: built-in *GodotPhysics3D* (set explicitly).
* Models, materials, shaders and UI are procedural. Your music, shift sound and background image go in `assets/` (see `setup.md`); the game runs without them.

## Launch

1. Open Godot, **Import** the `project.godot` in this folder, let the first import finish
   (this also builds the global class cache for `Ring`, `Chamber`, `WaterSystem`, `WindowShake`, `Hud`, `MenuBackground`).
   Command line alternative: `godot --headless --path . --import`
2. Press **F5**. The game starts on the main menu.
3. Or run directly: `godot --path .`

## Controls

| Input | Action |
|---|---|
| LEFT SHIFT | Pump water to the left (jet rises at the right wall) |
| RIGHT SHIFT | Pump water to the right |
| Both held | Opposing pressure: churn and turbulence |
| A / Left arrow, D / Right arrow | Optional alternates for the two pumps (Settings -> Controls) |
| Drag the OS window | Window shake: water and rings slosh (desktop only) |
| Esc / P | Pause |
| R | Restart round |
| Tab | Collapse/expand the Practice options panel |
| F9 | Practice only: simulate a window shake without moving the window |
| F11 | Toggle fullscreen |

Left and right Shift are told apart with `InputEventKey.location` (`KEY_LOCATION_LEFT` / `KEY_LOCATION_RIGHT`).
If a platform does not report the key location, the game falls back to assigning presses to whichever side is free.

## Game modes

* **Color Sort (Ranked / Time Attack):** 8 levels. Each ring color has its own pole. Wrong-color rings do not count.
  Countdown timer, par-time rating (S/A/B/C), coins, per-level leaderboard, failed-attempt tracking.
  Difficulty scales with ring count, size variation, starting positions (floor / scattered / dropped from the top),
  number of colors (2-4) and tumbled starting orientations. Level N+1 unlocks when N is cleared.
* **Normal Retro:** 1, 2 or 3 poles, 8-20 rings, no color rules, no countdown, optional stopwatch. Score = rings placed.
* **Practice:** no timer, adjustable rings (1-30), poles (1-4) and colors (1-4), reset button, free experimenting.

## How it works (short)

* **Rings** are `RigidBody3D` with a visual `TorusMesh` and a collision shape made of a chain of 14 spheres around the
  tube, so the hole is real and poles physically pass through it. One shared mesh per size, one shared material per color.
* **Water** is a math model in `scripts/water_system.gd`: buoyancy slightly below weight (rings sink slowly), drag toward a
  position-dependent water velocity, angular drag, shear/turbulence torques, pump jets, and a damped surface oscillator.
* **Pole detection** (`Ring.check_threaded`): ring center within the pole clearance, ring roughly horizontal, below the pole tip,
  and held there for 0.45 s. Successfully placed rings are constrained to the pole axis (they can slide down and spin, not leave).
* **Window shake** (`scripts/window_shake.gd`): polls `DisplayServer.window_get_position()`, derives smoothed velocity,
  acceleration and direction reversals, applies deadzone, sensitivity, max intensity and cooldowns, and emits impulses.
  It never uses in-game mouse movement, ignores fullscreen/minimized/resizing, and is inert on web and headless.
* **Saves** are JSON in `user://ring_shift_save.json` with atomic write, `.bak` backup, corruption recovery and migration.
* **Leaderboards** go through `scripts/score_backend.gd`; `local_score_backend.gd` is the only implementation, so an online
  backend can be added later by implementing `submit()` / `fetch()`.

## Project layout

```
project.godot  icon.svg  README.md  setup.md
scenes/   main_menu, game, results, shop, settings, high_scores  (.tscn)
scripts/  app, save_manager, audio_manager, shift_input, shop_manager, scoring, constants,
		  game_manager, chamber, ring, water_system, window_shake, hud, ui_kit,
		  main_menu, results, shop, settings, high_scores, score_backend, local_score_backend
shaders/  water_surface.gdshader, glass.gdshader
ui/components/ menu_bg, gloss_face, soundtrack_panel
assets/   audio/music/ (your tracks)  audio/ (shift_pump + optional SFX)  textures/bg_ocean.png  fonts/ui_font.ttf (Fredoka One)
tests/    run_tests.gd
```

## Testing

Headless self-test (scoring order, save round-trip and corruption recovery, shop purchase/equip, independent Shift state,
window-shake math, ring containment and pole-threading checks):

```
godot --headless --path . --script res://tests/run_tests.gd
```

Exit code 0 = all passed. **This has not been executed yet** (no Godot in the authoring sandbox).

### Manual tests still required

1. **Boot:** project opens with no script errors; main menu appears; every menu button works.
2. **Shift keys on real hardware:** press LEFT only, RIGHT only, both held, rapid alternation; watch the on-screen key indicators.
   Confirm each physical key is recognized independently on your OS and keyboard layout.
3. **Ring feel:** rings tumble, collide, sink slowly, are not bouncy; tune constants in `water_system.gd` (BUOYANCY, DRAG, PUMP_SPEED, JET_SPEED).
4. **Pole threading:** thread rings; check detection, the "Wrong pole!" feedback in Color Sort, and that placed rings stay stacked.
5. **Window shake:** drag the window. On Windows the OS may freeze the main loop while the title bar is held; if so, shake in short drags.
   On Linux/Wayland the compositor may not expose window position (feature then does nothing). Use F9 in Practice to see the effect.
6. **Shaders:** water line, refraction and glass look right on your GPU/driver (Compatibility renderer). Toggle *Visual effects* in Settings.
7. **Audio:** your tracks play in order, the Soundtrack list and volume work, the shift sound plays on both keys.
8. **Persistence:** earn coins, buy a color, equip it, quit, relaunch: coins, purchases, equipped colors, scores, settings and unlocked levels remain.
9. **Fullscreen / resolution** switching and F11.
10. **Web export** (optional): game runs, window shake shows as unavailable and does not crash.

## Exporting a standalone desktop build

1. Install export templates: *Editor -> Manage Export Templates -> Download and Install* (must match your Godot version).
2. *Project -> Export... -> Add...* choose **Windows Desktop**, **Linux** or **macOS**.
3. Windows: tick *Embed PCK* for a single `.exe`. macOS: set a bundle identifier (e.g. `com.example.ringshift`); unsigned builds need right-click -> Open.
4. Click **Export Project**, name the output (e.g. `RingShift.exe`), untick *Export With Debug* for release.
5. CLI: `godot --headless --path . --export-release "Windows Desktop" build/RingShift.exe`
6. Save data lives in the OS user-data folder (`user://`), never next to the executable.

## Implemented features

Procedural 3D chamber (housing, glass, water, floor, poles) - real torus rings with compound collision - buoyancy/drag/torque
water model - independent Left/Right Shift pumps incl. both-held turbulence - window-shake detection with settings -
Color Sort (8 levels), Normal Retro (1-3 poles) and Practice modes - countdown, elapsed time, ratings, failed attempts -
persistent local leaderboards per level/configuration - coins and shop (16 colors, preview, purchase confirmation, per-team equip) -
HUD with animated Shift indicators, pause, restart - results screen - settings (volumes, window shake toggle/sensitivity/max,
quality, fullscreen, resolution, VFX, camera shake) - music player with soundtrack list, file-based sound hooks - glossy ocean UI - bubbles, splashes, ripples, camera shake -
save system with backup and migration - headless test script.
