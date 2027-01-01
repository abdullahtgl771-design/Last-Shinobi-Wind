# Samurai Open World (Godot 4.3)

Semi-realistic samurai open world, fully procedural (no external assets).
Genshin-style structure: party of two (Ren the ronin, Yuna the crimson miko),
elemental skill + burst, stamina, glide / climb / swim, minimap, quest chain,
treasure chests, shrine waypoints with fast travel, oni boss at the castle.

World: village, bamboo forest, sakura grove, pine forest, snow mountain,
river + waterfall + lake, rice terraces, beach, pagoda, castle. Day/night,
rain/fog weather, NPCs, bandit/oni camps.

## Controls
Touch: left dynamic joystick, drag right side = camera, pinch = zoom,
buttons: attack / SKILL / BURST / JUMP (hold in air = glide) / RUN / F interact,
party icons top-right = swap character, II = pause + fast travel.

PC: WASD move, mouse drag camera, LMB or J attack, E skill, Q burst,
Space jump (hold falling = glide), Shift sprint, 1/2 swap, F interact, Esc pause.

## Build
GitHub Actions workflow `build-godot-apk.yml` exports the Android APK
(artifact: Shinobi-Godot-APK).

## 3D model credits (CC0)
- Characters: KayKit Adventurers (Knight, Rogue_Hooded, Barbarian) by Kay Lousberg — CC0 1.0, downloaded at runtime from GitHub/jsDelivr, cached in user://model_cache.
- Buildings/trees: Japanese wooden house, castle, torii gate, pagoda, cherry blossom tree from Mint free library — CC0 1.0, downloaded at runtime.
- First launch needs internet (~24 MB); afterwards models load from cache. Offline first launch falls back to simple primitive models.
