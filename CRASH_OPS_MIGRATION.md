# Crash Ops — migration plan

This branch is the isolated development line for converting the BAYAN-AI Android application into the separate Crash Ops game app.

## Safety of the original project
- The `main` branch remains the BAYAN-AI application.
- All Crash Ops work belongs on `crash-ops-development`.
- Do not merge game changes into `main`.

## Android migration
- Retain the existing Android Gradle / Kotlin / GitHub Actions workflow as the delivery foundation.
- Replace the BAYAN product UI and app identity on this branch only.
- Use the Crash Ops-specific Android namespace and applicationId: `com.crashops.game`.
- Compose is used for native menus and HUD elements; it is not the 3D game renderer.
- The selected 3D integration direction is the official Godot Android library embedded in the existing Android application. Godot documents an Android library/AAR integration path and a host Activity/Fragment lifecycle for embedding its renderer in an existing Gradle project.
- Keep the Godot scene/project as source in this repository and make Android CI export/package it as part of the APK build. Do not treat a separate Godot APK as the final Android app.

## Game milestones
1. Android shell, Crash Ops main menu, navigation, settings and touch layout.
2. Embedded Godot runtime and a playable 3D test arena with mobile movement/camera controls.
3. Four environments: Underground Maze, Abandoned Factory, Desert Outpost, Frozen Base.
4. Stylized fictional arcade opponents, health, respawn and objectives.
5. Progression, cosmetics, sound, minimap and game settings.
6. Device testing, performance checks, APK build and release validation.

## Current verified state
- Development branch created from `main`; original `main` remains untouched.
- Android application identity changed on this branch to Crash Ops.
- A first offline training arena exists in the Android Compose shell. It has tap-to-tag targets, player movement controls, score, health/energy display, reload, and progressive target waves.
- GitHub Actions successfully built and uploaded the initial debug APK for commit `fd2ece1881baf7b8773ed17f5c84b5a761117ade`.
- The wave progression and contact-damage timing updates are committed as `650f14122f693d7b55c2ad2e9665f7fa5118e639` and `1d3b940051005a6a756aca04221bbaa53d58d156`. Their CI runs are still being checked; the earlier APK does not contain these newer commits.
- Added a Godot 4.8 source project under `godot/` with a procedurally generated 3D training arena, player capsule, touch movement/look zones, TAG interaction, moving collectible beacons, score and progressive waves.
- Added an embedded Godot host Activity to the existing Android app, using the official GodotFragment/GodotHost lifecycle pattern. The main menu now exposes a 3D arena launch and keeps the 2D prototype as a fallback.
- Added the official Godot 4.8 runtime AAR and project AAR dependencies to the Android Gradle configuration.
- Updated CI to cache the Godot 4.8 editor, Android export templates, and runtime AAR; export the Godot project as an Android AAR; then build/test the single Android app APK. CI uses a concurrency group so newer pushes cancel obsolete builds.
- The first combined AAR export and Android build is currently being validated; do not mark the embedded 3D APK as complete until the workflow passes and the artifact is present.
- No paid services or online backend are required for this offline prototype. The project uses freely available Godot and GitHub public-repository workflows.
