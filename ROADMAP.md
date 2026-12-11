# Hangman: Friendslop Dungeon — Product & Engineering Roadmap

**Current Version:** `v0.2.0` (Solo Core Feel & macOS Friend-Share Release — Godot 4.4.1, Forward Plus, Jolt Physics)  
**Primary Focus:** **Solo Polish & Content First (`v0.2.5` → `v0.5`)**, starting with an in-game QA / Testing Sandbox (`v0.2.5`) to make verifying every item, debuff, and future feature instant, followed by AI/spatial audio, hybrid lo-fi PS1 visuals, roguelike Endless replayability, and rich Black Market progression before tackling Online Friendslop Multiplayer (`v0.6+`).

---

## Guiding Pillars & Scope Decisions

| Pillar | Direction |
| :--- | :--- |
| **Target Platform & Controls** | Native **Windows + macOS** Desktop (Universal `arm64`/`x86_64` `.app` cross-exported from Windows), Mouse + Keyboard with trackpad-friendly alternate binds. Shared directly with friends (no storefront publishing, Steamworks, or Apple notarization overhead). |
| **Core Loop & Throwables** | Keep the core Hangman rulebook (30s turn, Cold Gamble, 10s solve window, betrayal targeting, Victim Comeback). Keep throwing fast and arcadey (animations, hitstop, diegetic splats—no dodge/block mechanics). |
| **AI & Cast** | Wire all missing personality traits (`Brass Bell` interrupts, `Cold Gamble`), move to real pattern-matching deduction, add grudges/banter, and grow the cast from **5 → 8–10** rivals. |
| **Visual Pipeline** | **Hybrid Lo-Fi PS1**: lean into `dungeon_retro.gdshader`, use low-poly `.glb` hero assets (items, throwables, masks, hands, gallows), and keep procedural materials, dynamic lighting, and particles for the room. |
| **Menus & HUD** | Live flickering 3D dungeon backdrop behind stylized 2D Main Menu, an inspectable **3D Black Market counter**, and minimal in-game HUD leaning on tabletop slate, candles, and world cues. |
| **Audio & Voices** | Crunchy real/CC0 foley played via **3D spatial audio** (`AudioStreamPlayer3D`), multi-layer adaptive tension music + dungeon ambience, and comedic gibberish-synth or lo-fi TTS rival voices. |
| **Content & Meta** | Supercharged **Endless Mode** with between-wave Dungeon Mutators/Curses, Wave 2 items/throwables, themed + importable JSON/TXT Custom Word Packs, toggleable item pool, cosmetic Rope Coin sinks, and Stats/Achievements. |
| **Multiplayer Horizon** | Detailed milestones stop at polished Solo (`v0.5`), while enforcing strict **multiplayer-safe architectural guardrails** so `v0.6+` Online Friendslop plugs cleanly into `MatchController`. |

---

## Milestone Overview

```
v0.1 (Solo MVP)
 └─► v0.2 (Shipped): Core Feel, Half-Wired Mechanics & macOS Export
      └─► v0.2.5: In-Game QA / Sandbox Testing Tools
           └─► v0.3: AI Overhaul, Expanded Cast & Spatial Audio/Voices
                └─► v0.4: Hybrid PS1 Visuals & 3D Dungeon Hub
                     └─► v0.5: Supercharged Endless, Wave 2 Content, Word Packs & Cosmetics
                          └─► v0.6+ (Horizon): Online Friendslop Multiplayer
```

*(Sequencing note: audio and `.glb`/3D Black Market pipelines are built in `v0.3–v0.4` before Wave 2 items, cosmetics, and final mask polish in `v0.5` so new content is only authored once.)*

---

## Multiplayer-Safe Architectural Guardrails (Applies to `v0.2`–`v0.5`)

Every solo milestone must preserve the clean boundary designed for Phase 2 `NetworkMatchDriver`:

