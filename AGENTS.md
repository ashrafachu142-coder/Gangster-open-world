# Nallur Syndicate — Game Development Rules

These rules apply to every contributor, coding agent, asset import, scene, script, and gameplay change in this repository. Read this file and `docs/GAMEPLAY_QUALITY_STANDARDS.md` before changing game assets or physics.

## Non-negotiable workflow

- Target Android first. Prefer changes that work in Godot 4.7.x and on mid-range Android hardware.
- Preserve existing scenes, missions, controls, player progress, and assets unless a change explicitly authorizes replacement.
- Never replace a production asset with a primitive, placeholder, or procedural substitute without approval.
- Do not delete old assets until the replacement has passed import, scene, runtime, and visual checks.
- Do not claim a visual, animation, physics, APK, or performance fix based only on successful parsing or headless loading.
- Use small, reviewable commits. Run the relevant tests and report exact pass/fail results.
- Keep asset source, license, attribution, import settings, scale, forward axis, and intended scene documented.

## Character and animation rules

- The playable hero must read as a believable adult human at the actual third-person gameplay camera distance.
- Face, eyes, hair, skin, body proportions, hands, feet, clothing, and accessories must be inspected in neutral pose and in motion.
- Clothing must fit the body, follow believable folds, avoid body clipping, and not hide the face or distort the silhouette.
- Avoid horror/uncanny styling, exaggerated anatomy, dead-looking eyes, broken facial features, floating hair, and excessive accessories.
- Keep a consistent skeleton, rest pose, bone map, scale, and animation root. Do not apply raw animation rotations to an unrelated skeleton.
- Validate idle, start-walk, walk, run, jump, landing, turning, and stop transitions in-game. Check foot sliding, floor penetration, limb twisting, head/neck alignment, and root drift.
- Preserve the approved hero identity when changing outfit, materials, or animation.

## Vehicle and physics rules

- Never guess vehicle orientation, scale, wheelbase, track width, wheel radius, suspension locations, or collision dimensions from a generic template.
- Inspect each imported vehicle hierarchy and bounding box. Record its forward axis, up axis, ground origin, wheel centers, wheel pivots, and body dimensions.
- Normalize the model to Godot world convention (+Y up, -Z forward) in the asset wrapper/import pipeline. Do not add unexplained per-vehicle 180-degree rotations in gameplay code.
- Derive suspension ray origins and force application points from the measured wheel centers and chassis geometry.
- Wheel meshes, steering pivots, spin pivots, suspension points, and collision must be aligned to the same measured wheel centers.
- Use a chassis collision shape fitted to the body, not an arbitrary box that intersects the road or floats above it.
- Verify each vehicle separately: spawn, settle on flat ground, suspension travel, wheel contact, forward/reverse direction, steering, braking, acceleration, collision response, entry/exit, and camera framing.
- Do not tune engine or suspension numbers to hide a wrong model transform or incorrect wheel layout.
- Never claim vehicle physics is fixed until tested in a running game and on Android.

## World, props, and camera rules

- Buildings, roads, sidewalks, doors, props, and vehicles must share one meter-based scale and consistent ground plane.
- No floating, buried, overlapping, road-blocking, or unexpectedly rotated assets.
- Use collision only where needed; visual meshes must not create invisible gameplay blockers.
- Test the close third-person camera for wall clipping, head framing, motion, and occlusion.
- Lighting, fog, rain, reflections, and post-processing must have Android-safe quality settings.

## Mobile performance and delivery

- Prefer LODs, sensible texture sizes, compressed textures, instancing, occlusion, and simple collision meshes.
- Avoid unnecessary real-time shadows, expensive transparent layers, and excessive physics bodies.
- Test a real Android build for startup, input, thermal stability, memory pressure, frame pacing, and long-session behavior.
- Headless CI validates code and data only; it does not certify visual quality, controls, FPS, or device compatibility.
- Attach reproducible evidence to fixes: before/after screenshots or video, device/build details, test logs, and commit SHA.
