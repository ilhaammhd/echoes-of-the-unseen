# Multiplayer: The Trust Experiment
2–5 friends, same LAN/Wi-Fi, first-person 3D, 30–60-minute target after tuning. Complete standalone narrative per match, not a copy of single-player. No internet account or public matchmaking. Host creates room, friends join via IPv4/UDP port, lobby checks readiness and version compatibility. The host runs ECHO and the authoritative shared state.

## Shared mystery
Each match reconstructs the 017 emergency shutdown. ECHO provides conflicting personal accounts, while independent objects establish the true answer. The group must identify which test record was altered and choose whether to preserve the archive or run another cycle. A manipulator may influence votes but cannot change the real answer, block required clues or eliminate players.

## Roles and scaling
| Count | Roles |
|---|---|
| 2 | Witness + Observer; optional asymmetric mode where Observer has a private incentive to conceal an optional clue |
| 3 | Witness + Observer + Manipulator |
| 4 | Add Protector |
| 5 | Add Unknown |

Witness: find independent records and verify the actual chronology.
Observer: reconcile source IDs and report contradictions; receives extra contextual clues.
Manipulator: earn personal success by convincing the group to select one false theory or withholding an optional clue; cannot destroy mandatory evidence.
Protector: guide a privately nominated teammate through required tasks; earns credit if target finishes core objective.
Unknown: discover which archived identity is fabricated; earn credit if correctly identified.
Roles are private, assigned by host using seeded shuffle. In two-player default mode there is no mandatory traitor. Every role interacts throughout; nobody is voted out early. Group success and individual role success displayed separately. Optional direct in-game text discussion; use device voice chat outside the game if desired. Never impersonate a real player in voice; fictional replay NPCs are visibly labeled as reconstruction on postgame audit.

## Seven stages
### 1. Isolation — 3–5 min
Each player spawns in a separate small room. Two private notes offer different reasons for being invited. Everyone can access their own instruction terminal and complete a simple symbol panel using a printed reference. On completion the reunion hall opens; host tracks completion or offers an accessible retry. No client can lock another player in a room forever.

### 2. Reunion — 4–6 min
Meet in shared hall. Two clocks display different local reconstructions. Each player records their observation in private journal; a mechanical printer offers a shared reference. The group places each observation in a common board and labels it private, public or corroborated.
Example: A sees 03:17; B sees 05:42. The physical sequence counter is 41. Correct conclusion: clocks alone cannot determine chronology.
Exit: all players submit at least one observation or host allows timed skip with shared reference available.

### 3. Investigation — 6–10 min
Three walkable zones: observation, archives, relay room. The host distributes different evidence subsets; public anchors accessible to everyone. Team must combine record IDs with physical counters and identify an altered record. Puzzle template: A door seal counter 41; B archive open counter 42; C relay trip counter 43. One video claims C before A. The mechanically logged order is A→B→C. In other seeds the order is generated and frozen before clues are sent; no clue inconsistency except deliberate labeled deception.
Roles can share a clue card or summarize it manually. Sharing transmits genuine evidence ID, not arbitrary text; discussion may contain bluffing. The team can always reach at least two independent confirmations.

### 4. Manipulation — 4–7 min
The Director selects an eligible event based on in-game actions: contradict an early consensus, offer a misleading private memo, replay an NPC's route or relocate a nonessential prop. Manipulator receives a target false theory and two optional opportunities to bluff. Honest players receive hints about verifying provenance, not role identities.
Exit: two independent anchor cards become available to the board; optional secret objective cannot hold up match.

### 5. Separation — 5–8 min
Teams receive two room variants with complementary facts. Players must relay information in-game. If two players, split 1+1; three split 1+2; four/five split 2+2 or 2+3. An authored silhouette resembling a generic participant may appear in one reconstruction. Nobody's actual controls or voice are spoofed. Puzzle: pair symbol card and source serial to authenticate a stop order, then jointly press READY at separate panels (no millisecond timing); timeout permits a slower solo route.
Exit: authenticated stop order recovered. Rejoin physically.

### 6. Accusation — 5–8 min
Evidence board contains three candidate theories generated from the match seed: authorized continuation, unauthorized continuation, fabricated archive. Each player cites one card and may nominate a suspected manipulator. Then cast a private vote for theory; role accusation is optional and does not eject anyone. Host accepts at most one valid vote per player; allow revision before deadline. At deadline reveal votes, not hidden roles. A tie yields “inconclusive” and a short verification round; never choose a random winning theory.

### 7. Final Decision — 3–6 min
Players vote on preserve independent record, escape, or authorize another experiment. Show the evidence supported consequence. Group outcome based on chosen conclusion and action; individual outcomes based on private role objectives. Tie defaults to preserving but not authorizing new experiment, unless all players agree on a different rule before match. Reveal the canonical order, private views, fake evidence, truth, role goals and event history in debrief.
End: return to lobby with same friends or disconnect. New match receives fresh seed and clue placements.

## Anti-frustration and privacy
- Default to a shared evidence board and voluntary dialogue; role information never sent to other clients until debrief.
- Provide timed stages with cooperative fallback, optional difficulty settings and accessible clue copies.
- If someone leaves, redistribute mandatory evidence to shared board and recompute quorum; if fewer than two remain, allow graceful end/return.
- Host leaving ends the match cleanly; no host migration promised. Never assume a player is dishonest merely because of latency.
- A local host can inspect its own process; private roles are hidden from normal player UI, not cryptographically protected from a malicious host.
- Android and Windows clients share a protocol version and content hash; reject incompatible builds. 
