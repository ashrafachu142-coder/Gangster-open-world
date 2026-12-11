# Hero animation retarget setup

The player scene now has a dedicated `MixamoAnimationPlayer` and an empty generated animation library. The one-time editor script builds the library from the five Mixamo FBX files already in this repository.

## Automated GitHub setup

The `Godot humanoid retarget verification` GitHub Actions workflow now runs the setup automatically on relevant pushes to `main`. It imports the existing hero and five Mixamo clips, builds the native Godot humanoid AnimationLibrary, validates that every clip contains real tracks targeting the hero skeleton, and commits the generated resources only after validation succeeds.

The Android APK workflow waits for a successful retarget workflow before packaging the game. You do not need to run the editor setup script manually on your phone. Pull `main` after the retarget workflow succeeds, then let Godot reimport the generated resources.

For a manual recovery run, open `scripts/setup_humanoid_retarget.gd` in Godot 4.7.2 and choose **File → Run**.

The script checks the existing hero Skeleton3D and Mixamo skeletons before changing import settings. It creates separate humanoid BoneMaps for the custom hero and the Mixamo source clips, writes Godot 4.7 per-skeleton settings under `params/_subresources/nodes`, reimports the assets with the Rest Fixer / Overwrite Axis method, builds the animation library, and removes horizontal Hips root motion so the CharacterBody3D controller remains in charge of movement.

If a required bone is not found, the script stops before applying import settings and prints the missing profile bones. Do not bypass that check by guessing mappings.

## Generated files

- `assets/retarget/bonemaps/*.tres` — source and hero BoneMaps.
- `animations/player_humanoid.tres` — extracted, retargeted animation library.
- The existing hero model and movement controls are preserved.

The generated BoneMaps, animation library, and updated `.import` settings are created on the device running Godot. After a successful setup, commit those generated files and import-setting changes if they should be shared with another clone.

## Validation status

GitHub Actions validates the five clips structurally against the imported hero skeleton. This proves that the clips contain bone tracks addressed to the real hero rig; it does not replace a visual in-game check on the Android device.