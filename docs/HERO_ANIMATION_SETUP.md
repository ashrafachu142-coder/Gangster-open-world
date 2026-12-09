# Hero animation retarget setup

The player scene now has a dedicated `MixamoAnimationPlayer` and an empty generated animation library. The one-time editor script builds the library from the five Mixamo FBX files already in this repository.

## Run once in Godot 4.7.2

1. Pull the latest `main` branch.
2. Open the project in Godot and wait until the FileSystem import scan finishes.
3. Open `scripts/setup_humanoid_retarget.gd` in the Script editor.
4. Choose **File → Run**.
5. Wait for the Output panel to show `SUCCESS: saved res://animations/player_humanoid.tres`.
6. Run the game and test idle, start-walk, walk, sprint, and jump.

The script checks the existing hero Skeleton3D and Mixamo skeletons before changing import settings. It creates separate humanoid BoneMaps for the custom hero and the Mixamo source clips, writes Godot 4.7 per-skeleton settings under `params/_subresources/nodes`, reimports the assets with the Rest Fixer / Overwrite Axis method, builds the animation library, and removes horizontal Hips root motion so the CharacterBody3D controller remains in charge of movement.

If a required bone is not found, the script stops before applying import settings and prints the missing profile bones. Do not bypass that check by guessing mappings.

## Generated files

- `assets/retarget/bonemaps/*.tres` — source and hero BoneMaps.
- `animations/player_humanoid.tres` — extracted, retargeted animation library.
- The existing hero model and movement controls are preserved.

The generated BoneMaps, animation library, and updated `.import` settings are created on the device running Godot. After a successful setup, commit those generated files and import-setting changes if they should be shared with another clone.

## Validation status

The GitHub changes wire the retargeted player and provide the setup automation. The script has not yet been run in the project's Godot editor, and the animations have not yet been visually verified in-game.