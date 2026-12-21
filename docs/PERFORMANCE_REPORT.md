# Performance Report — ECHOES OF THE UNSEEN

Target baseline: **Windows 10/11, 8 GB RAM, integrated graphics (no dedicated GPU), Godot 4.3 `GL Compatibility` renderer**.

## 1. Measured Metrics (Godot 4.3-stable, Headless)

| Metric | Measured Value | Notes |
|---|---|---|
| Procedural PCM audio synthesis (`AudioEngine._ready`) | **52 ms** | Generates and caches all 17 16-bit 22050 Hz WAV streams once at boot; zero runtime allocation during play |
| Compiled game package size (`EchoesOfTheUnseen.pck`) | **239 KB** | Zero heavy external texture/mesh/audio binaries; minimal RAM footprint |
| Room 404 static material count (`RoomBuilder`) | **Shared cache** | Static props reuse `StandardMaterial3D` by `(color, roughness)` instead of creating ~70 unique materials |
| Active scene lights during gameplay | **3 OmniLights** | `MainLight`, `AnomalyLight`, `WindowLight`; `ThresholdLight` stays `visible = false` until ending |
| Default shadow setting | **Disabled (`false`)** | `QualityPreset.BALANCED` defaults to 60 FPS cap, 100% desktop scale, shadows off (opt-in via `HIGH` preset) |
| Network transform send rate | **20 Hz (`0.05s`)** | `unreliable_ordered` RPC; host excludes sender on relay (`NetBroadcast.to_scene_ready(..., exclude_peer)`) |

## 2. Optimizations Applied During Audit

1. **Default Graphics Preset (`H5`)**: Changed desktop default from `HIGH` (dynamic omni shadows on) to `BALANCED` (shadows off) so integrated GPUs avoid expensive 6-face omnidirectional cubemap shadow passes.
2. **Material Sharing (`L1`)**: Cached static `StandardMaterial3D` instances in `RoomBuilder._shared_material()` to reduce shader/material state switches in the Compatibility renderer.
3. **Zero-Energy Light Culling (`L3`)**: Disabled `ThresholdLight.visible` during normal play; enabled only during ending presentation.
4. **Eliminated Echo Transform Traffic (`L3`)**: `MultiplayerPlayer` relays client transforms only to *other* scene-ready peers instead of echoing updates back to the sender.
5. **Removed Unused Per-Frame Work**: Removed the disconnected 10 Hz `transform_updated` emitter from offline `player.gd`.

## 3. Unmeasured Runtime Metrics (Require Windowed Hardware Profiling)

Frame time (GPU ms) and peak VRAM on a Windows 8 GB / integrated GPU laptop cannot be measured in headless macOS CLI mode. Use the built-in **Show Performance FPS Overlay** (`Settings -> Mobile & Graphics`) and Godot's **Debugger -> Monitors** on the target Windows machine to verify 60 FPS steady-state rendering.
