# Male Adult 04 — animated GLB pack integration

## Animated pack source

- Page: https://models.codelove.in/models/male-adult-04/
- The listing describes a separate **Complete pack ZIP** containing the Male Adult 04 GLB, 10 animation clips, and an MIT licence.
- The listing specifies an 80-bone Biped skeleton, 8,684 triangles, 5,448 vertices, five 1024 px textures, and 1.87 m height.
- The VRM already staged at `assets/models/hero/male_adult_04.vrm` is a separate file/version. Do not assume its skeleton or animations are identical to this GLB pack.

## Safe staging

The Complete pack has already been staged locally at:

`assets/models/candidates/male_adult_04_complete/`

If staging it again on a clean checkout, use the installer only after confirming its target path and archive contents. Never overwrite or delete the existing playable hero.

## Raw GLB audit

The audit reads each source GLB directly through Godot's `GLTFDocument`. It deliberately does not depend on `.godot/imported/*.scn` cache files, because those may be missing when an Android editor import has failed or not completed.

Run from the project root:

```sh
mkdir -p "$HOME/nallur-logs"
godot --headless --path . --script res://tools/audit_male_adult_04_pack.gd 2>&1 | tee "$HOME/nallur-logs/male04-audit.log"
```

The report includes per-file GLB parse status, generated skeleton bone counts, animation-player libraries, clip lengths, track counts, and sample track paths. A non-zero exit status means one or more files failed to parse or generate.

## Integration safety gate

The active `scenes/player.tscn` remains unchanged and continues to use `assets/models/hero.glb`. Do not replace it until all of these are verified:

1. The downloaded pack contains the expected model, animation files, and MIT licence.
2. Every source GLB parses successfully.
3. The model skeleton and each separate animation's track paths/bone names are inspected for compatibility; matching filenames alone are not proof.
4. Idle, walk, run, jump, stop/turn and transitions are tested on the same skeleton with no twisting, foot sliding, root drift, or incorrect facing.
5. Android runtime confirms scale, materials, camera framing, performance, and collision alignment.

A successful raw GLB audit is not a visual or runtime animation test. The original VRM, current hero, player controller, camera, and Mixamo bridge are intentionally preserved until that gate passes.
