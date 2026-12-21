# Networking Architecture — ECHOES OF THE UNSEEN

## 1. Transport Layer (`ENetMultiplayerPeer`)

- **Model**: Host-authoritative client-server over local Wi-Fi UDP using Godot 4's built-in `ENetMultiplayerPeer`. No cloud backend, external server, or internet connection is required.
- **Capacity**: 2–5 total players (`peer.create_server(port, max_players - 1)` where the Host plays as `peer_id = 1`).
- **Protocol Versioning**: `NetworkManager.PROTOCOL_VERSION = 2`. Clients submit their protocol version during registration; mismatched builds receive a clear error message and are disconnected cleanly.
- **LAN Discovery (Optional)**: Host broadcasts a small JSON beacon (`ECHOES_LAN_V2`, protocol, room code, host name, port, player count) every 1.5s to `255.255.255.255:7778`. Manual IPv4 + Port entry remains primary and works even when routers block UDP broadcast or a second instance on the same PC occupies port 7778.

## 2. Connection & Match Lifecycle

1. **Connect**: Client validates IPv4 & port (`1024–65535`), connects with an 8-second timeout (`IDLE -> CONNECTING -> CONNECTED | FAILED`).
2. **Register**: Host tracks every newly connected peer in `_pending_registration` with a 10-second timeout. Client sends `_rpc_register_player(name, room_code, protocol_version)`. Host validates version, capacity, room code, and match-not-started; rejects invalid clients with `_rpc_registration_rejected` followed by a 0.5s delayed disconnect so the error message arrives reliably.
3. **Lobby**: Only registered peers receive `_rpc_sync_lobby` via `NetBroadcast.to_registered()`. Clients toggle ready (rate-limited); Host starts the match once 2–5 players are connected and all are ready.
4. **Match Launch & Scene-Ready Handshake**:
   - Host assigns hidden roles (`RoleManager.server_assign_roles`) privately via `rpc_id(pid, ...)`, initializes `VotingManager`, and calls `_rpc_begin_match` for registered peers.
   - Each peer loads `scenes/main.tscn`, spawns all `MultiplayerPlayer` nodes, and calls `LobbyManager.local_scene_ready()`.
   - Host acknowledges ready clients with `_rpc_scene_sync_enabled`. In-scene RPCs (transforms, prop sounds, anomalies) flow exclusively via `NetBroadcast.to_scene_ready()`.
5. **Round Flow**: `INVESTIGATION (75s)` -> `DISCUSSION (45s)` -> `VOTING (35s)` -> `OUTCOME` (with full role reveal and optional Host rematch).

## 3. Authority & Anti-Tamper Rules

| Request | RPC Authority | Host Validation |
|---|---|---|
| Transform update | `any_peer`, `unreliable_ordered` | `sender == peer_id`, `is_finite()` on pos/yaw/pitch, room bounds clamp `[-4.65, 4.65]`, max speed clamp (`7.5 m/s`), relayed via `exclude_peer` |
| Prop interaction | `any_peer`, `reliable` | Registered peer, `INVESTIGATION` phase, `RateLimiter(3 / 2s)`, valid target, distance `<= 5.2 m` |
| Discussion chat | `any_peer`, `reliable` | Registered peer, `RateLimiter(4 / 5s)`, newline stripped, `<= 200` chars |
| Accusation | `any_peer`, `reliable` | Registered peer, `DISCUSSION/VOTING` phase, `target != accuser`, `RateLimiter(2 / 8s)` |
| Protector shield | `any_peer`, `reliable` | Role == `PROTECTOR`, `DISCUSSION/VOTING` phase, unused, valid other peer |
| Ballot vote | `any_peer`, `reliable` | `VOTING` phase, not already voted, `suspect != voter`, explicit `_rpc_vote_accepted` / `_rpc_vote_rejected` |

## 4. Host-Based Multiplayer Limitations

- **Host Disconnect Ends the Session**: Because peer `1` holds the authoritative state, secret role table, and ENet server socket, if the Host exits or loses Wi-Fi, all clients receive `server_disconnected`, shut down cleanly, and return to the Main Menu with an explanatory notice. There is no host migration.
- **No Mid-Match Reconnect**: A client who disconnects during an active match is removed cleanly from `LobbyManager` and `VotingManager` and cannot rejoin until the Host creates a new lobby.
