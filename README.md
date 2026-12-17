# Vigil of Ash

An original dark fantasy third-person action RPG in the Soulslike tradition, built in **Godot 4.4**.
This repository contains a **playable, tested vertical slice**: one interconnected area, two enemy
types, and a two-phase boss, plus the systems a full game grows from.

> *The last lantern of Oremund still burns.*

## Status at a glance

| System | Status | Notes |
|---|---|---|
| Third-person controller (walk/run/sprint, roll, backstep, jump, fall damage, lock-on camera) | ✅ Finished | Tested: momentum, camera-relative input, i-frames, falls |
| Combat (light combos, heavy, charged heavy, guard, parry → riposte, backstab, poise, posture, burn) | ✅ Finished | Frame data in `.tres`; animation clips generated from it |
| Weapons: longsword, dagger, greatsword (each its own moveset) | ✅ Finished | Longsword rune channel glows and casts light; more classes designed, not built |
| Protagonist "Ashen Vigil" armour: engraved blacksteel + gold filigree, spiked pauldrons, pointed visor with ember eyes, cloak | ✅ Functional / ⚠️ art temporary | Glowing inscriptions, helmet toggle (H), equipment swaps the look, spring-bone cloak |
| Tallow Hound (original quadruped) + bestiary | ✅ Functional / 🟡 sculpted model (procedural) | Sculpted, retopologised, skinned glTF with baked 2K PBR maps (tools/blender); 21-joint rig, ambush AI, weak point |
| Gothic architecture pass: pointed arches, ribbed vaults, spired towers, rose window, gargoyles, stained-glass light | ✅ Built | Still assembled from primitives, not sculpted kit pieces |
| Weathering shader (moss, grime, rain streaks, wetness), breakables, illusory wall + secret reliquary | ✅ Finished | |
| Weapon/world collision (wall recoil), material-aware impacts, surface footsteps, equip-load rolls | ✅ Finished | |
| Weather: ashfall, rain, thunderstorms with lightning; wet surfaces | ✅ Finished | Photosensitivity option softens flashes |
| Enemy AI (Hollow Thrall, Thrall Vanguard) | ✅ Finished | Vision cone + LOS + hearing, 10 states, attack tokens |
| Boss: Calvaine, the Bell-Warden (2 phases, intro cinematic) | ✅ Finished | |
| Level "The Stilled Belfry" (6 connected spaces, shortcut, secrets, lore) | ✅ Finished | Built from modular primitives; full route walk-tested |
| Lanterns, embers, remnants, leveling (6 attributes), tempering, inventory/equipment | ✅ Finished | |
| Save system (versioned, checksummed, backup, migration, validation) | ✅ Finished | |
| HUD, title screen, pause, settings (Low/Medium/High/Ultra), lantern & inventory menus | ✅ Finished | |
| VFX (trails, sparks, fire, shockwaves, fog shafts, ash) | ✅ Finished | |
| **Character & creature models** | 🟡 In progress (brief 30) | Hound and Hollow Thrall are now sculpted, skinned, PBR-baked models from the scripted Blender pipeline; protagonist, Warden and Calvaine are still primitives. Procedural sculpting is not an artist's hand sculpt — see `documentation/VISUAL_OVERHAUL_PLAN.md` |
| **Animation** | ⚠️ Temporary | Procedural poses; timing-accurate but stiff, foot sliding, no IK |
| **Sound & music** | ⚠️ Placeholder | All synthesized in `tools/generate_audio.py`; not recorded Foley or a composed score |
| **Voice acting** | ❌ None | Boss lines are subtitles only |
| NPCs, dialogue, quests, map, bows, magic, endings | ❌ Planned | See `DEVELOPMENT_ROADMAP.md` |

## Run it

**Pre-built (if you received `VigilOfAsh-windows.zip`)**: unzip, keep `VigilOfAsh.exe` and
`VigilOfAsh.pck` together, run the `.exe`. Windows may warn because the build is unsigned.

**From source**
1. Install [Godot 4.4.1](https://godotengine.org/download) (standard build, not .NET).
2. Open `project.godot` in the editor (first import takes a minute), press **F5**.
   Or headless: `godot --path .`

Low-end machines: Settings → Graphics quality → **Low** (no volumetrics/SSAO, 77% render scale
with FSR). Without Vulkan the game falls back to the OpenGL renderer and starts on Low.

## Controls

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Move / look | WASD / mouse | Left / right stick |
| Light attack | LMB | RB |
| Heavy (hold to charge) | R | RT |
| Guard | RMB | LB |
| Parry | F | LT |
| Roll (with direction) / backstep | Space | B |
| Sprint / walk | Shift / Alt | L3 |
| Jump | C | A |
| Lock on / switch target | Tab or MMB / flick mouse | R3 / flick stick |
| Ember Flask | Q | X |
| Remove / wear helmet | H | D-pad up |
| Interact | E | Y |
| Switch weapon | 1 | D-pad right |
| Inventory / pause | I / Esc | Back / Start |

## Build executables

```bash
# one-time: install export templates for 4.4.1 (Editor → Manage Export Templates)
godot --headless --path . --export-release "Windows Desktop" build/windows/VigilOfAsh.exe
godot --headless --path . --export-release "Linux" build/linux/VigilOfAsh.x86_64
```

## Test it

```bash
./tools/run_tests.sh      # 73 unit + integration tests; fails on any runtime script error
./tools/benchmark.sh      # CPU cost of the simulation (AI, animation, physics, navigation)
xvfb-run godot --path . res://tools/screenshot_tour.tscn -- /tmp/shots high   # visual check
```
Results and methodology: [TESTING.md](TESTING.md).

## Regenerate assets and data

```bash
python3 tools/generate_textures.py      # numpy, scipy, opencv
python3 tools/generate_audio.py         # numpy, scipy
godot --headless --path . --script res://tools/generate_data.gd   # rewrites resources/*.tres
```

Trailer (needs a GPU or software Vulkan; ffmpeg; Python with numpy, scipy, opencv, Pillow):

```bash
xvfb-run godot --path . --resolution 1280x720 --fixed-fps 30 \
    --write-movie /tmp/trailer/A/f.png res://tools/trailer_capture.tscn -- lantern,towers,nave,bell
# ...more batches (B, C, ...) for the other shots, then:
python3 tools/trailer_edit.py           # -> /tmp/trailer/edit/vigil_of_ash_trailer.mp4
```

## Documentation

[Game design](GAME_DESIGN_DOCUMENT.md) · [Architecture](PROJECT_ARCHITECTURE.md) ·
[Narrative bible](documentation/NARRATIVE_BIBLE.md) · [Roadmap](DEVELOPMENT_ROADMAP.md) ·
[Testing](TESTING.md) · [Bug tracker](documentation/BUG_TRACKER.md) ·
[Asset pipeline](documentation/ASSET_PIPELINE.md) · [Asset credits](ASSET_CREDITS.md) ·
[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md)

## Dependencies

| Dependency | Why | Required for |
|---|---|---|
| Godot 4.4.1 | engine | everything |
| Python 3 + numpy, scipy, opencv-python | asset generators | regenerating textures/audio only |
| xvfb (Linux) | screenshot tools | visual verification only |

No plugins, no add-ons, no network access at runtime.

## License

Code and generated assets: MIT (see `LICENSE`). Fonts: SIL OFL 1.1. See `ASSET_CREDITS.md`.
