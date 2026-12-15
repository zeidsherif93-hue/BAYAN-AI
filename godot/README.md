# Crash Ops 3D prototype

This is the first Godot 4.8 3D gameplay slice for the Crash Ops Android app.

## Current slice
- Procedurally built low-poly training arena.
- Third-person character controller.
- Touch movement zone, right-side camera look, and a TAG button.
- Floating collectible training beacons and progressive waves.
- No network services, subscriptions, paid assets, or external runtime services.

## Run
Open this folder in Godot 4.8 stable and run the main scene.

## Android integration status
This folder is the Godot game source. It is not yet embedded into the Android APK. The next integration step is to export this project as an Android AAR and host it from the existing Android application, then verify the combined APK in GitHub Actions.
