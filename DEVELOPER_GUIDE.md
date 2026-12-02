# The Simpsonyans - developer guide

Everything you need to keep working on the game. Short version: it is a **Godot 4.7.2** project
(not Unity, not Unreal), written entirely in **GDScript**, with almost everything built in code.

> The game's twist: the boss must stay **unbeatable by normal play** - the only way to win is to
> edit the game's memory. Read "Boss rules you must not break" before changing the boss fight.
> Never ship `organizer/` (solutions), `tests/`, `tools/` or the source photos to players.

---

## 1. Engine and tools

| What | Version / location | Why |
|---|---|---|
| Godot (official build) | **4.7.2 stable**, `~/.local/bin/godot4` | Free, no account/licence, small, fully scriptable from the command line |
| Export templates | `~/.local/share/godot/export_templates/4.7.2.stable/` | Needed for the Linux + Windows builds |
| Renderer | `gl_compatibility` (OpenGL 3.3 / GLES3) | Runs on old GPUs, VMs and lab machines |
| Language | GDScript only (no C#, no plugins, no addons) | |
| Python 3 + Pillow | `tools/make_pixel_art.py`, `tools/seal_flags.py` | Art generation and flag sealing (dev tools, not shipped) |
| Xvfb (optional) | Linux | Headless screenshots / organizer self-test |

Do **not** use `/usr/bin/godot` on the build machine: that is a separate Debian 4.6.3 build without
export templates. Use the same Godot version (4.7.x) for editing and exporting.

Unity and Unreal were considered and rejected: both need account sign-in / licence activation,
are multi-GB installs, and are GUI-driven, while this game is small 2D and fully scripted.

## 2. Opening and running

```bash
cd godot_game
godot4 --headless --path . --import     # once, and after adding assets or new class_name scripts
godot4 -e --path .                      # open the editor
godot4 --path .                         # run the game
godot4 --path . -- --start=boss --hero=gus --edition=intermediate   # jump straight to a screen
```

The `.tscn` files are deliberately tiny (one root node + script). **Scenes are built in code** in
each script's `_ready()`, so the editor's 2D view looks empty - run the game to see a screen.
To change a layout, edit the script (or the level data), not the scene file.

Command-line options (after `--`):

| Option | Effect | Release builds? |
|---|---|---|
| `--start=title\|select\|level1\|level2\|boss` | jump to a screen | yes |
| `--start=victory` | victory screen (shows no flag unless the boss is really defeated) | debug only |
| `--hero=gus\|rosa\|milo\|ivy` | pick Lomer, Margo, Brat or Silvik (legacy IDs; art in assets/heroes/Homer, Marge, Bart, Lisa) | yes |
| `--edition=beginner\|intermediate` | pick the edition | debug only (exports contain one edition) |
| `--smoke` | bot plays the whole game, prints `SMOKE PASS/FAIL` | debug only |
| `--screenshot=PATH --screenshot-delay=S --quit-after-screenshot` | save a PNG | debug only |
| `--telemetry=PATH` | writes the shield code to a file (organizer self-test) | debug only |

Debug-only hooks are gated by `OS.is_debug_build()`; exported release builds ignore them.

## 3. Project layout

```
godot_game/
  project.godot          settings: 1280x720, canvas_items stretch, nearest filtering, pixel font, autoload Game
  export_presets.cfg     4 presets: Beginner/Intermediate x Linux/Windows
  scenes/                title, select, level, boss, victory (.tscn = root node + script)
  scripts/               all game code (see section 4)
  editions/              beginner.gd, intermediate.gd (balance) + sealed_*.gd (GENERATED, secret)
  assets/                art, fonts, sounds (see section 7)
  tests/                 GDScript unit tests (run_tests.gd runs every test_*.gd)
  tools/                 export_all.sh, seal_flags.py, make_pixel_art.py, make_backdrops.py,
                         make_metro_people.py, make_sfx.py, make_music.py
../dist_godot/           the four player downloads
../organizer/            SOLUTION.md, memscan.py, godot_selftest.py  (organizers only!)
```

An older **pygame** version exists outside this repo for reference only; the Godot version is the
one to ship.

## 4. Code map

Game flow: **title -> select -> level 1 (Snowy Street) -> level 2 (Christmas Mall) -> boss
(Dog Track) -> victory**, or to game over after the player dies. Scene changes always go through
`Game.change("<key>")` (fade + guard against double presses).

| Script | Role |
|---|---|
| `game.gd` | **Autoload `Game`**: edition, run state (hero, `player_hp`, `damage_points`, score, `boss_health`), scene changes, sounds (`Game.sfx`), labels (`Game.make_label`), pixel-font sizes (`Game.text_size`), debug hooks. Hero roster `HEROES` lives here. |
| `edition.gd` + `editions/*.gd` | All balance numbers per edition (boss HP, damage, cap, rescue line, attack speed, hints) and the sealed flag. |
| `title_scene.gd`, `snow_dots.gd`, `hand_lettering.gd`, `title_sky.gdshader` | Title card: snowy night sky shader, falling snow, hand-drawn title lettering (drawn with `Line2D` strokes in code). PRESS ENTER goes to the intro. |
| `intro_scene.gd` | The opening "video": parallax camera move over a snowy city at dusk (layers in `assets/intro`), letterbox and typed story line; any key skips to hero select. |
| `select_scene.gd` | Hero select cards. |
| `levels.gd` | **Level data** (pure dictionaries) + validation. |
| `level_builder.gd` | Turns level data into tiles, collision, one-way platforms, spikes, donuts, decor, goal. |
| `level_scene.gd` | Platformer level logic: pits, pickups, goal, camera shake. |
| `game_over_overlay.gd` | Paused game-over screen with restart-run and main-menu actions. |
| `backdrop.gd` | Sky gradient, parallax strips, snow, mood lighting per theme (snow / mall / track). |
| `shout_crowd.gd`, `traffic_jam.gd` | `ShoutCrowd`: angry people shaking fists and shouting in comic speech bubbles (used in the metro). `TrafficJam` (level 1 backdrop) adds drivers and honks. |
| `water_drop.gd`, `wet_floor.gd` | Level 2 hazards: the water the sunglasses guy spits, and the cleaner's slippery wet-floor puddles (the hero slides on them like on ice). |
| `metro_scene.gd` | Boss level, stage 1: walk through two Yerevan metro carriages full of shouting passengers; the train leaves the tunnel, the boss arrives and blasts a hole in the roof; jump through it to reach the boss scene. |
| `metro_debris.gd` | Boss level, stage 2 (on the train roof): girders and tunnel lamps float by as short-lived platforms (some carry hearts); barriers slide along the roof after a warning. |
| `hero.gd` | Player: run, coyote time, jump buffer, variable jump, knock-back, invulnerability, donut throwing, animation. |
| `walker.gd` | Patrolling enemies (stomp or donut them): `aper` street guys on Snowy Street, `bin` recycling bins in the mall (`KINDS` sets height/scale; sprites from `make_pixel_art.py`). |
| `donut_shot.gd` | Thrown donut; hits anything that has `hit_by_donut()` (the area itself or its parent). |
| `hud.gd`, `pause_overlay.gd`, `fx.gd` | HUD panel, pause screen, particle bursts / floating text. |
| `boss_scene.gd` | **Boss fight orchestration**: states, rescue trigger, anti-cheat heartbeat, taunts, hearts, win/lose. |
| `boss_rig.gd` | The boss visual: pixel battle cruiser (original design, FreeBSD sticker on the front armour), yellow head in the dome, thruster glow, tractor beam, hurtboxes, flash/chew/angry. Also `make_xorowats()`. |
| `boss_attacks.gd` | Attack patterns + angry phase (weighted tables `CALM` / `ANGRY`). |
| `boss_rescue.gd` | Xorowats' rescue: grill -> throw -> boss eats and heals 10 HP per tick. |
| `bit_bullet.gd`, `laser_beam.gd`, `skewer.gd` | Boss projectiles: 0/1 bits (poppable for +25), telegraphed lasers, falling skewers. |
| `moving_platform.gd`, `heart_pickup.gd` | Arena extras: riding platform, +20 HP hearts. |
| `boss_ui.gd` | Boss HP bar ("???" in intermediate), shield code, speech bubbles, K.O. text. |
| `boss_health.gd`, `plain_health.gd`, `xor_health.gd` | **The hacking core** - see section 5. |
| `flagbox.gd`, `victory_scene.gd` | Unseal and show the flag (only for a defeated boss). |
| `smoke_test.gd` | The `--smoke` bot (plays both levels, checks the boss fight, simulates the memory hack). |
| `toon.gdshader` | Hit flash (any colour) and the old skin recolour. |

### Adding or changing a level

Edit `levels.gd`. A level is a dictionary: `cols`, `theme` (`snow` / `mall` / `track`), `start`,
`goal`, `gaps` (pits as `Vector2i(first_col, last_col)`), `platforms` (`Vector3i(col, row, length)`,
rows 3-7, one-way), `spikes`, `enemies`, `decor`. Tiles are 64 px, 12 rows, ground on rows 10-11.
`Levels.validate()` and `tests/test_levels.gd` enforce the rules (pit width <= 3, spike/pit
clearance, platforms reachable...). Run the smoke bot afterwards - it must still finish every level.

### Tuning the boss fight

| Knob | Where | Now |
|---|---|---|
| Boss HP / donut damage / damage cap | `editions/*.gd` | 1000 / 10 / none (beginner), 10 (intermediate) |
| Rescue line | `editions/*.gd` `rescue_at` | 320 HP |
| Rescue timing | `boss_rescue.gd` | grill 1.8 s, flight 1.3 s, +10 HP every 0.07 s |
| Angry phase | `boss_attacks.gd` `ANGRY_AT`, `ANGRY_SPEED` | <= 600 HP, attacks 30% faster, lasers unlocked |
| Attack mix | `boss_attacks.gd` `CALM` / `ANGRY` weights | bits, triple bits, aimed fan, skewer rain, low/high laser |
| Attack speed / bullet damage | `editions/*.gd` | 2.4 s / 8 (beginner), 1.7 s / 10 (intermediate) |
| Hearts, moving platform | `boss_scene.gd` constants | every 11 s, +20 HP; platform 5 s round trip |
| Arena ledges | `levels.gd` `arena()` | low ledge (1,7,3), high perch (5,4,2) |

## 5. Boss rules you must not break

1. **Normal play must never win.** `tests/test_flagbox.gd` proves it from the numbers: while
   Xorowats grills and throws, a perfect donut thrower cannot get from `rescue_at` to 0, and while
   the boss eats he heals faster than donuts hurt. If you change damage, cooldown, rescue timing or
   the rescue line, keep those tests green - and never add anything that raises donut damage
   (power-ups, crits...) without updating them.
2. **Memory-editable values are plain `int` members of long-lived objects**, so they keep one
   address for the whole run: `PlainHealth.current` (beginner HP), `XorHealth.enc/key/bar`
   (intermediate), `Game.player_hp`, `Game.damage_points`. Do not turn them into floats, local
   variables, dictionaries or re-created objects. Keep values below 2^31 (players scan 4-byte ints).
3. **The boss HP object lives in the `Game` autoload** and is `reset()` in place on every retry, so
   addresses found by players stay valid.
4. **Intermediate XOR shield** (`xor_health.gd`): HP = `enc ^ key`, re-keyed every 0.5 s; a digest
   detects tampering and heals the boss; `enc == key` (HP 0) is the intended win and is never
   "repaired". The HUD shows `enc` as the shield code. Don't show the HP number in this edition.
5. **The victory screen only reveals the flag for a defeated boss** (`VictoryScene.flag_for`).
6. **Flags are never in the code as plain text.** They are sealed by `tools/seal_flags.py` into
   `editions/sealed_<edition>.gd` (SHA-256 keystream + HMAC tag, secret split in two masks).
   Each export **excludes the other edition** (`exclude_filter` in `export_presets.cfg`).
   This is obfuscation, not real secrecy: a determined player can decompile the PCK (GDRE Tools).

Organizer solutions and traps are documented in `../organizer/SOLUTION.md`.

## 6. Flags, building and releasing

```bash
# re-seal both flags, run unit tests, export all four builds into ../dist_godot/
godot_game/tools/export_all.sh 'BEGINNER_FLAG' 'INTERMEDIATE_FLAG'
# keep the currently sealed flags, just rebuild
godot_game/tools/export_all.sh
```

* Output: `SpringfieldShowdown-{beginner,intermediate}.{x86_64,exe}` - single files, PCK embedded.
* Windows `.exe` files are cross-exported from Linux (`application/modify_resources=false`, so no
  Wine/rcedit needed). Linux builds need glibc 2.28+.
* After a build, check the flag is not readable: `grep -c -a -F 'part_of_flag' dist_godot/*` must
  print 0 for every file.
* The sealed files and the secret inside them are as sensitive as the flags: keep them out of any
  public repo.

## 7. Art, fonts, sound, licences

* **Style: pixel art.** Project-wide nearest-neighbour filtering. Generated heroes are drawn at
  24x32 and tiles at 16x16, then saved at **4x**. `tools/make_pixel_art.py` generates every pose for
  Rosa, Milo and Ivy, tile sets, the boss battle cruiser and the heart, and pixelates the SVG props /
  backdrops / faces (`python3 tools/make_pixel_art.py`, needs Pillow and Godot for SVG rasterising).
  Then re-import.
* Homer, Marge, Bart and Lisa use the provided static, walk and jump art in their respective
  `assets/heroes` folders. Do not generate or add any further Simpsons artwork. The boss and
  Mr. Xorowats faces come from the organizers' own photos.
* **Fonts:** Kenney Pixel (CC0) for all UI - set as `gui/theme/custom_font` in `project.godot`.
  Use `Game.make_label()` / `Game.text_size()`: it is crisp only at multiples of 16 px.
  DejaVu Sans Mono Bold for the flag (unambiguous characters), Noto Serif Black (SIL OFL) for
  "Christmas Special", Comic Neue Bold (SIL OFL) for the traffic-jam speech bubbles. Licence files
  are next to the fonts.
* **Kenney CC0** packs: hills, particles (`assets/KENNEY_LICENSE.txt`). The level enemies are
  original pixel art (`draw_aper` / `draw_bin` in `tools/make_pixel_art.py`).
* **Sound:** short `.ogg` effects in `assets/sfx`, played with `Game.sfx(name, volume_db, pitch)`.
  They are synthesized by `tools/make_sfx.py` (Python stdlib + ffmpeg): edit a sound's function there
  and run `python tools/make_sfx.py [name ...]`. The old Kenney sounds are kept in `sfx_backup_kenney/`.
  Music: three original looping tracks in `assets/music` (level1, level2, boss), composed and
  synthesized by `tools/make_music.py` (numpy + ffmpeg). Scenes call `Game.play_music(name)` /
  `Game.stop_music()`; the same track keeps playing across retries.

## 8. Testing

```bash
cd godot_game
godot4 --headless --path . -s res://tests/run_tests.gd                             # unit tests
godot4 --headless --path . --fixed-fps 60 -- --smoke --hero=milo --edition=beginner # full playthrough bot
python3 ../organizer/godot_selftest.py beginner    # real memory hack against the exported Linux build
python3 ../organizer/godot_selftest.py intermediate # (Linux, needs Xvfb + xdotool + ImageMagick)
```

The smoke bot checks: both levels finish with 0 deaths, donuts hurt the boss but cannot finish him,
Xorowats' rescue brings him back to full, and a simulated memory edit shows the correct flag.
Run it for both editions after any gameplay change. Screenshots on a headless box:

```bash
Xvfb :91 -screen 0 1280x720x24 &
env -u WAYLAND_DISPLAY -u XDG_SESSION_TYPE DISPLAY=:91 godot4 --path . --rendering-driver opengl3 \
    -- --start=boss --hero=ivy --screenshot=/tmp/boss.png --screenshot-delay=3 --quit-after-screenshot
```

## 9. Gotchas (learned the hard way)

* New `class_name` scripts are only registered after `godot4 --headless --path . --import`.
* A `Window` theme does **not** reach labels whose parent is a `CanvasLayer` or `Node2D` - that is
  why the font is set project-wide with `gui/theme/custom_font`.
* Standalone `-s` SceneTree scripts must not reference classes that use the `Game` autoload at
  compile time (the autoload does not exist yet) - load them at runtime instead.
* In zsh, `$args` is not word-split: pass Godot options as separate words.
* Without `env -u WAYLAND_DISPLAY`, windows meant for Xvfb open on your real desktop.
* "N resources still in use at exit" warnings when quitting mid-sound are harmless.
* Scene files are minimal on purpose; adding nodes in the editor is fine, but the scripts also
  create nodes in `_ready()`, so check for duplicates.

## 10. Open items

* The **intermediate flag** is still a placeholder - re-seal with the real one before release.
* The Windows `.exe` builds have **not been run on Windows** yet.
* **No music**; levels and the fight have not had a proper human difficulty playtest.
