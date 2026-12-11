# Imported Vehicle Geometry Audit

Source: the three committed GLB files under `assets/models/`. Values below are read from each GLB node hierarchy and node transforms, in meters. All three roots are authored with the front facing **-Z** and up **+Y**; the gameplay controller also drives toward **-Z**. Do not add a 180-degree runtime rotation.

## Sedan — `car_sedan.glb`

- Front wheel centers: (-0.88, 0.33, -1.32), (0.88, 0.33, -1.32).
- Rear wheel centers: (-0.88, 0.33, 1.30), (0.88, 0.33, 1.30).
- Tire radius from mesh bounds: approximately 0.33 m.
- Chassis-lower bounds from its mesh and node transform: X ±0.88, Y 0.21–0.79, Z approximately ±2.075.
- Body/cabin top reaches approximately Y 1.35 m.
- The sedan collision box is fitted to the main body: 1.76 × 1.14 × 4.15 m, centered at Y 0.78. It intentionally excludes mirrors and wheels.

## Motorcycle — `motorcycle.glb`

- Front wheel center (resolved through SteerPivot): (0, 0.31, -0.72).
- Rear wheel center: (0, 0.31, 0.68).
- Tire radius from mesh bounds: approximately 0.31 m.
- Front steering pivot is the `SteerPivot` node; the imported front wheel is nested below it.

## Auto-rickshaw — `auto_rickshaw.glb`

- Front wheel center: (0, 0.24, -0.92).
- Rear wheel centers: (-0.64, 0.24, 0.78), (0.64, 0.24, 0.78).
- Tire radius from mesh bounds: approximately 0.24 m.
- The front wheel and two rear wheel pivots are named `WheelFL`, `WheelRL`, and `WheelRR`.

## Controller alignment changes

- Removed the unconditional 180-degree visual rotation because all three GLBs already face -Z.
- Raycast origins are placed 0.15 m above measured wheel centers; suspension force offsets use the measured wheel-center coordinates.
- Updated wheel points and tire radii to the imported geometry.
- Fitted the sedan collision box to the measured main chassis bounds.

## Verification still required

These are source-geometry measurements, not proof of final gameplay handling. Run the Godot headless import/runtime checks, then test each vehicle in the Android game: resting height, wheel contact, forward/reverse, steering, braking, bumps, collisions, entry/exit, and camera framing. Do not mark physics visually approved until a real-device gameplay capture is reviewed.
