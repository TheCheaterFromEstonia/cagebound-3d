# Scrapbook Changelog

## [Unreleased]

### Added
- Host a private exhibition or join a friend using their Tailscale IPv4. The host resolves combat and scoring. Career mode remains offline.
- Both players can shoot, sprawl, counter transitions, compete for submissions and strike from a raised posture.

### Changed
- CAGEBOUND is now Scrapbook. Existing career slots and settings stay in their original directory.

## [0.1.0](https://github.com/TheCheaterFromEstonia/cagebound-3d/releases/tag/v0.1.0) - 2027-01-02

CAGEBOUND moved to Godot on Windows. You can play a three-round exhibition or take a created fighter from Harbor Fight League to an Apex Championship title fight. This release covers the game from the first Godot fight prototype through the final fixes to ground defense. [1646515](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/16465153fd7c0c824f3e9667213fd6f286358959)

### Career, rankings and training

- **Create a fighter.** Pick one of six styles and six gyms, then choose a division from flyweight to heavyweight. Edit your fighter’s appearance and see the matchup on the pre-fight broadcast. [64e5557](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/64e5557c1b5098cec5b8b7b62ef7ee8ec722ce87) [c18f2a4](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/c18f2a420c0f2a9f77db0bae16619b19b408493f) [744b8e2](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/744b8e20f13f52cfb63f3e5b2d8a692b037d4bd1)
- **Follow 24 ranking ladders.** Each of the three promotions has eight divisions. Other fighters compete while you train. Follow the results in the feed, choose rivals and take part in media day. [3ea6337](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/3ea63376dba4b4f6c8433a4adbd80fa14b1580b7)
- **Choose your next fight.** Compare offers, take a full camp or accept a short-notice fight for a bigger payday. Fight for a ranking, earn a title shot and defend the belt. [64e5557](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/64e5557c1b5098cec5b8b7b62ef7ee8ec722ce87)
- **Sign with a bigger promotion.** Northstar Combat opens after two wins and Apex Championship after five. Once your contract and title commitments are clear, sign directly from Career Home. [4ccc048](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/4ccc0488289243c8ab7f619038bf5f6e633f22ae)
- **Train inside the cage.** Live striking, defense and footwork drills replace the timing bars. Practice takedown entries and guard passes against a partner, or use the open gym outside a booked camp. [56dd850](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/56dd850d2dc1fe1075b11489eb906a0a0f62c3b6) [b8b8d43](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/b8b8d4344556df723e09a23adf294469cff1e30f) [3ea6337](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/3ea63376dba4b4f6c8433a4adbd80fa14b1580b7)
- **Earn an elite rating.** Striking, grappling, takedowns and cardio now use a 0–100 scale. New fighters start around 60. Simulated training caps at 80. Live drills require 3/5 to progress beyond that, 4/5 from 90 and perfect scores from 95. Each point beyond 95 also takes another Apex win. [4ccc048](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/4ccc0488289243c8ab7f619038bf5f6e633f22ae)
- **Manage three careers.** Choose a save slot, resume a career, recover from a backup or delete a slot with confirmation. Older saves can be imported. [64e5557](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/64e5557c1b5098cec5b8b7b62ef7ee8ec722ce87) [c18f2a4](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/c18f2a420c0f2a9f77db0bae16619b19b408493f)

### Striking, defense and knockouts

