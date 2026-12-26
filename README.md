# Shadow Blade 3D

A 3D ninja action-combat game built with **Godot 4.3** (Mobile renderer) for Android and Desktop.

## Features
- **12-Mission Ninja Campaign (`M01`–`M12`)** with progressive enemy scaling, XP & leveling, save persistence, and Endless Mode after completing all 12 missions.
- **3D Courtyard Arena** with elevated dojo dais, stone pillars, moonlit lighting, and collectible Health Orbs.
- **Responsive Combat & Movement**: camera-relative movement, sprint, coyote-time jump, shadow dash with invulnerability frames, katana combo slashes, and knockback.
- **Enemy AI**: patrol waypoints, line-of-sight checks, obstacle steering, telegraphed attack windups, and overhead 3D health bars.
- **Multi-Touch Mobile Controls**: virtual joystick (push outer edge to sprint), simultaneous SLASH / JUMP / DASH buttons, and right-screen touch camera rotation.

## Controls
- **Android / Touch:** Left virtual joystick to move (outer ring = sprint), drag right side of screen to rotate camera, tap **SLASH** / **JUMP** / **DASH**.
- **PC / Keyboard & Mouse:** `WASD` / Arrow keys to move, `Shift` to sprint, `Space` to jump, `Left Click` / `J` to slash, `Right Click` / `E` to dash, `Esc` to pause.

## Signed Android APK Build (CI)
GitHub Actions (`.github/workflows/build-apk.yml`) automatically imports, exports, signs, and verifies `build/shadow-blade.apk` using `apksigner verify`.
- By default, CI generates a signing keystore automatically so every build is properly signed and installable on Android.
- For consistent Play Store / update signing across builds, add these repository secrets:
  - `ANDROID_KEYSTORE_BASE64`
  - `ANDROID_KEYSTORE_ALIAS`
  - `ANDROID_KEYSTORE_PASS`
