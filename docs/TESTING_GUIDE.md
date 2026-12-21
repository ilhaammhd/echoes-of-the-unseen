# Testing Guide — ECHOES OF THE UNSEEN

## 1. Automated Verification Suites

### Offline Unit, Regression & Architecture Suite (32 Assertions)
Runs completely offline with zero network dependency:

- **macOS / Linux**:
  ```bash
  ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_scene.tscn
  ```
- **Windows (Command Prompt / PowerShell)**:
  ```bat
  tests\run_tests.bat
  ```
- **Covers**: `SettingsManager` defaults & clamping (`H4`, `H5`), `RateLimiter` (`H2`), `MainMenu` conditional `Continue` & `New Game` overwrite confirmation (`M5`), offline single-player boot & branching interactions, `GameHud` story subtitle priority (`M6`), real `SceneTree.paused` pause (`H6`), Director determinism / cooldowns / fallbacks (`M7`) / all 3 endings, loop-commit & legacy transition repair (`C1`), atomic `.bak` corrupt save recovery & schema sanitization (`H3`), multiplayer-to-single-player save isolation, invalid network guards (`Test #12`), 17 PCM audio streams, and 5 hidden roles.

### Two-Process Live ENet UDP Multiplayer E2E Suite (18 Assertions)
Spawns two independent Godot 4.3 processes communicating over real ENet UDP (`127.0.0.1:17779`):

- **macOS / Linux**:
  ```bash
  ./tests/run_enet_e2e.sh
  ```
- **Covers**: Host server creation (`Test #4`), client join & room code check (`Test #5`), ready toggle & match launch (`Test #8`), scene-ready handshake (`H7`), 3D `MultiplayerPlayer` spawning on both peers (`Test #6`), private role delivery with empty `_server_roles` on client (`Test #9`), 3D movement sync & NaN spoof rejection (`Test #7`, `H1`), private server-authoritative clues, Door -> Discussion -> Accusation -> Voting, self-vote rejection without premature client ballot lock (`M1`, `M2`), authoritative outcome & role reveal (`Test #10`), and clean mid-session disconnect (`Test #11`).

---

## 2. Manual Testing Procedures (Items Not Executable in Headless CI)

### A. Two-Computer Windows Wi-Fi Test & Firewall Check
1. Connect **PC A (Host)** and **PC B (Client)** to the same Wi-Fi network (Private network profile).
2. On **PC A**, launch `launch_game.bat`, go to **Multiplayer -> Host Game**, note the displayed **Host Local IPv4** and **Port (`7777`)**, and click **Start Local Wi-Fi Server**. Accept the Windows Defender Firewall prompt for Private Networks.
3. On **PC B**, launch `launch_game.bat`, go to **Multiplayer -> Join Game**:
   - Check whether **PC A** appears automatically under **Detected Wi-Fi Sessions** (verifies UDP port `7778` broadcast across your router).
   - If the router blocks broadcast, type **PC A**'s IPv4 and port `7777` manually and click **Connect to Host**.
4. Click **Mark Ready** on **PC B**, then **Start Match** on **PC A**.
5. Walk around Room 404 with WASD and look up/down with Mouse on both PCs; verify smooth 3D body & head-pitch gaze synchronization without stutter.
6. Press `Tab` on both PCs, verify private roles are different and hidden, complete a Discussion + Accusation + Voting round, and test closing **PC B** mid-round (host stays stable) and closing **PC A** mid-round (**PC B** returns cleanly to Main Menu with a disconnect notice).

### B. Windowed Compatibility Renderer Visual Check
1. Open the project in Godot 4.3 on Windows (`GL Compatibility` renderer) and press **F5**.
2. Verify the tarnished mirror parallax/distortion shader renders cleanly on integrated graphics at steady 60 FPS (`Settings -> Mobile & Graphics -> Show FPS Overlay`).
3. Toggle `Flash-Safe Lighting`, `High-Contrast UI`, and `Reduce Motion` and confirm immediate visual updates.

### C. Full Executable / Android APK Export
1. In Godot 4.3: **Editor -> Manage Export Templates -> Download and Install** for `4.3.stable`.
2. For Windows: **Project -> Export -> Windows Desktop -> Export Project** to `builds/windows/EchoesOfTheUnseen.exe`.
3. For Android: configure Android SDK & debug/release keystore in **Editor Settings -> Export -> Android**, then export `builds/android/EchoesOfTheUnseen.apk`.
