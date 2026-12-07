# Nallur Syndicate — Godot 4.5 rebuild workspace

This archive is the Godot project supplied for the Nallur Syndicate rebuild. It keeps the existing playable foundation and imported assets while beginning a visual/architecture rebuild.

## Open on an Android phone

1. Install the official **Godot Engine Editor** Android app (not the game/player app).
2. Extract this ZIP into a folder on the phone's internal storage. Do not open the project from inside the ZIP viewer.
3. In Godot Editor, use **Import** / **Scan** and select the extracted folder containing `project.godot`.
4. Allow the first asset import to finish. The first import can take several minutes on a phone.
5. Open `project.godot`, then press **Run Project**.
6. For Android export, install the matching Godot export templates and configure an Android export preset. Test on the phone before sharing an APK.

## Important scope note

This is a rebuild foundation, not a finished AAA game. Photorealism requires high-quality, properly licensed authored 3D assets, materials, animation, sound and substantial device testing. This pass does not claim to have replaced the existing hero/vehicle models with AAA assets or to have passed an Android runtime test. The original models and gameplay systems are retained.

## Current visual rebuild pass

- Added street-facing facade articulation: concrete pilasters, shopfront ledges and slim awning supports.
- Improved balcony silhouettes with separated metal balusters rather than a single solid rail.
- Added a continuous distant urban perimeter behind the skyline towers to reduce the abrupt empty-horizon look.
- Preserved the mobile-compatible Compatibility renderer and existing quality controls.

## Controls

Keyboard/gamepad mappings are defined in `project.godot`. On-screen mobile controls are provided by the existing HUD/Pillowfort gamepad integration.
