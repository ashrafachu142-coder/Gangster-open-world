# Male Adult 04 VRM — integration status

## Selected asset

- Model: Microsoft Rocketbox **Male Adult 04**, VRM 0.x.
- Source: https://shapeweld.com/free-vrm-models/rocketbox-male-adult-04
- Licence: MIT, Copyright (c) 2020 Microsoft. Keep the licence and copyright notice beside the model.
- Source package: ZIP containing the VRM and licence.
- Reported model characteristics: 52 bones, one texture, facial expressions and visemes. The model package does **not** provide the gameplay locomotion clips (idle, walk, run, jump).

## Why the active hero is not switched by the installer

The current `scenes/player.tscn` uses `assets/models/hero.glb` and attaches `MixamoBridge`. The current bridge expects the five clips in `animations/player_humanoid.tres`, whose tracks were authored against the existing GLB skeleton. A VRM import has a different humanoid skeleton mapping. Pointing the scene at the VRM before validating those bone paths would risk recreating the twisted/misaligned animation problem.

The installer therefore stages the model and the upstream importer while preserving the currently playable character, controller, collision, camera, and animation bridge. The next integration step is to inspect the imported VRM's actual skeleton and generate/test a VRM-specific retargeted library for idle, start-walk, walk, run, and jump. Only after that passes should `scenes/player.tscn` be switched.

## Android / Termux installation

1. Download the Male Adult 04 ZIP from the source page above. Keep the ZIP intact so the included licence is retained.
2. From the repository root, run:

   ```sh
   bash tools/install_male_adult_04_vrm.sh /storage/emulated/0/Download/<downloaded-zip-name>.zip
   ```

3. Open/import the project once with Godot 4.7.x so the VRM importer processes the model.
4. Run the project's headless diagnostics and inspect the generated skeleton report before any hero-scene swap.

The script downloads the V-Sekai importer from https://github.com/V-Sekai/godot-vrm and installs its required folders at the exact paths `addons/vrm` and `addons/Godot-MToon-Shader`. It enables those two plugins while preserving the existing retarget CI plugin.

## Validation gate before hero replacement

- VRM import succeeds on Godot 4.7.x with no missing materials or scripts.
- Correct adult-human scale, forward direction, ground contact, and close third-person framing.
- Skeleton profile and all required humanoid bone mappings are confirmed from the imported asset, not guessed.
- Idle, start-walk, walk, run, jump, landing, turning, and stop are tested for foot sliding, twisting, clipping, and root drift.
- Android build starts and the character is visually checked on device.

Headless import is necessary but not sufficient; it does not certify visual quality or Android runtime performance.
