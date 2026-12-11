# Nallur Syndicate — Godot Project

This repository contains the Godot project source for the Nallur Syndicate open-world game.

## Project direction

- Engine: Godot 4.7.x
- Target platform: Android
- Development workflow: Android phone, Termux, GitHub, and Godot
- Game direction: realistic third-person open-world game set in Nallur.
- Preserve existing gameplay, characters, vehicles, missions, and controls unless a change explicitly requests otherwise.

## Development rules and asset quality

- [Contributor/AI development rules](AGENTS.md)
- [Gameplay quality standards](docs/GAMEPLAY_QUALITY_STANDARDS.md)

All characters, vehicles, environments, animations, and gameplay changes must meet these standards before approval.

## Testing and player reviews

- [Testing guide](TESTING.md)
- [Automated gameplay checks](.github/workflows/gameplay-checks.yml)
- Submit real-player feedback through **Issues → New issue → Gameplay feedback / bug report**.

GitHub Actions checks project import, hero retarget tracks, and runtime playback of the hero's idle, walk, run, and jump clips. A passing headless check is not a substitute for visual testing or real Android device performance testing.

## Android phone sync

1. Pull the latest `main` branch in Termux.
2. Let Godot reimport changed assets.
3. Run the game on the Android device.
4. Submit gameplay issues with the commit/build, device, reproduction steps, and evidence.

Remote commits do not instantly update a local copy. Pull the latest changes before testing.
