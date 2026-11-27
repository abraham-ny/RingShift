# setup.md - files you add yourself

The game runs without any of these; missing files are skipped silently (no music/sound, gradient background).

## 1. Background music (your 3 FL Studio tracks)

| | |
|---|---|
| Files | `track_01.ogg`, `track_02.ogg`, `track_03.ogg` (`.mp3` / `.wav` also work, checked in order ogg, wav, mp3) |
| Folder | `res://assets/audio/music/` |
| Best format | **Ogg Vorbis**, stereo, 44.1 kHz, quality 5-6 (FL Studio: File > Export > Ogg). Small files, native to Godot, no decode stutter |
| Loudness | around -14 to -16 LUFS, peaks under -1 dBFS |
| Import | defaults. Looping is controlled by the game (tracks play one after another); do not enable Loop |
| Names shown to players | edit `TRACKS` at the top of `scripts/audio_manager.gd` (`title` = display name, `file` = file name without extension). Add or remove entries freely |
| Where players see them | main menu > **Soundtrack**, and Settings > **Soundtrack** (volume slider + click a track to play it). Last chosen track is remembered |
| Verify | launch, the first available track starts on the menu, plays through to the next, volume slider changes level |

## 2. Shift-key turbulence sound

| | |
|---|---|
| File | `shift_pump.wav` (`.ogg` / `.mp3` also work) |
| Folder | `res://assets/audio/` |
| Best format | WAV 16-bit, 44.1 kHz, mono, 0.3-0.8 s, short fade-out. WAV has the lowest latency |
| Plays | once on every LEFT or RIGHT Shift press, with +/-3% random pitch |
| Import | defaults, Loop off |
| Verify | Practice mode, tap each Shift key |

## 3. Background image

| | |
|---|---|
| File | `bg_ocean.png` (`.jpg` / `.jpeg` / `.webp` also found) |
| Folder | `res://assets/textures/` |
| Size | 1920x1080 or larger, 16:9, no transparency. It is scaled to cover the window (edges crop on other aspect ratios) |
| Import | Compress Mode: Lossless, Mipmaps: off, Filter: on |
| Used on | every menu screen and behind the chamber in the game. In the game it shows through the glass under a light blue tint; change the tint strength with the alpha in `back_mat` (`Color(0.03, 0.27, 0.5, 0.26)`) in `scripts/chamber.gd` |
| Without it | animated blue gradient with rising bubbles |
| Verify | launch; image fills the main menu; start Practice and confirm the image is visible behind and through the chamber |

## 4. Optional sound effects

Drop any of these into `res://assets/audio/` (`.wav` or `.ogg`). Missing ones are simply silent.

`click` `hover` `tick` `clack1` `clack2` `clack3` `plink` `thud` `bubble1` `bubble2` `bubble3` `splash` `place` `complete` `fail` `buy` `error`

| Name | Plays when |
|---|---|
| click / hover | menu button press / hover |
| tick | countdown and last 10 seconds |
| clack1-3 | ring hits ring |
| plink | ring hits a pole |
| thud | ring hits wall or floor |
| bubble1-3 | random ambient bubbles |
| splash | window shake, surface splash |
| place | ring placed on a pole |
| complete / fail | level cleared / time up |
| buy / error | shop purchase / wrong pole |

## 5. Font (already included)

`assets/fonts/ui_font.ttf` is **Fredoka One** by Milena B Brandao, SIL Open Font License 1.1 (license text in `assets/fonts/OFL.txt`; the family, author and license were read from the font file itself). To use a different font, replace `ui_font.ttf` keeping the name.
