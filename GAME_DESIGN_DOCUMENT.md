# Vigil of Ash — Game Design Document

Version 0.2 (vertical slice). Status markers: **[built]** implemented and covered by automated tests,
**[partial]** functional foundation with known gaps, **[planned]** designed, not implemented.

## 1. Pillars

1. **Readable, punishing, fair combat.** Every enemy attack has a visible windup of at least 0.45 s
   (enforced by a data test). No random damage rolls. Deaths should always be the player's lesson.
2. **The world is the story.** Lore lives in inscriptions, item text and architecture; nothing is
   explained directly.
3. **Interconnection over size.** A small space that folds back on itself (shortcuts) beats a large
   empty one.
4. **Fire against silence.** The visual language is warm ember light pushing against cold moonlit ash.

## 2. Identity

| | |
|---|---|
| Title | Vigil of Ash |
| Genre | Third-person dark fantasy action RPG ("Soulslike") |
| Engine | Godot 4.4, Forward+ (falls back to Compatibility) |
| Camera | Third-person orbit, lock-on |
| Slice length | ~20–40 minutes for a first clear |

Inspirations are tonal and mechanical (stamina-gated melee, checkpoint resets, ember recovery).
No characters, places, text, music, animation or assets from any existing game are used.

## 3. Core loop

Explore → fight → die or reach a **Lantern** (checkpoint) → rest (heal, refill flasks, enemies
return, save) → spend **Embers** on levels/upgrades → push further → open a shortcut → beat the boss.

Death drops all carried Embers as a **remnant** at the last safe ground position. Reach it to reclaim
them; die again first and they are gone. **[built]**

## 4. Player

### 4.1 Movement **[built]**
Walk 2.0 m/s · run 4.4 · sprint 6.8 (14 stamina/s) · lock-on strafe 3.3 · guarding 1.8.
Acceleration-based (momentum), camera-relative, turns toward movement; faces target when locked.
Jump (12 stamina). Falls: >4.5 m deal damage, >12 m are lethal. Slopes up to 46°.

### 4.2 Evasion **[built]**
| Action | Stamina | Duration | I-frames |
|---|---|---|---|
| Roll (with direction) | 18 | 0.66 s | 0.06–0.44 s |
| Backstep (no direction) | 18 | 0.45 s | 0.04–0.22 s |

### 4.3 Attacks **[built]**
Every attack is an `AttackData` resource with **startup / active / recovery**, cancel point,
damage multiplier, poise and posture damage, stamina cost, lunge, tracking (turn rate that **stops
when the swing goes active**), hyperarmour, sound and effect. The animation clip is *generated from*
those numbers, so visuals and hitboxes cannot drift apart.

Longsword: 3-hit light combo (diagonal cut, rising backhand, thrust), heavy overhead cleave
(hyperarmour), hold-to-charge heavy (×2.15), critical thrust. Dagger: faster, lower damage, DEX.

### 4.4 Defence **[built]**
- **Guard** (hold): blocks frontal 140°; leaks `1 - block_absorb` damage; costs stamina by weapon
  stability; running out of stamina = guard break (stagger).
- **Parry** (tap, 14 stamina): window 0.06–0.28 s. Any parry opens a **riposte** (1.7 s);
  **perfect parry** (0.06–0.14 s) holds it 2.4 s and refunds the stamina. Area attacks cannot be parried.
- **Critical attacks**: riposte on a broken enemy; **backstab** on any human-sized enemy from behind.

### 4.5 Healing **[built]**
Ember Flask: 4 charges (+1 per Ashen Vial), 1.1 s drink, heal at 0.55 s, slow movement, interruptible.

## 5. Combat model

Damage per type (deterministic, see `DamageCalculator`):
```
raw       = attack_rating × attack.damage_mult × (2.6 if critical)
mitigated = raw × lerp(0.10, 1.0, raw / (raw + defence × 1.5))
final     = mitigated × (1 − absorption)
```
**Poise** (depletes, regenerates after 2.5 s) decides flinching. **Posture** (fills from blocks,
heavy hits and parries) breaks into a riposte opening. **Burn** (status) builds up from fire attacks,
decays over time and deals damage over 5 s when it procs; Devotion resists it. **[built]**

## 6. Progression **[built]**

Six attributes: Vigor (HP), Endurance (stamina), Strength, Dexterity, Intellect (fire scaling),
Devotion (flask potency, burn resistance). Level cost `140 + 22L + 1.7L²`.
Weapon AR = `base × upgrade × (1 + Sstr·f(STR) + Sdex·f(DEX))`, `f(x) = 1 − e^(−x/30)`; unmet
requirements → ×0.6. Tempering: Ember Shard + embers, up to +5.

