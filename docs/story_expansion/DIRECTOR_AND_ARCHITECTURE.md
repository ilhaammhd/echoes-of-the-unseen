# Invisible Director & Godot integration
## Implementation requirements
Read the existing repository first. Map these responsibilities to existing scripts; avoid duplicate managers, full rewrites and unnecessary external services. Keep Godot 4 Compatibility renderer, Windows 8 GB development hardware, Android touch controls and offline saves. Use original or properly licensed assets only.

Suggested modules (adapt names):
- CampaignController: finite state machine, chapter transitions, ending resolver.
- EvidenceStore: immutable canonical entries, player views, provenance, journal and shared board.
- PuzzleController: validate submissions, retries, accessible hints, completion events.
- PsychologicalDirector: select authored events through prerequisites, cooldown, seed, budget, exclusions, and story phase.
- WorldVariantController: swap safe environment props and projection variants without altering required colliders or interactables.
- SaveManager: versioned atomic saves with validated defaults and migrations.
- NetworkManager: ENet creation/join, lobby, teardown; multiplayer lifecycle isolated from campaign.
- MatchAuthority: host-only match state, roles, puzzle solutions, votes, sequence numbers, deadlines, per-recipient evidence.
- InputAdapter: desktop keyboard/mouse plus Android touch joystick and camera, dedicated interaction, pause.
- UI: responsive menu, journal, evidence board, lobby, role view, voting, recap, settings.
- ContentLoader: parse chapter/event manifests; validate IDs, schema and references; fail with useful diagnostics.

## State flow
Campaign: menu -> chapter_load -> explore -> puzzle -> choice -> checkpoint -> transition -> ending -> recap. Pause/resume returns to prior phase. Save only durable state, including seed, chapter ID, known fragments, completed puzzles, choices, event history and schema version.
Multiplayer: lobby -> isolation -> reunion -> investigation -> manipulation -> separation -> accusation -> decision -> debrief -> lobby. Only host transitions; track phase revision. New match fully resets transient state.

## Director algorithm (design pseudocode)
    candidates = event_catalog.filter(
        mode matches, phase matches, requirements satisfied,
        not exhausted, cooldown satisfied,
        compatible with current scene, excludes not active,
        no mandatory puzzle/evidence removed)
    if candidates.empty(): return NONE
    select via deterministic weighted random from stable sorted IDs
    validate target and state again
    apply on main thread
    record event ID, seed, tick, source, affected recipients
    update cooldown, count, intensity; replicate permitted effects only

Target event budget: at most one disruptive event per puzzle segment; quiet intervals after intense sequences; state-specific variations, not constant jumpscares. Never change puzzle solution after observations published. Use server seed stored privately, not per-client random for canonical results. Private view payloads contain only authorized clues and prop appearance, not the entire role or solution table. Story-critical events run regardless of adaptive budget.

## Content format
JSON examples in content/ are starter authored definitions. Implement an explicit loader and validated action registry. Never eval arbitrary strings. Each event ID is unique, requirements are named flags resolved by the game state, effects are whitelisted, mutually exclusive events cannot fire together. An event may create a cosmetic change, private clue, authored NPC playback, journal message or evidence challenge. Required puzzle solutions live on authority (local offline or host).

Evidence structure: id, source_type, issuer, serial, authenticity (authority only), immutable payload, visibility rule, chapter/match ID, corroborates[], contradictions[]. Player UI receives view record without truth field until verification/debrief. Journal retains previous observations to make inconsistencies reason-able.
Puzzle structure: id, phase, required evidence IDs, stable answer seed, validation rule, hint stages, failure response, completion flag, fallback path. Validate content dependency graph: every required clue available, exit conditions reachable, no circular dependency, no secret role required for group progression.

## LAN multiplayer
Use ENetMultiplayerPeer over same Wi-Fi; recommended configurable UDP port e.g. 24517. Host also plays. Manual IPv4 join is baseline; optional broadcast discovery only if proven. Handle AP isolation, private firewall permission, Android networking permissions, timeout and denied connection with clear instructions. No public server, router port forwarding, cloud backend or external AI needed.
- Host validates sender ID, match phase, player registration, range/line-of-sight, action rate, payload bounds, sequence and role access.
- Snapshot state on join only in lobby; reconnect during match only if a secure session mapping is actually implemented, otherwise graceful return.
- State/role/evidence/vote messages reliable, frequent movement snapshots unreliable ordered when supported; test channel configuration against installed Godot.
- Broadcast public state only; send private data via targeted RPC. Client prediction/interpolation optional after measurements.
- Use fixed seeded match puzzle variants, stable IDs and authoritative deadlines. Clients may not submit solved state directly.
- Host disconnect -> clear peer and lobby state; client disconnect -> update list, reassign required evidence and quorum. Explicit cancel/retry.

## Mobile performance and art
Use baked or simple lighting, limited shadow casters, modular scenes, shared materials, compressed textures, LOD/culling where useful, no recursive mirrors. Use real-looking textures and audio only with documented rights; placeholders are temporary and must not be reported as finished cinematic art. Aim for stable 30 FPS on a representative Android device (measure actual device), with optional higher settings. Avoid unnecessary frame polling, threads and high frequency RPCs. Make touch controls multi-touch safe, scalable and configurable, respect safe areas, support subtitles/visual audio clues and reduced flicker.

## Milestones
1. Audit and baseline: commit existing build, verify Godot imports.
2. Vertical slice: Lap 1 with full fair puzzle, journal, Director and save; then a complete two-player LAN round.
3. Build reusable puzzle, content, network and UI systems; expand campaign in groups 2–4, 5–8, 9–12.
4. All seven multiplayer stages and roles with 2/3/4/5-player matrix.
5. Polish art/audio, performance, accessibility, ending recap.
6. Execute QA, fix regressions, export Windows and signed Android release-candidate APK for private distribution.
