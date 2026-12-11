# Nallur Syndicate — Gameplay Quality Standards

This is the project-wide acceptance checklist for every hero, NPC, vehicle, environment asset, animation, and gameplay feature.

## 1. Shared 3D coordinate and scale contract

- Units: meters; +Y is up; the gameplay forward direction is -Z.
- Grounded character and vehicle origins must be documented and predictable.
- Apply transforms before export where possible. No hidden non-uniform scale or unexplained 90°/180° correction in gameplay scripts.
- Every imported model must record source URL, license, author, source format, Godot import settings, scale factor, forward axis, up axis, and any conversion performed.
- Measure the imported scene bounds before fitting collisions or placing attachment points.
- Do not infer model dimensions from file size or thumbnail appearance.

## 2. Main hero — visual acceptance

Review the actual active hero in the real gameplay camera, not only a model viewer.

### Face and head
- Eyes are aligned, visible, and naturally shaded; no blank/dead stare or mismatched eye direction.
- Face topology and expression look human at gameplay distance.
- Hair does not cover the eyes or float away from the scalp.
- Head, neck, ears, jaw, and shoulders connect without gaps or deformation.

### Body and outfit
- Adult human proportions; believable shoulder, torso, arm, hand, leg, and foot scale.
- Outfit fits the body and matches the Nallur contemporary Indian open-world setting.
- Avoid oversized costume pieces, noisy patterns, excessive tactical accessories, and random clipping.
- Fabric/material response must be plausible; avoid plastic-looking skin or glossy cloth unless intentional.
- Check the front, side, and back. Check idle, walk, run, jump, turning, and vehicle entry/exit.
- Outfit must not clip through the body or cause animation deformation.

### Animation
- Required clips: idle, start-walk, walk, run, jump. Add landing and turn/stop clips when available.
- Validate track paths against the active hero skeleton.
- Verify blend transitions, foot contact, root motion policy, floor contact, and no twisting or stretched limbs.
- Check the same clips at actual gameplay speed and camera distance.
- Passing a track-count test does not prove the motion looks natural.

## 3. Vehicle — geometry and physics acceptance

For every car, motorcycle, and rickshaw, create a measured vehicle setup record.

Required measurements:
- Overall length, width, height, and ground clearance.
- Model forward/up axes and ground-origin location.
- Chassis center of mass.
- Each wheel center in chassis-local coordinates.
- Wheel radius and width.
- Front/rear axle locations and track width.
- Steering pivot and wheel spin axis.
- Chassis collision dimensions and offset.

Required checks:
1. Visual model is centered and rests at the correct ground height.
2. Collision shape matches the chassis and does not scrape or float.
3. Suspension rays start above wheel centers and reach the ground through the full travel range.
4. Suspension force application points correspond to wheel contact geometry.
5. Wheels visually follow steering and spin without drifting away from arches.
6. Vehicle accelerates forward in the direction the hood faces.
7. Reverse, braking, steering, turning circle, suspension response, and collision are tested.
8. Player entry/exit positions and camera framing are safe.
9. Test on flat ground and uneven ground; inspect at rest and while moving.

Do not use one sedan's dimensions for a different vehicle type. A generic chassis box is acceptable only as a temporary diagnostic, never as the final fitted collision.

## 4. Imported vehicle measurement record

See [`VEHICLE_MODEL_AUDIT.md`](VEHICLE_MODEL_AUDIT.md) for measured GLB forward axes, wheel centers, tire radii, and the sedan body collision fit. Treat those as source-geometry measurements; Android handling and visual alignment still require in-game testing.

## 4. Environment and prop acceptance

- Buildings, doors, stairs, sidewalks, road lanes, fences, and props use consistent scale.
- No visible seams, z-fighting, floating props, buried assets, or collision shapes blocking roads.
- Doorways, stairs, sidewalks, and vehicle clearances must be traversable.
- Verify day/night lighting and weather on the Android renderer.
- Keep a consistent art direction across the Indian-town environment.

## 5. Android performance acceptance

- Keep texture sizes and material counts appropriate for mobile.
- Use LODs for large environments and vehicles; use instancing for repeated props.
- Avoid expensive real-time shadows on every small object.
- Use simple collision meshes and limit active rigid bodies and dynamic lights.
- Measure frame rate, frame pacing, memory, loading time, and thermal behavior on the target phone.
- A desktop/headless result is not an Android performance result.

## 6. Evidence and release gate

A change is accepted only with the relevant evidence:
- Import/parse test for changed resources.
- Runtime test for changed scene/script behavior.
- Before/after screenshots or video for visual changes.
- Device, Android version, game commit, and build identifier for phone tests.
- Logs and exact CI result.
- License/attribution record for new assets.

## 7. Current known audit items

- Main hero: the active scene references `assets/models/candidates/realistic-man-test.glb`. Its retarget library and runtime idle playback passed headless tests, but its outfit, face, silhouette, and animation quality have not been visually approved from an in-game capture.
- Sedan: `scripts/vehicle.gd` currently hardcodes chassis dimensions, suspension points, wheel lookup names, and a 180-degree visual rotation. The actual imported GLB hierarchy and wheel centers have not yet been measured against those assumptions. Treat vehicle alignment and handling as unverified.
- Do not mark either item visually fixed until real gameplay evidence is reviewed.