1. **All Match Logic Through `GameCommands` & `MatchController`:** Mutators, AI interrupts, throwable impacts, and custom word picks must mutate `GameState` strictly via deterministic `MatchController.dispatch(...)` calls—never from `game_room.gd` UI/physics handlers directly.
2. **Eliminate Hardcoded `seat 0` Human Assumptions:** Refactor `seat_index == 0` checks in `scripts/core/match_controller.gd`, `scripts/game_room.gd`, and `scripts/entities/throwable_prop.gd` to use a configurable `local_seat_index` and per-seat signals/payloads.
3. **Serializable Data Contracts:** Keep `WordPack` definitions, `DungeonMutator` rules, `PlayerSeat` cosmetics/loadouts, and `GameState` snapshots plain JSON-friendly dictionaries/IDs with zero Node references.
4. **Headless Test Coverage:** Every new mechanic, mutator, item, word source, and AI rule must be covered in `tests/test_suite.gd` and verified alongside `tests/verify_scenes.gd`.

---

## Milestone `v0.2` — Core Feel, Half-Wired Mechanics & Pacing *(Shipped as `v0.2.0`)*

**Goal:** Make every turn, throw, debuff, and pit drop feel punchy, readable, and complete using the existing rulebook before layering on new content or assets.

### 1. Finish Half-Wired Debuffs & Tabletop Cues
- **Ink Bomb on Human Board (`scripts/entities/letter_board_3d.gd`):** Currently `seat.inked_turns` only degrades AI accuracy. Visually splat opaque ink blobs across the human's 3D QWERTY keys (obscuring key letters/states for 1 turn while still allowing risky blind guesses).
- **Diegetic Status Indicators (`scripts/entities/player_table_3d.gd`, `scripts/game_room.gd`):**
  - **Vowel Scanner:** Display the scanned vowel count persistently on the tabletop slate / scanner prop for the rest of the turn (not just an ephemeral bottom-left log line).
  - **Double Trouble:** Trigger an unmistakable crimson tint / flickering red glow on the overhead cage light and gallows rope while active.
  - **Silenced (`Voodoo Pin`) & Stunned (`Cinderblock`):** Show a clear physical lock/chain or smoke-haze indicator over the affected player's ability tray with clear hover feedback if clicked.
- **WordBank Cleanup (`scripts/core/word_bank.gd`):** Clean up stray draft words/clues (e.g., `RAT`, `MOSS`, `SOOT`, `BELL`, `KEEP`, `MOAT`, `MACE`, `OGRE`, `JINX`, `DOOM`, `DICE`, `TAPE`, `MAYHEM` containing `"Wait—5+ letters: ..."`) and remove duplicate entries (e.g., duplicate `CELLAR`).

### 2. Arcade Throwable Polish (No Dodge/Block Bloat)
- **Throw Feel (`scripts/game_room.gd`, `scripts/entities/throwable_prop.gd`):** Add snappy arm/hand wind-up & release animation on `hand_mount`, subtle reticle feedback when aiming at valid rival/ragdoll targets, and brief hitstop + punchy camera kick on impact.
- **Diegetic Screen Splats:** Replace the flat translucent `ColorRect` (`_splat_rect`) with textured, dripping tomato splatter (`DungeonTextures.get_splat_texture`) and animated falling confetti particles for `Confetti Bomb`.
- **Rival Impact Readability:** Enhance flinch poses, knock-off visual arc when `Frying Pan` dislodges an ability item, and clear AoE shockwave/flinch for `Rubber Chicken`.

### 3. Round Pacing, Drama & Solve UX
- **Dramatic Round-End Beats (`scripts/game_room.gd`):** Delay `_round_modal` by **2–3 seconds** after round resolution so players actually watch:
  - The 6th-limb `StickRagdoll` drop into the central iron pit with rattle/impact feedback.
  - The round loser's life candle snuffing out with a puff of smoke.
  - The winning/betraying rival delivering a victory or revenge quip.
- **Smoother Word-Solve UX:** Keep the 10s post-hit solve rule, but make the transition snappier—clear countdown bar, visual distinction between `Word Solve` and `Cold Gamble`, immediate focus/key feedback, and effortless one-tap pass (`Tab` / `RMB` or dedicated button) without snagging mouse capture.
- **Settings & Quick Reference (`scripts/ui/main_menu.gd`, `scripts/core/save_manager.gd`):** Expose the already-stored `sfx_volume`, `music_volume`, and `fov` settings in both Main Menu and Pause Menu, and add a clean toggleable Controls / Item Legend overlay inside the Pause Menu.

