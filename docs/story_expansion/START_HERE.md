# ECHOES OF THE UNSEEN — Story & Gameplay Expansion
Version 1.0 | Original design package for Antigravity / Godot 4

This is an expansion specification and authored content pack, not a replacement Godot project or APK. Use it with the existing Carbon-generated or Opus-reviewed project.

## How to use
1. Commit your existing game to Git and create a branch such as feature/echo-story.
2. Extract this ZIP into a new folder named docs/story_expansion inside your game repository. Do not overwrite existing scripts or assets.
3. Open the existing project in Antigravity and select your preferred coding model.
4. Paste the entire ANTIGRAVITY_MASTER_PROMPT.md into the agent chat. Tell it to read all files in this package.
5. Build the first complete chapter and one complete LAN match before expanding. Test each milestone, then continue through the full campaign.
6. Once implementation and testing are complete, export the signed Android APK for friends. Windows and Android must remain compatible over the same Wi-Fi.

## Files
- STORY_BIBLE.md — canonical truth, characters, narrative rules and endings.
- SINGLE_PLAYER_CAMPAIGN.md — twelve chapters (laps), authored dialogue, puzzles, twists and exit conditions.
- MULTIPLAYER_DESIGN.md — private Wi-Fi play, seven stages, roles, evidence and replay mechanics.
- DIRECTOR_AND_ARCHITECTURE.md — deterministic event system, puzzle schemas, Godot integration and mobile networking.
- content/campaign_manifest.json — machine-readable chapter IDs, exit requirements and prerequisites.
- content/director_events.json — example authored adaptive events.
- QA_AND_DELIVERY.md — acceptance criteria, test matrix and APK delivery.
- ANTIGRAVITY_MASTER_PROMPT.md — implementation directions.

All story reveals and answers are spoilers for developers. Do not expose them in the player interface. All content is original proposed design; runtime functionality must be implemented and verified in your existing project.
