# Development Plan & Stage Status

## Completed Foundation (Stages 1–6)

### Stage 1 — Project Audit
- Audited scenes, `gl_compatibility` renderer settings, WASD/`E` input mappings, procedural PCM audio, and Room 404 3D geometry.

### Stage 2 — Cinematic Main Menu & Offline Single-Player
- Implemented `scripts/main_menu.gd` with dark horror typography, subtle crimson warning accents, conditional `Continue`, and `Multiplayer -> Host Game / Join Game / Back`.
- Isolated single-player and multiplayer execution via `scripts/game_manager.gd` and `scripts/save_manager.gd`.
- Added dynamic story objectives and unpredictable ambient horror events to `scripts/psychological_director.gd`.

### Stage 3 — Local Wi-Fi Networking (`ENetMultiplayerPeer`)
- Built serverless LAN hosting and manual IPv4:Port joining in `scripts/network_manager.gd` for 2–5 players, with connection state tracking, timeouts, and optional UDP broadcast LAN discovery.

### Stage 4 — Lobby & 3D Player Synchronization
- Implemented `scripts/lobby_manager.gd` (ready states, room code checks, 5 spawn points, disconnect handling) and `scripts/multiplayer_player.gd` (host-validated movement, head-pitch gaze, and walking/interaction animation sync).

### Stage 5 — Hidden Roles & Psychological Deception Round
- Implemented `scripts/role_manager.gd` (*Observer, Witness, Manipulator, Protector, Unknown*) with private `@rpc_id` delivery and asymmetric/falsified prop clues.
- Implemented `scripts/voting_manager.gd` (`INVESTIGATION -> DISCUSSION -> VOTING -> OUTCOME`) with formal accusations, Protector vote shielding, and post-vote role reveal.

### Stage 6 — Verification & Optimization
- Verified offline single-player, save/continue, mode isolation, invalid-connection guards, and two-process ENet host/client synchronization, private roles, voting, and disconnect resilience.

---

## Next Pre-Launch Expansion Roadmap
1. **Additional Rooms & Multi-Round Campaigns**: Expand beyond Room 404 into adjoining corridor wings while keeping draw calls and texture budgets small for 8 GB RAM / integrated GPU systems.
2. **Extended Role Abilities**: Register new role archetypes via `RoleManager.register_custom_role()` with active cooldown abilities.
3. **Voice Proximity & Custom Keybinds**: Add optional push-to-talk local voice and input remapping UI in `SettingsPanel`.