### 4. macOS Compatibility & Friend-Share Packaging (Early Priority)
- **macOS Universal Export Preset (`export_presets.cfg`):** Add a `macOS` Universal (`arm64` + `x86_64`) export preset so both Windows (`.exe`) and macOS (`.zip` / `.app`) builds can be cross-exported straight from Windows.
- **Trackpad-Friendly Controls (`scripts/game_room.gd`):** Add an alternate keyboard binding (e.g., `Shift` or `Z`) for Zoom/Inspect and returning a held throwable so MacBook trackpad players aren't forced to hold Right-Click.
- **Retina / HiDPI & Shader Resolution (`project.godot`, `shaders/dungeon_retro.gdshader`):** Verify HiDPI UI scaling and replace the hardcoded `vec2(1280.0, 720.0)` film grain scale in `dungeon_retro.gdshader` with dynamic viewport/screen pixel size so the retro shader stays crisp on Retina displays.
- **Unsigned Friend-Share Instructions (`README.md`):** Document the quick one-time macOS Gatekeeper step (`xattr -cr HangmanFriendslop.app` or Right-Click → Open) since builds are shared directly with friends rather than notarized for storefronts.

### 5. Tech Debt & Multiplayer Prep
- Replace hardcoded `seat 0` human lookups in `match_controller.gd`, `game_room.gd`, and `throwable_prop.gd` with `local_seat_index`.

