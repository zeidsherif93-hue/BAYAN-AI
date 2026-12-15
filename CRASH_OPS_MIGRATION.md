# Crash Ops — migration plan

This branch is the isolated development line for converting the BAYAN-AI Android application into the separate Crash Ops game app.

## Safety of the original project
- The `main` branch remains the BAYAN-AI application.
- All Crash Ops work belongs on `crash-ops-development`.
- Do not merge game changes into `main`.

## Android migration
- Retain the existing Android Gradle / Kotlin / GitHub Actions workflow as the delivery foundation.
- Replace the BAYAN product UI and app identity on this branch only.
- Change the Android namespace and applicationId to a Crash Ops-specific identifier before producing distributable builds.
- Integrate a real-time 3D game runtime into the Android APK; Compose is for native menus/settings, not the 3D game renderer.

## Game milestones
1. Android shell, Crash Ops main menu, navigation, settings and touch layout.
2. Playable 3D test arena, player movement, camera and touch controls.
3. Four environments: Underground Maze, Abandoned Factory, Desert Outpost, Frozen Base.
4. Fictional game combat loop, AI opponents, health, respawn and objectives.
5. Fictional equipment selection, progression, cosmetics, sound and minimap.
6. Device testing, performance checks, APK build and release validation.

## Current verified state
- Development branch created from `main`.
- Android Gradle project and current GitHub Actions workflow inspected.
- No game implementation or APK build is claimed complete yet.
