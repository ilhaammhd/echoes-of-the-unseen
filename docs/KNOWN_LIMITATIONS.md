# Known Limitations — ECHOES OF THE UNSEEN

This document records verified limitations of the current local single-player and Wi-Fi multiplayer build so no untested capability is overstated.

## 1. Multiplayer & Networking

- **No Host Migration**: In host-authoritative ENet multiplayer, peer `1` owns the server socket, secret roles, and round state. If the Host disconnects or closes the game, the match ends cleanly and all clients return to the Main Menu with a disconnect notice.
- **No Mid-Match Reconnect**: A client who disconnects during an active match is removed from the session and cannot rejoin mid-round.
- **LAN Discovery Depends on Router & Port 7778**: Optional UDP broadcast discovery (`255.255.255.255:7778`) can be blocked by AP-isolation routers or occupied by a second Godot instance running on the same computer. Manual Host IPv4 + Port entry is always available as the primary connection method.
- **No Public Matchmaking or NAT Traversal**: Designed strictly for local Wi-Fi / LAN sessions among friends. Playing across different networks over the internet requires router port forwarding or a VPN (not built in).
- **Movement Is Clamped, Not Full Server-Physics Reconciled**: The host rejects non-finite coordinates, enforces room bounds, and caps per-interval travel speed (`7.5 m/s`), but does not run full client-side prediction/rollback against host wall collisions.

## 2. Gameplay Scope

- **Single Deception Round Loop**: Multiplayer currently implements one complete playable deception round (`INVESTIGATION -> DISCUSSION -> VOTING -> OUTCOME`) with a Host **Start New Deception Round** rematch button, rather than a multi-room campaign.
- **Event Catalog Storage Split**: 9 core narrative events are stored as `.tres` files in `resources/events/` while 37 supplemental events are defined in `scripts/singleplayer/event_catalog.gd` to avoid Godot Android export directory-scan remapping issues.

## 3. Platform & Testing Boundaries

- **Headless Dummy Renderer Warnings**: Running Godot 4.3 `--headless` prints dummy-renderer `mesh_get_surface_count` errors on `PrimitiveMesh` teardown and a minor exit leak warning in `--headless` mode. Windowed `GL Compatibility` rendering on Windows hardware has not been executed inside this macOS CLI environment and should be verified using `docs/TESTING_GUIDE.md`.
- **Binary Export Templates Not Bundled**: `.pck` packing (`Windows Desktop`, `macOS`, `Android`) was compiled and verified headlessly, but full `.exe` / `.apk` binary builds require installing Godot 4.3 export templates (and an Android signing keystore for signed APKs).
- **Two-Machine Wi-Fi & Firewall Verification**: Live ENet UDP networking was verified across two separate Godot processes on `127.0.0.1:17779`; physical two-laptop Wi-Fi and Windows Defender Firewall prompts require manual testing per `docs/TESTING_GUIDE.md`.
