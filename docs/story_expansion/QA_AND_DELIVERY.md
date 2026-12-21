# QA and delivery checklist
A completed ZIP is not a compiled game. A generated APK is not proof of successful play. Use executed tests and evidence, and document blockers.

## Automated checks
- Godot import and script parsing; missing resources, unconnected signals and invalid scene paths.
- Manifest schema, unique IDs, valid prerequisites and references, all chapter exit flags reachable.
- Puzzle test fixtures for every seeded variation: valid answer passes, wrong answer gets recoverable hint, no impossible variant.
- Director eligibility, deterministic same seed/state, budget, cooldown, exclusions; no required clue removal.
- Ending resolver: all seven endings reachable through intended choices; hidden ending only after C1–C3; no random forced ending.
- Save round trips, corrupt data, older schema, missing checkpoint, resume at atomic state.
- Multiplayer authority, malformed payload, unauthorized votes, invalid interaction, repeated request, all role distributions, private recipient payloads.
- Disconnect during every stage, tie vote, timeouts, host exit and clean rejoin in lobby.

## Manual acceptance
- Finish all 12 chapters on Windows and Android; verify puzzle journal, subtitles, camera, touch interaction, no deadlocked progress, save/load.
- Run multiple seeds through multiplayer (2/3/4/5). Test host on Windows and Android, Android-to-Android, Android-to-Windows, Windows-to-Android. Verify same Wi-Fi, role privacy, synchronized public objects, distinct private views, valid evidence, vote tie handling, debrief and return to lobby.
- Test wrong IP, incorrect port, mismatched versions, Wi-Fi interruption, app background/resume, firewall blocks, host closes app.
- Touch: simultaneous look/move/interact, pause, safe areas, screen sizes, readable clue board.
- Device performance: record model, Android version, graphics preset, actual FPS and frame drops during play, memory and heat observations. Target stable 30 FPS, adjust based on measured limitations.
- Accessibility: no mandatory audio-only or color-only puzzle; subtitles and reduced flicker available.
- Record each result as PASS/FAIL/NOT RUN with command/device, evidence and known issues; no fabricated pass.

## Release candidate
Use existing Godot version's matching export templates and compatible Android SDK/JDK. Work with installed tooling; verify current official instructions when needed. Export actual signed Android APK (not AAB for private installation), ARM64, unique application ID, consistent version metadata; optional ARMv7 only if supported/needed. Secure a release keystore and preserve it for updates; never commit secrets or invent credentials. If signing is blocked ask owner; a debug APK must be labeled development only.
Deliver builds/android/ECHOES_OF_THE_UNSEEN.apk, Windows build and installer instructions. Check APK exists, exact size, checksum, signing verification, version, package ID and actual installation status. Share only APK and installation guide with friends, not private keys or spoiler documents. Friends can download from Slack or an approved direct-download link. Allow installation from the trusted download source if Android prompts, then revoke that permission if no longer needed. For LAN play use same Wi-Fi and host's local IPv4/port.
Document architecture, audit changes, tests, known limitations and asset licenses. Never promise bug-free or complete until supported by actual results.
