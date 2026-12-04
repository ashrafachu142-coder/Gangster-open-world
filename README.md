# Nallur Syndicate — Godot Project

This repository is the permanent source of truth for the Nallur Syndicate open-world game.

## Project status

- Engine: Godot 4.x
- Target workflow: Android phone development with Git-based source syncing
- Game direction: realistic, third-person open-world gangster game set in Nallur
- Keep existing gameplay, characters, vehicles, missions, and controls intact unless a change explicitly requests otherwise.

> Project source and assets are being brought into this repository. Do not treat this README-only starter state as a complete playable project.

## Phone sync workflow

1. Clone this repository into a folder accessible to Godot on the Android device.
2. Open the cloned folder using Godot Android.
3. Before opening the project after a remote update, use the Git client on the phone to pull the latest `main` branch.
4. Let Godot reimport changed assets, then run the project.

Remote commits do not instantly modify a project already open in Godot. A pull on the phone is required; background auto-pull is a separate device-side setup.
