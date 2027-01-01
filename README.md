# YumeBox 🌙

Anime/movie discovery + tracker + player app by Abdullah.
OLED pure-black flat UI, coral red accent.

## Features
- Home: hero carousel, trending, top rated, this season (live AniList data)
- Browse: search + genre filter
- Details: rating, genres, description, episode grid, trailer (YouTube)
- Player: play your own video links (mp4), white progress bar with slight glow,
  ±10s skip, speed control, fullscreen, continue-watching progress
- My List + profile stats, saved on device

## Note
YumeBox does not host or stream copyrighted content. Anime info/posters come
from the public AniList API. Videos play only from links the user adds.

## Build
Push to `main` — GitHub Actions builds `YumeBox-APK` artifact (debug APK).
Package: `com.abdullah.yumebox` · minSdk 24 · targetSdk 34 · Gradle 8.7 · AGP 8.5.2
