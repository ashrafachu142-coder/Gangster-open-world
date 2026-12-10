# Third-party movement reference

The Nallur Syndicate third-person movement implementation is adapted for this project's existing CharacterBody3D, camera rig, mobile joystick, vehicle system, and hero scene. Its movement design reference is:

- [Jeh3no/Godot-Third-Person-Controller](https://github.com/Jeh3no/Godot-Third-Person-Controller)
- Licence: MIT
- Compatibility stated by the upstream project: Godot 4.4–4.7.

The project does not include the upstream demo character or replace the Nallur hero. The integration keeps the existing player scene and game-specific controls, adding buffered jumping and coyote-time support alongside camera-relative movement, acceleration/deceleration, sprinting, and air control.

The five Mixamo FBX files already in this project (Idle, Start Walking, Walking, Running, Jumping) are loaded by the project's runtime Mixamo bridge and retargeted to the active hero skeleton.