- **Fight while moving.** Step into punches, aim kicks and keep moving through combinations. Contact checks follow the striking limb and moving target between frames, including strikes that start against the target’s surface. [1ccc72d](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/1ccc72db9071766bef73f2bd7221df0a41720a9a) [b0c3087](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/b0c308767b97b9fef9f2ba5bb3c6297869ae0055)
- **Chain punches.** Buffered jabs, crosses and hooks carry the outgoing glove movement, shoulder rotation and foot pivot into the next punch. Both fighters use the same combination system. [e3b0e94](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/e3b0e9463373671f44e1dc320412110259aa3ae7) [a927dcc](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/a927dcc716e9492580f7047e542c08e8e1afee07)
- **Jabs reach differently at each distance.** The lead shoulder rolls forward, the elbow extends with range and the wrist rises toward the head. A clean jab produces a sharper reaction than a crowded one. [4bdba95](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/4bdba95c9a283680401b5861acebbc3c88ec7e5f) [6929172](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/692917252a1bd7eaba66994a3d3a06708cb8ca7c)
- **The cross starts at the rear foot.** The planted pivot leads the shoulder, and the glove stays aligned through contact. Extension time dropped from 236 to 222 ms and base damage rose from 5.6 to 6. [a2fb343](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/a2fb3438df207f93d3c2b934d25c61b64e899b50) [f4d29ce](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/f4d29ce32c78deaf37b293be980d403ef6195611)
- **Footwork and kicks.** Longer directional steps plant the forefoot before weight transfers. Hooks stay level through the pivot. Teeps push harder, and the kicking foot stays aligned with the shin on head kicks. [84bdbcd](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/84bdbcdc835b58c80246aa5d87458063c65bafec) [a927dcc](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/a927dcc716e9492580f7047e542c08e8e1afee07) [c5431dd](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/c5431dd4d5f5ffc8d75f9002bc24fefe26dc839f) [48887ee](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/48887ee37e2ab9a7617e5dc973c4b04a696589fd)
- **Pressure and recovery.** CPU opponents vary how they enter punching range and can launch interruptible blitzes. Rebalanced stamina costs, health recovery and strike quality, and restored counters while rocked. [72cb276](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/72cb2762ba8197da62d4af83e15e46b757917b5b) [fe4e2ae](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/fe4e2ae14fad0f43dfaeb2d0b7abbc5bd71a928a)
- **Impact reactions.** Head recoil follows the impact. Knockout falls keep limbs separated and let the feet roll with the body. [1ccc72d](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/1ccc72db9071766bef73f2bd7221df0a41720a9a) [b0c3087](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/b0c308767b97b9fef9f2ba5bb3c6297869ae0055)
- **Standing controls.** Use the left and right mouse buttons for jab and cross. Hold Space to target the body or Shift with F for a head kick. J and K remain available on the ground. [02da86b](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/02da86b925ebe92016b9ab4f80c5a54d869a3bff) [48887ee](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/48887ee37e2ab9a7617e5dc973c4b04a696589fd)

### Wrestling, submissions and ground strikes

- **Double-leg takedowns.** Both fighters move through the entry, grip and seated landing together. A timed sprawl has its own recovery. The attacker’s gloves wrap around the thighs and clear the retreating knees. [5853f21](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/5853f21df6124d90fbb1b1c8501f4aba3381108d) [68d6d48](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/68d6d48e6a8859e15da9c3863fd29b107ec5bab3)
- **Six ground positions.** Work through closed guard, half guard, side control, mount, turtle and back control. Choose a pass, reverse the position, change posture or stand when the position allows. [98316b9](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/98316b9d7b2061f955e51e941360670055ef2527)
- **Reversals and back takes.** The fighters turn together during a reversal. The arm drag from guard now moves through a seated back take with its own animation. [2d736e9](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/2d736e97bc98a7d39d3ab6c01e4d48633ff24479) [559ca7d](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/559ca7df755a5ea9dc43cba3ffdb019f19869371)
- **Read and counter the opponent.** The HUD shows the direction needed to stop a transition. You have 1.5 seconds and one retry. Repeating the same move can give the CPU a read. [c3ac301](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/c3ac301c0cb46213de33d54abb3fafbe2a1579a6)
- **Four contested submissions.** Fight through successive steps of a triangle, kimura, arm triangle or rear naked choke. Each hold has its own attack and escape prompts. [2d736e9](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/2d736e97bc98a7d39d3ab6c01e4d48633ff24479)
- **Ground and pound requires posture.** Get on top, press **D** and wait for **POSTURED**. Throw a quick punch with left mouse or J, or load a heavier shot with right mouse or K. Fatigue slows the windup and reduces power. [c5431dd](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/c5431dd4d5f5ffc8d75f9002bc24fefe26dc839f) [177faf6](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/177faf6685bbbd5dcc98bf78a13495c89a56fc5b)
- **Protect your head.** The bottom fighter braces both gloves at the temples in mount and open guard. Hold **Shift** to pull the elbows inward. Fixed excessive wrist rotation, shoulder clipping and sudden arm movement during takedowns. [c10101f](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/c10101f8f4f30a634cf1b1bdd07d35071ffba9a3) [bb74fee](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/bb74fee66eae6b604cc24d7e5c18c20fbcdfb62c)

