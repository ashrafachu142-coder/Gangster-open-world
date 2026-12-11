# Male Adult 04 — animated GLB pack integration

## Animated pack source

- Page: https://models.codelove.in/models/male-adult-04/
- The listing describes a separate **Complete pack ZIP** containing the Male Adult 04 GLB, 10 animation clips, and an MIT licence.
- The listing specifies an 80-bone Biped skeleton, 8,684 triangles, 5,448 vertices, five 1024 px textures, and 1.87 m height.
- The VRM already staged at `assets/models/hero/male_adult_04.vrm` is a separate file/version. Do not assume its skeleton or animations are identical to this GLB pack.

## Safe staging

Download the **Complete pack (.zip)** from the source page to Android storage. Then run:

```sh
bash tools/install_male_adult_04_animated_pack.sh "/storage/emulated/0/Download/<complete-pack-name>.zip"
```

The installer validates archive paths, requires at least one GLB and a licence, and copies the extracted pack without overwriting an existing destination.

Target:
`assets/models/candidates/male_adult_04_animated_pack/`

## Audit

After Godot has imported the files, run:

```sh
godot --headless --path . --script res://tools/audit_male_adult_04_pack.gd
```

This reports GLB files, skeleton bone counts, AnimationPlayer libraries, and clip names.

## Integration safety gate

The active `scenes/player.tscn` remains unchanged and continues to use `assets/models/hero.glb`. Do not replace it until all of these are verified:

1. The downloaded pack contains the expected model, animation files, and MIT licence.
2. Godot imports every required file without errors.
3. The character's own embedded clips are identified and/or each separate animation clip is confirmed compatible with its skeleton.
4. Idle, walk, run, jump, stop/turn and transitions are tested on the same skeleton with no twisting, foot sliding, root drift, or incorrect facing.
5. Android runtime confirms scale, materials, camera framing, performance, and collision alignment.

A headless metadata audit is not a visual or runtime animation test. The original VRM, current hero, player controller, camera, and Mixamo bridge are intentionally preserved until that gate passes.
