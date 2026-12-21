# ECHOES OF THE UNSEEN

A locally playable first-person psychological horror game built with **Godot 4.3 (`GL Compatibility`)**, featuring:
1. **Offline Single-Player Mode** — Branching 4-loop psychological campaign driven by a local `PsychologicalDirector`, dynamic story objectives, unpredictable ambient room anomalies, and offline Save & Continue.
2. **Friends-Only Local Wi-Fi Multiplayer (`ENetMultiplayerPeer`)** — Serverless 2–5 player deception sessions over the same Wi-Fi network with manual IPv4 + Port entry, optional UDP LAN discovery, server-authoritative hidden roles, asymmetric/contradictory clues, formal accusations, and voting.

Optimized for **Godot 4.x Compatibility Renderer** and smooth performance on **Windows 10/11 laptops with 8 GB RAM and integrated graphics**, as well as macOS and Android.

---

## Game Modes & Architecture

Single-player and multiplayer maintain strictly isolated state via `scripts/game_manager.gd`:
- **Single-Player** runs 100% offline with zero network connection, saving progress locally to `user://savegame.json`.
- **Multiplayer** uses host-authoritative `ENetMultiplayerPeer` networking and never reads or modifies single-player campaign saves.

### Core Script Architecture
- `scripts/main_menu.gd` — Cinematic main menu (`New Game`, conditional `Continue`, `Multiplayer -> Host Game / Join Game / Back`, `Settings`, `Exit`).
- `scripts/game_manager.gd` — Mode state separation and invalid-connection scene entry guard.
- `scripts/network_manager.gd` — Built-in `ENetMultiplayerPeer` server/client management, local Wi-Fi IPv4 detection, room codes, connection timeouts (`IDLE`, `CONNECTING`, `CONNECTED`, `FAILED`), and optional UDP broadcast LAN discovery (`PacketPeerUDP`).
- `scripts/lobby_manager.gd` — Server-authoritative 2–5 player roster, name deduplication, ready status synchronization, spawn indexing, and disconnect handling.
- `scripts/player.gd` — Offline single-player first-person `CharacterBody3D` controller.
- `scripts/multiplayer_player.gd` — Network-synchronized 3D first-person character with host-validated transform/gaze/animation `@rpc` synchronization.
- `scripts/psychological_director.gd` — Data-driven offline narrative Director with story objectives, unpredictable ambient events, deterministic seeds, and 3 unlockable endings.
- `scripts/role_manager.gd` — Server-authoritative hidden role assignment (`Observer`, `Witness`, `Manipulator`, `Protector`, `Unknown`), private `@rpc_id` instructions, and role-dependent asymmetric/falsified clues.
- `scripts/voting_manager.gd` — One complete playable deception round (`INVESTIGATION -> DISCUSSION -> VOTING -> OUTCOME`) with formal accusations, Protector vote shielding, and full post-vote role reveal.
- `scripts/save_manager.gd` — Local offline save & continue persistence.

---

## Controls

- `W / A / S / D` — Move
- `Mouse` — First-person camera look
- `E` — Interact with objects (Rotary Telephone, Tarnished Mirror, Room 404 Door, Leather Journal, Stopped Wall Clock, Tube Radio, Torn Photograph)
- `Tab` *(Multiplayer)* — Open / close private Role, Clues, Discussion, Accusation, and Voting panel
- `Esc` — Pause / Settings / Release cursor

---

## Hidden Multiplayer Roles (2–5 Players)

Roles are assigned randomly and privately by the Host (`peer_id = 1`) via targeted RPCs:
1. **Observer** — Sees prop interaction counts and tampering residue (subject to subtle perceptual uncertainty under high room tension).
2. **Witness** — Reads authentic `03:17 / 104.4 MHz` memory clues unless the **Manipulator** has planted a false echo on that prop.
3. **Manipulator** — Secretly plants false echoes framing other players and triggers synchronized room anomalies; wins by surviving the vote or getting an innocent player condemned.
4. **Protector** — Purges false echoes when inspecting tampered props and can secretly shield one player to absorb a vote against them.
5. **Unknown** — Receives unsettling contradictory memories; anchors themselves by inspecting at least two distinct objects and surviving the vote.

---

## Running & Testing Locally

### 1. Run in Godot 4.3 Editor or CLI
Open `project.godot` in Godot 4.3 and press **F5**, or run:
```bash
./launch_game.sh
```

### 2. Test 2-Player Local Wi-Fi / Single-PC Loopback
To open two side-by-side game windows on one computer:
```bash
./launch_game.sh --two-players
```
1. Window 1: **Multiplayer -> Host Game -> Start Local Wi-Fi Server** (displays your Local Wi-Fi IPv4 and Port `7777`, plus Room Code).
2. Window 2 (or a second computer on the same Wi-Fi): **Multiplayer -> Join Game**, enter the Host's Local IPv4 (or `127.0.0.1` on the same PC) and Port `7777`, click **Connect to Host**, then click **Mark Ready**.
3. Window 1 (Host): Click **Start Match**.

### 3. Automated Test Suites
```bash
# Offline Single-Player, Save/Continue, Mode Separation & Guards
~/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_scene.tscn

# Two-Process ENet Host + Client Multiplayer End-to-End Verification
./tests/run_enet_e2e.sh
```