### Fighters, venues and broadcast

- **Fighter models.** Resculpted torsos and arms, narrowed shoulders and replaced the old leg and foot shapes with continuous skinned meshes. Fixed missing lower bodies in portraits. [530fe3e](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/530fe3ea24f3b0eec84876e641e2d4d11e52d69e) [b7d94d4](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/b7d94d4624115866e55a784aa9ac720701921d9e) [760bffd](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/760bffd060a9a0ca24b2ebcd1e6f001243f010c3)
- **Faces, hair and kits.** Added 16 haircuts and sponsor graphics. Reworked facial proportions, eyelids, beard shading, reaction blinks and cornrow fit. The middle part now has layered waves and asymmetric curls. [b8b8d43](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/b8b8d4344556df723e09a23adf294469cff1e30f) [ff44dc3](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/ff44dc3e55629cf6f6cd83f716e5544668365367) [6ce5b8f](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/6ce5b8f5cc77ea44570e80f1ccd02a320839fcf9)
- **Three home arenas.** Harbor, Northstar and Apex each have their own venue and crowd atmosphere. Fixed dark shadow stripes across fighters under the spotlights. [9e074da](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/9e074dac59d7a00123d2eb1884d7af30786a955c) [f0e64d5](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/f0e64d5822b65384e5921ac4c93ddfe2ea2ab856)
- **Ringside camera.** Lowered the angle to about 7.4° at striking range. The camera eases around stance changes, pulls back as fighters separate and rises over takedowns. [08e1e09](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/08e1e0905267bbcde37775b19fb6bc95f4de4be1)
- **Crowd and fight audio.** Four arena roars fade into one another as exchanges build and fights finish. Updated the ringside mix and punch feedback. [f26b84d](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/f26b84da2eb82b96378341722a2936ca7d5b73df) [8a5d22a](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/8a5d22acb239a796cdafc4a2a4ff5b6c031e7c5a) [4bdba95](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/4bdba95c9a283680401b5861acebbc3c88ec7e5f)
- **Fight broadcast.** The animated translucent clock shows the promotion, round and fighter names, with colors matched to the fighters’ shorts. Bundled the Chakra Petch typeface with the game. [66706dd](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/66706ddbf5beff4e18ca4c3cda7d134acd6b1f2e) [398ee3f](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/398ee3faefe7a1cdde0e4b331560b44ee97327bf) [8a5d22a](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/8a5d22acb239a796cdafc4a2a4ff5b6c031e7c5a)
- **Menus and navigation.** Added separate exhibition, career, settings and credits screens, illustrated menu tiles and editable portraits. Fixed keyboard focus and separated opponent names from ranks on offers. [620f381](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/620f3811a6b0ddfb2dec81001b931ba6bc36eed4) [744b8e2](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/744b8e20f13f52cfb63f3e5b2d8a692b037d4bd1) [398ee3f](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/398ee3faefe7a1cdde0e4b331560b44ee97327bf) [760bffd](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/760bffd060a9a0ca24b2ebcd1e6f001243f010c3)

### Windows build and diagnostics

