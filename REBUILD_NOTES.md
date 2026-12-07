# Rebuild notes — 2026-12-04

## Baseline inspection

The supplied archive is a Godot 4.5 project. Its main scene is `scenes/main.tscn`; city generation is in `scripts/city_builder.gd`; lighting/weather/quality are in `scripts/environment_controller.gd`; player, vehicle, camera, HUD, minimap, contracts, audio, and Pillowfort integrations already exist.

## Changes in this pass

1. Street-facing building facades now include concrete vertical pilasters and small cap details to break up uninterrupted flat wall edges.
2. Shopfront awnings now have slim support posts to make the storefronts read more like built structures.
3. Balcony rails now have individual balusters, retaining the existing balcony footprint and adding depth to the silhouette.
4. The distant skyline now includes a low continuous perimeter of urban masses behind the taller skyline elements.
5. Added phone-oriented import/run/export instructions and an explicit scope/verification note.

## Preserved

- Godot 4.5 project structure and main scene.
- Existing hero, NPC, sedan, motorcycle, auto-rickshaw and environmental GLB assets.
- Existing player, vehicle, camera, mission/contract, HUD, minimap, audio, save, and Pillowfort scripts.
- Existing mobile Compatibility renderer.

## Not yet completed / not verified

- No Godot executable was available in the build environment, so the project could not be imported, parsed, launched, profiled, or exported here.
- The current city architecture is still generated from primitive meshes. This is not equivalent to authored photorealistic AAA building assets.
- No new third-party assets were downloaded or added; therefore no new asset-license claims are made.
- Android device performance, collision, driving, and UI behavior must be tested in Godot on the target phone.
