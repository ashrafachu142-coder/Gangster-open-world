# Nallur Syndicate testing

## Automated checks

The GitHub Actions workflow **Nallur Syndicate gameplay checks** runs on pushes to `main`, pull requests into `main`, and manual dispatch.

It currently checks:

1. Godot 4.7.2 can import the project in headless mode.
2. The five retargeted hero clips contain valid skeletal tracks.
3. The active player scene loads and the animation bridge plays idle, walk, run, and jump.
4. Test logs are uploaded as a GitHub Actions artifact for 14 days.

A passing headless run verifies these automated checks only. It does not certify visual animation quality, touch controls, device compatibility, or frame rate.

## Human gameplay review

Players can submit feedback using **Issues → New issue → Gameplay feedback / bug report**.

Please include:
- Device model and Android version.
- Game commit or APK build.
- Steps to reproduce the issue.
- Expected and actual results.
- Screenshot, short video, or log when available.

For Android release candidates, test on a real device and report startup, touch controls, camera, player movement, all animations, vehicle handling, loading, heat, and frame-rate stability.

## Current testing boundary

The automated workflow does not yet run a graphical Android emulator or measure real-device FPS. Those require device/emulator testing and should not be reported as passed by the headless workflow.