- **Standalone Windows x64 build.** [Download CAGEBOUND.exe](https://github.com/TheCheaterFromEstonia/cagebound-3d/releases/download/v0.1.0/CAGEBOUND.exe). Game data is embedded in the executable. Replacing it leaves your careers in `%APPDATA%\Godot\app_userdata\CAGEBOUND\careers`. [90dfff8](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/90dfff856a99e888aae9cdcb06fa86a030c6bac9) [177faf6](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/177faf6685bbbd5dcc98bf78a13495c89a56fc5b)
- **Combat inspection.** Press **F3** in a fight to inspect contact and strike timing. The frame graph shows actual frame intervals, and the build label identifies the game version and Git revision. [1680abb](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/1680abb3460a0726e8d86b08e0b3d87dfa11f032) [c5431dd](https://github.com/TheCheaterFromEstonia/cagebound-3d/commit/c5431dd4d5f5ffc8d75f9002bc24fefe26dc839f)

[Controls and screenshots](https://github.com/TheCheaterFromEstonia/cagebound-3d/blob/v0.1.0/README.md) · [Full history from v0.0.7 to v0.1.0](https://github.com/TheCheaterFromEstonia/cagebound-3d/compare/v0.0.7...v0.1.0)

## [0.0.7] - 2026-12-15
### Added
- **Detailed KO Head Preservation & Stable Orientation** (`fighterRig3d.ts`): retain the detailed head mesh, facial features, hair, swelling and cuts throughout KO ragdolls; use an orthonormal-basis quaternion so the head follows the neck-to-head vector without Euler-angle flips.
- **More Articulated KO Collapses** (`ragdoll.ts`): varied joint velocities and occasional asymmetric fencing-response poses create less uniform head-impact knockouts.
### Fixed
- **HUD Alignment** (`FightHud.tsx`): bottom scorebug is viewport-centred at all breakpoints, and the red-corner fighter panel is anchored to the far right.
- **Kick Rock States** (`engine.ts`): kicks can no longer trigger rocked states for either fighter; kick damage and knockout eligibility remain intact.
- **AI Blitz Strike Variety** (`engine/aiStyles.ts`): blitz-specific selection now takes priority over guard-punish selection, preventing repetitive hook-only flurries against guarding opponents.

## [0.0.6] - 2026-12-15
### Added
- **UFC-Style Broadcast Scorebug** (`FightHud.tsx`): compact floating bottom scorebug with blue/red corner fighter names and round/clock readout (condensed display typography); top panels now show corner labels, pause/range/FPS retained top-centre, control hint moved left; heavy-bag mode gets a small training timer. Canvas untouched.
### Fixed
- **Limb & Shorts-Sleeve See-Through Rendering** (`fighterRig3d.ts`): corrected inward triangle winding in the downward-axis limb and shorts-sleeve geometry generators (arms/legs rendered see-through to interior joint spheres); outward normals restored, consistent with the torso fix in 0.0.5.
- **Judge 10-8 Damage Margin Is Now Judge-Specific** (`engine.ts`): the damage-based 10-8 now uses each judge's weighted damage margin (`dmgDiff × JUDGE_DAMAGE_WEIGHTS[j] ≥ 8`, ≥14 damage floor unchanged) instead of one shared raw margin for all three judges. Monte Carlo before/after: identical round cards 89.6% → 88.4% on broad stat distributions.
### Changed
- **AI Blitz Behaviour** (`engine.ts`): both AI paths now require at least 68 stamina to initiate a 3.5-second forward-pressure blitz, keep attacking while advancing, and cancel the sequence if stamina falls below 24 or the fighter is rocked/stunned.
- **Strike Damage Balance** (`engine/combat.ts`): reduced resolved damage from all strikes by 15%, including counter hits and blocked chip damage; posture damage and rock/KO trigger logic are unchanged.
- **Canvas Mat Micro-Fibre Texture** (`scene3d.ts`): replaced the repeating square grid with a deterministic seeded fine-fibre weave and a subtle cool blue-grey tint (`#c1c7d0`); all centre markings/branding retained.
### Refactored
- **Engine Judging Extraction** (`engine/judging.ts`): extracted pure decision-vote counting from the engine class without changing state mutation or vote semantics; the engine split remains an ongoing structural refactor.

## [0.0.5] - 2026-12-15
### Fixed
- **Pause Scene Rebuild** (`FightArena.tsx`): pausing no longer tears down and rebuilds the 3D scene — `isPaused` is mirrored into a ref, removed from the scene effect dependencies, and rendering is skipped while paused.
- **Torso See-Through Rendering** (`fighterRig3d.ts`): corrected inverted triangle winding in the sculpted torso, shorts-trunk, and waistband geometry generators. Fighters previously rendered see-through (camera saw the torso interior and joint spheres) because front faces were culled and normals pointed inward; winding and `computeVertexNormals()` now produce outward faces/normals.
- **KO / Hit-Flash White Wash** (`fighterRig3d.ts`): removed the full-body hit-flash emissive tint from the pose path (hit feedback now lives in the pose/reaction system) and clear emissive on ragdoll sync, so KO bodies cannot inherit a bright white tint.
### Added & Upgraded
- **Render Interpolation for High-Refresh Displays** (`engine/interpolation.ts`, `FightArena.tsx`): previous/current fixed-step simulation snapshots are blended by accumulator alpha (fighter/bag positions, yaw shortest-arc, continuous pose scalars, bag swing/spin); discrete states, ground transitions, and ragdoll/KO snap to current. The simulation itself remains fixed at 60 Hz (Balance Lab parity preserved); paused frames still skip rendering. Motion is now smooth on 320 Hz displays where the sim previously updated only every ~5th frame.
- **Fight HUD Isolation** (`FightHud.tsx`): HUD state and rendering moved out of `App`/canvas mount into a dedicated component, eliminating full-app re-renders at HUD refresh rate during fights. `bun.lock` removed; npm `package-lock.json` is canonical.
- **Behavior-Preserving Engine Split (first extractions)**: split the ~133 KB `engine.ts` monolith into `src/game/engine/aiStyles.ts` (AI profiles + tactical strike selection), `stats.ts`, `renderTypes.ts`, `scoring.ts` (round scoring), and `combat.ts` (shared strike-damage resolver; counter 1.24× and chip-damage parity verified).
- **Lighter Octagon Canvas** (`scene3d.ts`): fight mat changed from charcoal to a neutral light grey (`#c2c5ca`) with contrast-adjusted weave and markings for a cleaner broadcast look.
### Changed
- **Version 0.0.5**: `package.json` and `package-lock.json` bumped in sync; tagged `v0.0.5` with a GitHub Release and full source ZIP.

## [0.0.4] - 2026-12-14
### Added & Upgraded
- **Side Control Stance & Tutorial-Accurate Animated Ground Transitions**: Added `SIDE_CONTROL` (90° perpendicular chest-to-chest crossface/underhook & bottom forearm framing) and replaced instant ground snaps with ~0.78s multi-phase biomechanical transitions (`GUARD_WEDGE_PASS`, `KNEE_CUT_PASS`, `STEP_OVER_MOUNT`, `UPA_BRIDGE_ESCAPE`, `SHRIMP_GUARD_RECOVERY`, `KNEE_SHIELD_SHRIMP`, `TECHNICAL_STANDUP`, `SUBMISSION_ENTRY`).
- **3D Heavy Boxing Bag Gym (`HEAVY_BAG` mode)**: Playable octagon training mode with a multi-part hanging `RINGFUEL` leather heavy bag on a steel gantry, swivel, 4-link chain, harness straps, damped spherical pendulum + rotational spin + impact squash physics, 1-to-1 limb/bag capsule hit detection, and live Force (N), Peak Force, Swing Angle (°), Combo, and Reset Bag (`X`) telemetry.
- **Expanded Graphics & Display Settings (`SettingsPanel.tsx`)**: Added internal 3D Resolution Scale (`0.50×`, `0.75×`, `1.00× Native`, `1.25×`, `1.50×`) with live framebuffer `W×H px` readout, Dynamic Shadows toggle, MSAA toggle, Arena Crowd Density (`HIGH`/`LOW`), and Detailed Performance Telemetry HUD toggle.
- **Live Performance Metrics HUD & 10s 3D GPU Benchmark (`BenchmarkView.tsx`)**: Live FPS, 1% Low FPS, Frame Time (`ms`), Simulation Step (`ms`), SVG Frame-Time Sparkline, Draw Calls, Triangles, Geometries/Textures, Resolution, and GPU Adapter telemetry — plus an interactive 10-second automated 3D octagon + ground-transition benchmark pass.

## [0.0.3] - 2026-12-14
### Fixed & Added
- **Shared 3D Anatomical Kinematics (`kinematics3d.ts`)**: Corrected Left/Lead (`+X`) vs. Right/Rear (`-X`) shoulder/hip polarity and `YXZ` Euler joint order across both Three.js rigs and world-space strike collision (`computeStrikeContactWorld3D`). Hooks now swing horizontally with 90° bent elbows at jaw height, front kicks chamber before snapping, and roundhouse kicks pivot the hip and whip the shin cleanly across rib/head height.
- **1-to-1 Limb & Hitbox Sync**: Every strike hitbox now reads the exact world-space glove or kicking shin/foot position computed from the active 3D skeleton pose.
- **Symmetrical Style Parity (~50/50 Balance)**: Unified AI movement speed, stamina regeneration, reaction delays, and frame data across both corners; introduced pure stylistic weights (`BALANCED`, `PRESSURE_BOXER`, `COUNTER_STRIKER`, `KICK_SPECIALIST`, `JAB_HEAVY`, `GRAPPLER`) plus 4th exhibition fighter **Dante Vega** (Submission grappler).
- **4 Distinct Ground Poses + Interactive Timing Skill-Check + Submissions**: Separated 3D poses for `CLOSED_GUARD` (locked waist guard), `HALF_GUARD` (side-hip knee-shield + lateral crossface), `MOUNT` (flat supine + upright straddle), and `SUBMISSION` (perpendicular armbar/triangle lock). Replaced ambiguous `T` mashing with a sweeping cursor & green sweet-spot skill-check bar (`[T]` inside zone to advance/escape; spamming off-timing costs stamina) and added `[G]` Submission locks with tap-out / escape finishes.
- **Balance Lab v0.0.3**: Separated 40-bout benchmarks into **Style Matchups (~50/50 Parity)** and **Mechanics Exploit Audits**, tracking KO, Submission, and Decision rates.

## [0.0.2] - 2026-12-14
### Added / Reworked
- Full **Three.js WebGL2 3D Engine** with octagonal cage, chain-link fence panels, corner pads, procedural `RINGFUEL` canvas mat, overhead lighting truss, volumetric cones, and reactive `InstancedMesh` two-tier crowd.
- **Articulated 15-Part PBR Fighter Rigs** (`fighterRig3d.ts`) with corner-color waistbands, 5 hair styles, progressive facial swelling/cuts, and optional 3D hitbox wireframes.
- **Full 3D XZ Circling & Dynamic Broadcast Camera** (`W/A/S/D` camera-relative circling, `Shift` block, `T` takedown).
- **Canonical Reach & Frame Table** shared 1-to-1 across 3D animations, AI spacing, and 3D world-space contact spheres vs. head/torso hurtboxes.
- **Tactical 6-State MMA AI** (`FOOTSIES`, `ANGLE`, `POCKET`, `RESET`, `SHELL`, `GROUND`) with 2-strike combos and anti-turtle hooks/kicks/takedowns.
- **Guard Posture & Guard Break System** (`0–100`) so permanent blocking drains posture and opens a 1.15s Guard Break stun; jabs nerfed into setup strikes that cannot rock.
- **Foundational Ground Grappling** (`CLOSED_GUARD`, `HALF_GUARD`, `MOUNT`) with Ground-and-Pound, advances, escapes, and referee stand-ups.
- **3D 15-Joint Verlet KO Ragdoll** (`ragdoll.ts`) with floor friction and octagonal containment.
- **Combat Balance Lab** (`BalanceLab.tsx`) running 20-bout headless AI-vs-AI verification suites.

## [0.0.1] - 2026-12-14
### Baseline
- Initial Cagebound Fight-Night browser prototype (2D Canvas, career mode, ABC 10-point-must judging, procedural Web Audio SFX).