### `v0.2` Verification Criteria
- [ ] All 11 abilities and 8 throwables produce unmistakable visual & gameplay feedback on both Human and AI seats (specifically verifying Ink Bomb occlusion on human board).
- [ ] Round endings play a full pit-drop / candle-snuff dramatic beat before the Next Round modal appears.
- [ ] Zero draft clues or duplicate words remain in `word_bank.gd` (add an automated assertion in `test_suite.gd`).
- [x] `tests/test_suite.gd` and `tests/verify_scenes.gd` pass cleanly headless; Windows `.exe` and macOS Universal `.app` both export cleanly and are smoke-tested (including mouse capture, Metal lighting, and Retina UI scaling on a friend's Mac).

---

## Milestone `v0.2.5` — In-Game QA / Sandbox Testing Tools

**Goal:** Eliminate RNG bottlenecks during manual playtesting by adding an isolated, opt-in **Testing Sandbox** mode with a data-driven right-docked `F1` drawer and `F2` repeat hotkey that execute real `MatchController` commands and physical throws on demand.

### 1. Opt-In Access & Strict Save Isolation
- **Settings Toggle (`scripts/core/save_manager.gd`, `scripts/ui/settings_panel.gd`):** Add `dev_tools_enabled` (default `false`) so friends' Main Menu stays clean unless enabled.
- **Ephemeral Sandbox `SaveManager` (`scripts/core/save_manager.gd`):** In-memory-only mode where all `ItemCatalog` items are unlocked and `save_data()` is a strict no-op, ensuring zero pollution of `user://save_data.json` or the Black Market Store.
- **Main Menu Sandbox Launcher (`scripts/ui/main_menu.gd`, `scripts/core/game_session.gd`):** Visible only when `dev_tools_enabled` is ON; launches Standard or Endless Sandbox (1–3 AIs, defaulting to 3) with a `[SANDBOX]` HUD tag.

### 2. Sandbox Engine Hooks (`MatchController` & `GameRoom`)
- Grant/clear abilities & throwables on any seat; force any AI rival to execute any ability through real `ItemEffects` + signals without hijacking the active turn (except `Brass Bell`, which advances the turn); force any AI rival to launch real physical `ThrowableProp` projectiles at any target.
- Direct state setters: secret word override & "Leave 1 Letter", limbs `0–6` (instant Pit Drop), Double Trouble toggle, clear glued keys, per-seat `+1/-1 Life`, `Kill`, `Revive`, `Set Active Turn`, `Clear Debuffs`, Endless wave jumps (`W1/W3/W6`) + `+10 Streak`, `Freeze Timers`, and `Pause AI Auto-Turns` + `Step AI Turn`.

### 3. Right-Docked `F1` Testing Drawer & `F2` Repeat Hotkey
- **Right-Docked Side Panel (`scripts/ui/sandbox_drawer.gd`):** ~440px wide so the 3D table, ragdoll, and rivals remain visible; auto-pauses turn timers and suppresses gameplay key shortcuts while open; `Auto-Close on Trigger` option.
- **Tab 1 — Items & AI Attacks:** Fully data-driven from `ItemCatalog` (automatically supports future `v0.5` Wave 2 items).
- **Tab 2 — Match & State:** Word inspector/setter, limb/life/turn/timer/AI controls, Endless wave jumps.
- **Tab 3 — One-Click Scenarios + `F2` Repeat:** One-click presets (*AI Ink Bombs Me + Give Brass Bell*, *5 Limbs + Double Trouble Panic*, *Tomato + Confetti Chaos*, *Frying Pan Disarm*, *Voodoo + Cinderblock Lock*, *Target Betrayal*, *Dead Rival Next-Round Check*) and `F2` to re-fire the last action/scenario live in first-person.

### `v0.2.5` Verification Criteria
- [ ] Sandbox save isolation verified in `tests/test_suite.gd` (all items unlocked in-memory, zero writes to real save file).
- [ ] All `MatchController` sandbox hooks (forced AI abilities keeping active turn, Brass Bell turn skip, limbs, word override) verified in `tests/test_suite.gd`.
- [ ] `F1` drawer opens/closes cleanly only in Sandbox mode without leaking `A–Z` keypresses or breaking mouse capture, and `F2` repeats the last triggered action in first-person.
- [ ] Windows `.exe` and macOS Universal `.zip` export cleanly with headless CI green.

---

## Milestone `v0.3` — AI Overhaul, Expanded Cast & Spatial Audio/Voices

**Goal:** Make sitting across from AI opponents feel genuinely alive, funny, and unpredictable—with real deduction, real-time interruptions, 3D positional foley, and comedic voices.

### 1. Wire Missing AI Traits & Upgrade Deduction
- **AI Brass Bell Interrupts (`scripts/game_room.gd`, `scripts/ai/ai_brain.gd`):** Hook up `bell_interrupt_chance` from `ai_personalities.gd`. Give rivals a brief audible/visual wind-up (~0.8s bell lift) during high-tension turns (e.g., 4–5 limbs, or when you're about to solve) before ringing the bell to skip the active turn.
- **AI Cold Gambles:** Hook up `cold_gamble_chance` on Turn 1 of a round.
- **Pattern-Matching Deduction:** Replace `AIBrain.choose_letter`'s direct peek at `secret_word` and `should_attempt_solve`'s hardcoded `"CHICKEN"` guess with genuine candidate-word filtering against `WordBank` (matching revealed pattern, spaces, category, and unguessed letters), scaled by each personality's `letter_skill` and `word_solve_confidence` (plus funny plausible wrong guesses when overconfident or debuffed).
- **Multi-Round Grudges & Reactive Banter:** Track per-match grievance scores (who stole items, who hit with bricks/pans, who targeted them in betrayal) so rivals call out vendettas, react specifically to 5-limb panic, Loaded Dice flips, and frying-pan disarms.

### 2. Expand the AI Roster (5 → 8–10 Personalities)
- Grow `scripts/ai/ai_personalities.gd` from 5 to **8–10 distinct rivals** (e.g., adding archetypes like *The Hoarder* who loves Pickpocket Hook/items, *The Saboteur* who prioritizes Superglue/Ink/Voodoo, *The Executioner* who abuses Double Trouble, *The Coward* who spams Duct Tape/Brass Bell, *The Showoff* who hunts Cold Gambles).
- Give each new rival distinct behavioral weights, taunt pools, voice profile, and temporary procedural mask variants (upgraded to `.glb` models in `v0.4`).

### 3. Real Foley SFX, 3D Spatial Audio & Adaptive Music
- **Spatial Audio Architecture (`scripts/audio/sfx_library.gd`, `scripts/game_room.gd`):** Support `play_sfx_3d(key, world_pos, pitch, vol_db)` via `AudioStreamPlayer3D` anchored to seat tables, flying `ThrowableProp` impacts, `LetterBoard3D` key clacks, and the central `StickRagdoll`.
- **Crunchy Real / CC0 Foley Asset Swap:** Replace placeholder procedural sine/saw WAVs with curated/authored `.ogg`/`.wav` foley assets (heavy cast-iron clang, wet tomato splat, rubber chicken shriek, brick thud, typewriter clacks, creaking rope, trapdoor drop, candle puff, coin jingle, brass bell chime).
- **Dungeon Ambience & Adaptive Tension Music:** Add ambient room bed (water drips, flickering torch crackle, distant chains) and multi-layer dynamic music that smoothly brings in percussion/tension stems at 3, 4, and 5 limbs plus short win/loss/betrayal stingers.
- **Comedic Rival Voices:** Implement expressive gibberish-synth syllables or lo-fi TTS voice playback synced with `AIOpponentView.show_quip`, parameterized per rival (`voice_pitch`, cadence, distortion) so every seat has an unmistakable voice across the table.

### `v0.3` Verification Criteria
- [ ] AI rivals demonstrably trigger Brass Bell interrupts and Turn-1 Cold Gambles in playtests and automated tests.
- [ ] `AIBrain` uses pattern-matching deduction with zero hardcoded `"CHICKEN"` fallback; unit tests verify reasonable letter/solve accuracy across skill tiers.
- [ ] 8–10 distinct personalities spawn cleanly in Standard & Endless with no duplicate seats.
- [ ] Spatial audio pans accurately when looking Left/Right across seats; SFX/Music volume sliders control independent AudioServer buses (`Master`, `SFX`, `Music`, `Voice`).

---

## Milestone `v0.4` — Hybrid Lo-Fi PS1 Visuals & 3D Dungeon Hub

**Goal:** Elevate visual identity from primitive programmer shapes and flat 2D menus into a cohesive, gritty, screenshot-worthy PS1 dungeon aesthetic.

### 1. Hybrid Low-Poly `.glb` Asset Pipeline
- Establish `assets/models/` and `assets/textures/` conventions tuned for `dungeon_retro.gdshader` (crisp low-poly silhouettes, muted gritty palettes, vertex/color cohesion).
- **Hero Items & Throwables (`scripts/entities/prop_mesh_factory.gd`):** Replace primitive box/cylinder builds for all **11 base abilities + 8 base throwables** with recognizable low-poly `.glb` models (keeping clean fallback loading).
- **Expressive Rivals (`scripts/entities/ai_opponent_view.gd`):**
  - Low-poly `.glb` masks and cloaked busts for all 8–10 AI personalities.
  - Articulated arm/hand rigs so rivals physically lift telegraphed items, wind up throws, ring the Brass Bell, and recoil/slump dramatically on elimination.
  - Voice-reactive mask/jaw/head bobbing synced to `v0.3` comedic voice audio.
- **First-Person Presence & Central Gallows (`scripts/game_room.gd`, `scripts/entities/stick_ragdoll.gd`):**
  - Add a stylized first-person hand/sleeve holding picked-up throwables and animating throws.
  - Upgrade the hanging `StickRagdoll` silhouette (stitched sackcloth/wood puppet charm, expressive googly/X eyes on limb 6) and central pit architecture (hinged iron trapdoor grate that physically swings open on limb 6, overhead iron pulley & chains).

### 2. Dungeon Atmosphere & Lighting Polish
- Upgrade procedural surfaces in `scripts/entities/dungeon_textures.gd` with matching normal & roughness maps (damp cobblestone, mossy stone blocks, scarred oak, rusted iron).
- Add dungeon set dressing: hanging ceiling chains, iron wall sconces, barred alcoves, cobwebs, floating dust/ember particles, and flickering shadows.
- Add reactive room lighting moods: warm torchlight baseline → tense crimson shift on Double Trouble or 5 limbs → harsh spotlight drop when a player is eliminated.

### 3. Live 3D Backdrop Main Menu & 3D Black Market Counter
- **Live 3D Main Menu (`scenes/main_menu.tscn`, `scripts/ui/main_menu.gd`):** Render a live flickering 3D camera view of the dungeon table & swaying empty gallows behind a stylized, gritty dungeon-themed 2D menu overlay (custom typography, parchment/iron panels, smooth camera pan into seat on Play).
- **3D Black Market Counter (`scenes/store_screen.tscn`, `scripts/ui/store_screen.gd`):** Rebuild the store as a moody 3D back-room merchant table/shelf where every unlockable item physically sits under a hanging lantern; hovering/selecting an item focuses or rotates it with a crisp tooltip card and purchase SFX.
- **Minimal In-Game HUD (`scripts/game_room.gd`):** Trim top/bottom HUD clutter by leaning harder on the diegetic tabletop slate, physical life candles, overhead iron marquee, and brief stylized world/toast notifications.

### `v0.4` Verification Criteria
- [ ] All 19 base items/throwables and 8–10 rival masks render via low-poly `.glb` assets with cohesive retro shader styling and solid 60+ FPS performance.
- [ ] Trapdoor physically opens on limb 6 drop; rivals animate throws and item telegraphs with articulated arms.
- [ ] Main Menu displays live 3D dungeon scene; Black Market lets players inspect 3D items on the physical counter.
- [ ] `tests/verify_scenes.gd` and headless tests pass with all new assets loaded cleanly.

---

## Milestone `v0.5` — Supercharged Endless, Wave 2 Content, Word Packs & Cosmetics

**Goal:** Deliver deep solo replayability, a full content catalog built directly on the `v0.3–v0.4` pipelines, and meaningful long-term Rope Coin progression.

### 1. Supercharged Endless Mode (Dungeon Mutators & Curses)
- **Between-Wave Mutator Draft (`scripts/core/mutator_catalog.gd`, `scripts/core/match_controller.gd`):** Between Endless waves (e.g., starting Wave 2 and every 1–2 waves after), present a punchy draft of **2–3 Dungeon Mutators / House Rules** combining chaos twists with risk/reward payouts, such as:
  - *Short Fuse* (18s letter turns, +35% Rope Coins)
  - *Brick Rain* (All throwable slots filled with heavy Red Bricks/Cinderblocks)
  - *Vowel Tax* (Guessing a wrong vowel adds +2 limbs; correct vowels give +10 bonus coins)
  - *Silent Pit* (Ability items disabled for 1 round, +1 extra item granted next round)
  - *High Roller* (Cold Gamble pays 3× coins and removes 1 limb on any rival)
  - *Loose Rope* (Gallows starts at 1 limb, but Duct Tape spawns more often)
- Display active mutators cleanly on the tabletop slate / wall plaque and ensure every mutator executes deterministically through `MatchController`.

### 2. Wave 2 Items & Throwables
- Expand `ItemCatalog` and `ItemEffects` directly with `.glb` models, spatial foley, and `AIBrain` support:
  - **+4–6 New Ability Items** (e.g., *Chalk Eraser* to un-glue a key or cleanse debuffs, *Sabotage Swap* to trade a random item with a rival, *Hourglass* to halve the active rival's turn timer, *Bribe Pouch* to reveal the clue early, *Fake Clue / Decoy*, *Mirror Mask* to reflect the next targeted ability).
  - **+4–6 New Throwables** (e.g., *Stink Bomb* cloud obscuring a rival's turn, *Spring Boxing Glove* high-knockback comic punch, *Flashbang Lantern*, *Banana Peel*, *Bucket of Slop*, *Spiked Mace* ultra-heavy ragdoll whip).

### 3. Themed & Importable Custom Word Packs (`CustomWordSource`)
- **Swappable `WordSource` Architecture (`scripts/core/word_bank.gd` → `scripts/core/word_source.gd`):** Decouple `MatchController` from the single static list so any mix of built-in and custom packs can feed `pick_word(player_count)`.
- **Built-In Themed Packs:** Organize and expand built-in vocabulary into toggleable packs (e.g., *Dungeon Classic*, *Movies & Pop Culture*, *Sci-Fi & Eldritch*, *Food & Tavern*, *Chaos & Brainrot*).
- **Local Custom Word Pack Importer:** Allow players to drop `.json` or simple `.txt` word lists into `user://word_packs/` (with an in-game pack manager UI, validation errors, and pack toggles before launching Standard or Endless).

### 4. Black Market Pool Toggles, Cosmetics & Stats/Achievements
- **Toggleable Shared Table Pool (`scripts/core/save_manager.gd`, `scripts/ui/store_screen.gd`):** Let players toggle unlocked abilities and throwables ON/OFF in the Black Market so they can curate custom chaos pools without losing unlocks.
- **Cosmetic Rope Coin Sinks (Displayed on 3D Black Market Counter):**
  - *StickRagdoll Skins* (Burlap Classic, Skeleton, Jester Puppet, Iron Knight, Cardboard Cutout)
  - *Tabletop & Slate Themes* (Scarred Oak, Blood-Stained Velvet, Rusted Iron, Tavern Chalkboard)
  - *First-Person Glove / Hand Skins* (Bare Bandaged, Iron Gauntlets, Velvet Gambler Gloves, Skeleton Hands)
  - *Dungeon Room Flair* (Candle colors, Banner crests, Wall trophies)
- **Career Stats & Achievements Board (`scripts/core/stats_manager.gd`):** Persistent tracking (matches won, Endless high wave, best streak, Cold Gambles landed, bricks thrown, pans clanged, items stolen) plus **20–30 Milestone Achievements/Challenges** that award bonus Rope Coins and unlock special trophies on the dungeon wall.
- **Economy Pass:** Rebalance Rope Coin payouts across Standard, Endless waves/mutators, and Achievements so unlocking Wave 1 + Wave 2 items and cosmetics feels rewarding without tedious grinding.

### `v0.5` Verification Criteria
- [ ] Endless mutator drafts function deterministically, stack cleanly without softlocks, and have unit tests in `tests/test_suite.gd`.
- [ ] All Wave 2 abilities and throwables work for both human and AI, have `.glb` visuals + 3D foley, and are covered in `test_suite.gd`.
- [ ] Custom JSON/TXT word packs load, validate malformed entries gracefully, and play cleanly across 2–4 seats.
- [ ] Pool toggles, cosmetics, and stats/achievements persist reliably in `user://save_data.json` with backward-compatible migration from `v0.1` saves.

---

## Future Horizon (`v0.6+`) — Online Friendslop Multiplayer

*(High-level post-solo phase—intentionally deferred until `v0.5` solo is rock-solid. Detailed design will be finalized before starting `v0.6`.)*

- **`NetworkMatchDriver`:** Implement the networked counterpart to `LocalMatchDriver`, replicating `GameState` snapshots and routing `GameCommands` over authoritative Host RPCs.
- **Transport & Friend Lobbies:** Storefront-free friend connectivity (e.g., ENet direct IP / Tailscale / ZeroTier, or a lightweight WebRTC/relay room-code flow) supporting seamless Windows ↔ macOS cross-play in 2–4 player lobbies with optional AI backfill for empty seats.
- **Shared Lobby Pool & Custom Word Sync:** Host shares unlocked item pool (or lobby union) and selected Custom Word Packs automatically to joining friends, plus optional *"Player-as-Executioner"* mode where friends write secret words for the table.
- **Social Presence & Proximity/Spatial Voice:** Push-to-talk / open-mic 3D spatial voice chat (bundled with both Windows `.dll` and macOS universal `.dylib` binaries if using a native extension, or pure Godot audio capture/Opus) driving real-time mask/jaw movement, seated head-look replication (seeing friends turn to stare at you before throwing a brick), quick emotes/pointing, and **Eliminated Spectator Chaos** (dead friends heckling or lobbing harmless tomatoes/squeaky hammers from the shadows).
