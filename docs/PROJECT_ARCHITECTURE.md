# Project Architecture — ECHOES OF THE UNSEEN

## 1. Directory Structure

```text
echos/
├── project.godot                     # Godot 4.3 GL Compatibility config, inputs, autoloads
├── export_presets.cfg                # Android, macOS, Windows Desktop export presets
├── launch_game.sh / launch_game.bat  # macOS & Windows launchers (supports --two-players)
├── assets/
│   ├── icons/icon.svg
│   └── shaders/mirror_surface.gdshader
├── resources/
│   └── events/*.tres                 # Data-driven single-player DirectorEvent resources
├── scenes/
│   ├── main_menu.tscn                # Entry scene -> scripts/ui/main_menu.gd
│   ├── main.tscn                     # Unified Room 404 scene -> scripts/main.gd
│   ├── player.tscn                   # Offline single-player CharacterBody3D
│   └── multiplayer_player.tscn       # Synchronized multiplayer CharacterBody3D
├── scripts/
│   ├── main.gd                       # Thin scene coordinator (~150 LOC)
│   ├── core/
│   │   ├── settings_manager.gd       # Typed, range-clamped settings & mobile/desktop profiles
│   │   ├── save_manager.gd           # Atomic, validated offline single-player save persistence
│   │   ├── audio_engine.gd           # Procedural 16-bit PCM horror audio synthesizer
│   │   ├── game_manager.gd           # Top-level mode isolation & scene transitions
│   │   └── rate_limiter.gd           # Reusable sliding-window per-peer rate limiter
│   ├── network/
│   │   ├── network_manager.gd        # ENetMultiplayerPeer transport, IPv4 ranking, LAN UDP discovery
│   │   ├── lobby_manager.gd          # Server-authoritative roster, ready states, scene-ready handshake
│   │   └── net_broadcast.gd          # Registered-only and scene-ready-only RPC fan-out helpers
│   ├── match/
│   │   ├── role_manager.gd           # 5 hidden deception roles, private RPC clues, Protector shield
│   │   ├── voting_manager.gd         # Investigation -> Discussion -> Voting -> Outcome state machine
│   │   └── multiplayer_session.gd    # In-scene multiplayer spawning, validated prop RPCs & delayed anomalies
│   ├── singleplayer/
│   │   ├── director_event.gd         # DirectorEvent Resource schema
│   │   ├── event_catalog.gd          # .tres + supplemental event catalog with fallback guarantees
│   │   ├── psychological_director.gd # Deterministic seeded narrative Director & ambient events
│   │   └── singleplayer_session.gd   # Pausable offline session controller
│   ├── player/
│   │   ├── player.gd                 # Offline FPS controller (pausable)
│   │   └── multiplayer_player.gd     # Networked FPS + remote 3D silhouette with speed/NaN guards
│   ├── world/
│   │   ├── room_builder.gd           # Room 404 geometry & shared static material cache
│   │   └── room_controller.gd        # Pausable world effects (door, phone, clock, mirror, lights)
│   └── ui/
│       ├── ui_theme.gd               # Dark obsidian / white typography / crimson accent styles
│       ├── main_menu.gd              # Main menu, overwrite confirmation, Host/Join submenu
│       ├── game_hud.gd               # Always-processed HUD, subtitle priority, pause/ending overlays
│       ├── multiplayer_lobby.gd      # Host/Join Wi-Fi panel with clean teardown on Back
│       ├── multiplayer_hud.gd        # Private role card, clues, accusations, voting, role reveal
│       ├── settings_panel.gd         # Tabbed controls/graphics/audio/accessibility modal
│       └── touch_controls.gd         # Multi-touch mobile joystick & look surface
├── tests/                            # Offline regression suite & 2-process ENet E2E suite
├── docs/                             # Engineering audit, architecture, networking, QA & perf docs
└── archive/websocket_server_legacy/  # Archived superseded Node.js server (ignored by Godot)
```

## 2. Autoload Load Order & Responsibilities

1. `SettingsManager` — Reads/clamps `user://settings.cfg`, manages audio bus volumes, FPS cap, and resolution scale.
2. `SaveManager` — Atomic offline single-player save/backup/quarantine (`user://savegame.json`). Strictly no-ops when `GameManager.current_mode == Mode.MULTIPLAYER`.
3. `AudioEngine` — Generates 17 cached 16-bit PCM WAV assets at startup (~52 ms) and tears down streams cleanly in `_exit_tree()`.
4. `GameManager` — Owns `Mode.NONE | SINGLE_PLAYER | MULTIPLAYER`, enforces invalid-connection entry guards, and unpauses the tree on scene changes.
5. `NetworkManager` — Transport-only ENet server/client lifecycle, protocol version check, and optional UDP LAN broadcast discovery.
6. `LobbyManager` — Server-authoritative player registration, 10s registration timeout, ready states, spawn indexing, and scene-ready handshake.
7. `RoleManager` — Server-authoritative hidden roles (*Observer, Witness, Manipulator, Protector, Unknown*), private `@rpc_id` clues, and Protector shields.
8. `VotingManager` — Authoritative round timer, rate-limited discussion/accusations, server-acknowledged ballots, and outcome reveal.

## 3. Mode Isolation

- `scenes/main.tscn` (`scripts/main.gd`) instantiates `RoomController` + `GameHud`, and attaches **either** `SinglePlayerSession` (pausable, offline) **or** `MultiplayerSession` (live, networked).
- Neither session imports or depends on the other. Single-player never calls `NetworkManager` or `LobbyManager`; multiplayer never reads or writes `SaveManager` campaign runs.