## 7. Enemies **[built]**

### Hollow Thrall / Thrall Vanguard
Perception: 60° half-angle vision cone, 16 m, line-of-sight raycast; close-range awareness;
hearing via noise events (sprinting, landing, combat). States: idle, patrol, investigate, alert
(rallies allies with a shout), chase (navmesh), engage (spacing + strafing), attack, recover,
retreat (low HP, guarded), search (last known position), return (heals at its post), leash.
Reactions: may block or step back when the player winds up (once per swing).
Group fairness: **attack tokens** — only one enemy swings at a time.

| Attack | Startup | Notes |
|---|---|---|
| Slash | 0.55 | bread and butter |
| Backhand → Slash | 0.50 | chains into a second swing |
| Overhead | 0.85 | heavy poise damage |
| Lunge | 0.62 | gap closer, 2.6–5.5 m |
| Delayed overhead | 1.30 | 0.5 s hold — punishes panic rolls |

## 8. Boss — Calvaine, the Bell-Warden **[built]**

4.4 m tall warden in blackened bronze and crimson robes, wearing a small bell as a helm; wields the
torn-out clapper of the great bell as a two-handed maul.

**Arena:** the open-air Belfry atop the cathedral; the fallen Vesper Bell lies cracked beyond the
parapet. Entry through the **Ash Veil**. First entry plays an intro cinematic (skippable).

**Phase 1 (100–50%)**: sweep → return sweep, overhead slam with low shockwave ring (jump or roll),
charging thrust from range, delayed slam.

**Transition**: invulnerable roar (2.5 s), telegraphed knock-back ring, the bell tolls, candles and
eye flare, maul ignites, music crossfades.

**Phase 2 (50–0%)**: ×1.15 speed; adds leaping slam (lands where you *were*), Ember Wake (three
travelling fire waves that build Burn), burning sweep → slam.

Fairness rules (tested): every boss move readable even at phase-2 speed (≥0.5 s), tracking stops
when swings go active, shockwaves are low enough to jump, all hazards are roll-through.

Reward: 3200 embers, *Clapper of the Stilled Bell* (lore), Belfry Lantern.

## 9. Level — "The Stilled Belfry"

```
            [Belfry arena + Vesper Bell]
                     |  Ash Veil
               [stair ascent]
                     |
   [Side Chapel]--[Nave of the Stilled Bell]
        |                    |
 [Penitents' Corridor]   [Gatehouse]
        |                    |
        +---(gate)---[Ashen Courtyard * Lantern]
```
Shortcut: the corridor's lever opens the courtyard's east gate (only from the corridor side).
Secrets/loot: Ember Shards, Keeper's Remnant, Ashen Vial behind the altar, Penitent's Mercy dagger,
Ring of the Long Wick near the lever. Four inscriptions carry the lore. **[built]**

## 10. Presentation

- **Audio [partial]:** full 3D positional SFX with pooling and voice stealing, reverb zone in the
  nave and corridor, ambience beds per zone, crossfading exploration / boss phase 1 / phase 2 music.
  All sounds are *synthesized placeholders* (see ASSET_CREDITS.md). **No voice acting** — boss lines
  are subtitles only.
- **VFX [built]:** sword trails, sparks, restrained blood, dust, embers, fire/smoke, shockwave rings,
  fire waves, burn aura, heal glow, death ash, falling ash weather, volumetric moon shafts.
- **UI [built]:** title screen with live 3D vignette, HUD (HP/stamina with damage trails, burn
  meter, flask/weapon, embers), boss bar with damage counter, lock-on reticle, prompts, item
  notifications, banners, subtitles, death screen, letterboxed cinematics, pause, settings,
  lantern menu (level up / temper), inventory with item details and weapon comparison.

## 11. v0.3 additions **[built]**

- Protagonist identity, equipment-driven appearance, signature glow and cloak physics (see CHANGELOG).
- Tallow Hound: ambush pack predator; teaches the player to watch graves and strike backs.
- Equip load: light (<30%) quick rolls with longer i-frames, medium, heavy (≥70%) slow tumble.
- Weapons recoil off walls (not floors; not during hyperarmour swings) — fight in open spaces.
- Weather: ash ↔ rain ↔ storm cycles outdoors; wet stone; lightning illuminates the courtyard.
- Secrets: illusory wall in the nave (strike it) hides the Warden's reliquary.

## 12. Not in the slice **[planned]**

Bows and spellcasting, greatsword/spear/axe/hammer movesets (data types exist), visible armour
swapping, NPCs/dialogue/quests, map, multiple endings, weather beyond ash, day/night, controller
glyphs, key rebinding UI, localisation. See DEVELOPMENT_ROADMAP.md.
