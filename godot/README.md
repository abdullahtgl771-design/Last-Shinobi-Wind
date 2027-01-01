# Shinobi Godot

Anime open-world game built from scratch in **Godot 4.3** (free, open source).
Replaces the old WebView/Three.js version. Everything — world, characters,
enemies, UI — is built procedurally in `main.gd`, so the project is just a
few text files and builds anywhere.

## World
Medium Japanese-style open world (~480×480 m):
- 🏡 **Gram (Village)** — houses, market stalls, farm, pond, sakura trees, lanterns
- 🌲 **Bon (Forest)** — pine forest, shrubs, rocks, fallen logs, torii gate
- ⛰ **Pahar (Mountain)** — snow-capped peaks, shrine, stone lanterns
- 🌊 **Nodi (River)** — arched bridge, fishing hut, reeds
- 🏙 **City** — 2–4 floor Japanese buildings
- 🕌 **Masjid** — dome, minarets, crescent (landmark)
- ⛩ **Temple** — 5-tier pagoda (landmark)
- ⛪ **Church** — steeple, cross, stained glass (landmark)

Day/night cycle, rain/snow/fog weather, zone name toasts.

## Characters
- **Boy — Astronomer Explorer**: brown spiky hair, white/navy/gold long coat,
  starry panels, cyan gem, belt pouches + compass, katana.
- **Girl — Celestial Navigator**: long dark-blue ponytail, white/navy/gold
  dress-coat, cyan gem, thigh-high stockings, heeled boots, katana.
- Swap anytime with the 👥 button (or `C` key).

## Controls
| Action | Touch | Keyboard |
|---|---|---|
| Move | Left-half virtual joystick | WASD / arrows |
| Slow run | Joystick | WASD |
| Fast run | Joystick + 🏃 hold | Shift + WASD |
| Attack | ⚔ button | F / J |
| Jump | ⬆ button | Space |
| Swap character | 👥 button | C |
| Camera | Right-half drag, pinch zoom | Mouse drag (touch emulation) |

Enemies chase and attack; kill them with the katana (3 hits). Player HP bar
at the bottom; death shows a respawn screen.

## Build
Push to GitHub `main` — GitHub Actions downloads Godot 4.3 headless +
export templates, sets up JDK 17 + Android SDK, creates a debug keystore,
and exports the APK as artifact **Shinobi-Godot-APK**
(`.github/workflows/build-apk.yml`).

Local: open the folder in Godot 4.3, or export with the `Android` preset
(package `com.abdullah.shinobi`, arm64, debug signed).

## Honest limitations
- Characters are code-built stylized anime (primitives), not sculpted
  same-to-same models from the reference sheet. A rigged `.glb` model can
  replace them later.
- Animation is code-driven limb swing (idle/slow/fast/attack/death fall),
  not the Mixamo FBX clips.
- No climbing/swimming/fruit/fast-travel/quests/boss yet — planned phases.
