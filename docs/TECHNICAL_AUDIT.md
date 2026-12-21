# Technical Audit — ECHOES OF THE UNSEEN

## 1. Audit Scope & Methodology

Every `.gd` script, `.tscn` scene, `.tres` event resource, shader, input mapping, autoload, RPC endpoint, and test script was inspected statically and validated dynamically under **Godot 4.3-stable (`--headless`)** on macOS.

## 2. Key Findings & Disposition

| Severity | Count Identified | Fixed | Remaining / Documented |
|---|---|---|---|
| Critical | 4 (`C1–C4`) | **4** | 0 |
| High | 8 (`H1–H8`) | **8** | 0 |
| Medium | 13 (`M1–M13`) | **12** | 1 (`M8`: 9 `.tres` + 37 catalog dicts kept intentionally to preserve Android export compatibility) |
| Low | 7 (`L1–L7`) | **6** | 1 (`L5`: full APK/EXE export requires Godot export templates + Android keystore) |

## 3. Summary of Architectural & Security Improvements

- **Eliminated single-player loop soft-lock (`C1`)**: Loop increment and save commit now occur before the 1.85s door transition animation, and legacy interrupted saves are automatically repaired on load.
- **Closed deception information leak (`C2`)**: Manipulator tampering queues delayed, unattributed room anomalies (`2.5–6.0s`) mixed with periodic decoy ambient anomalies, removing the synchronous `actor_name + anomaly` tell.
- **Scoped all host RPCs (`C3`, `H7`)**: Introduced `NetBroadcast.to_registered()` and `NetBroadcast.to_scene_ready()`, a 10s registration timeout for silent ENet peers, and a protocol version check (`PROTOCOL_VERSION = 2`).
- **Fixed ghost servers (`C4`)**: Leaving the lobby via `Back` now unconditionally tears down any active host server or client connection.
- **Hardened server validation (`H1`, `H2`, `M1`, `M2`)**: Added `is_finite()` checks and per-interval speed caps on client transforms, sliding-window `RateLimiter` on interactions/chat/accusations/ready toggles, phase-checked Protector shields, self-vote rejection, and server-acknowledged ballot locking.
- **Hardened offline persistence (`H3`, `M5`, `H6`)**: Implemented schema sanitization, atomic temp-file + `.bak` writes, corrupt-save quarantine (`savegame.corrupt.json`), New Game overwrite confirmation, and real `SceneTree.paused` pausing in single-player.
- **Eliminated dead/misleading code**: Archived legacy Node.js WebSocket server to `archive/websocket_server_legacy/`, removed unused `remote_avatar.gd` and outdated `privacy_modal.gd`, and removed unused `transform_updated` signal from `player.gd`.
