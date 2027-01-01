# Yume Launcher

A real Android home-screen launcher in native Java (no external dependencies).

## Features
- Uses your phone's current wallpaper (transparent window, wallpaper parallax while paging)
- Shows your real installed apps with real icons
- Large 62dp icons, 4 columns, no labels on the home screen (labels in the drawer)
- Swipe left/right between home pages with page dots
- Swipe up from the bottom to open the app drawer (search + labels)
- App opening animation: the tapped icon scales up to the center on a black splash, then the app launches
- Long-press edit mode: icons jiggle, Depth-Effect Homescreen bar with Wallpapers / Widgets / Icon Style / Settings
- Glass dock (Phone, Messages, Camera, Browser resolved from your phone)
- Clock/date header, search pill, Dynamic Island style pill
- Icon size/style and home/dock order saved in SharedPreferences

## Build
GitHub Actions workflow `.github/workflows/build-apk.yml` builds a debug APK
(artifact: `Launcher-APK`) on every push to `main`, or run it manually from the
Actions tab. Locally: `gradle assembleDebug` with JDK 17.

## Install and set as default
1. Download `Launcher-APK` from the Actions run and install `app-debug.apk`
   (allow installs from your browser/files app if Android asks).
2. Press the Home button and choose **Yume Launcher**, then tap **Always**.
   Or go to Settings > Apps > Default apps > Home app > Yume Launcher.
3. To switch back, change the Home app in the same Settings screen.

## Notes / limitations
- Notification badges are not shown (they need notification-listener access).
- Real app widgets are not hosted yet; the Widgets button is a placeholder.
- The closing animation is best-effort: Android controls the return-to-home
  transition, so the launcher fades its splash overlay out on resume.
