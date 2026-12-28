# Last Shinobi Wind

Android landscape APK wrapper for the original 3D ninja game.

- Package: `com.lastshinobi.wind`
- Orientation: landscape (locked)
- Display: fullscreen immersive gameplay
- Build workflow: `.github/workflows/build-apk.yml`

The original game source belongs at `app/src/main/assets/index.html`. The complete Android project ZIP includes that file, already renamed and configured to use local assets.

Run **Actions → Build Android APK → Run workflow** after the game HTML is present. The APK is uploaded as the `Last-Shinobi-Wind-APK` workflow artifact.
