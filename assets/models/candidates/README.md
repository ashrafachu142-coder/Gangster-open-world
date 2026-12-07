# Male Adult 04 — Godot candidate

- Source: https://models.codelove.in/models/male-adult-04/
- Format: glTF 2.0 binary (.glb)
- Source model: 8,684 triangles, 5,448 vertices, 80-bone Biped skeleton, 3 materials, 5 textures.
- Source licence: MIT (the source GLB embeds the licence metadata).
- Runtime file: `male-adult-04-godot.glb`

## Compatibility conversion

The source download uses `EXT_meshopt_compression`, `KHR_mesh_quantization`, and `EXT_texture_webp`. The runtime candidate was converted for the Godot 4.5 importer by decoding Meshopt, dequantizing vertex attributes, and converting embedded WebP textures to PNG. Geometry and rig structure are retained.

The source model does not contain animation clips. Its matching male Biped clips are separate downloads. The player script currently supplies a procedural Biped idle/walk/run/jump fallback; imported clips can be added later.

The previous `assets/models/hero.glb` is retained as a backup.
