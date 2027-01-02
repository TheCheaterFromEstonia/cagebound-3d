# Scrapbook Changelog

## [Unreleased]

### Added
- Host a private exhibition or join a friend using their Tailscale IPv4. The host resolves combat and scoring. Career mode remains offline.
- Both players can shoot, sprawl, counter transitions, compete for submissions and strike from a raised posture.

### Changed
- CAGEBOUND is now Scrapbook. Existing career slots and settings stay in their original directory.

## [0.1.0](https://github.com/TheCheaterFromEstonia/cagebound-3d/releases/tag/v0.1.0) - 2027-01-02

### Added
- Play the Godot edition on Windows x64 with a single [CAGEBOUND.exe](https://github.com/TheCheaterFromEstonia/cagebound-3d/releases/download/v0.1.0/CAGEBOUND.exe). Career autosaves stay in your Windows profile when you replace the game.
- Build a career across eight weight divisions. Train in live drills and sign with Northstar or Apex from Career Home.

### Changed
- Fighter ratings start near 60 on a 0–100 scale. Simulated training caps at 80. Reaching 99 requires perfect drills and wins in Apex.
- The ringside camera sits lower, follows exchanges and rises as the fight goes to the mat.
- Ground strikes require top position and an upright posture. Press **D**, wait for **POSTURED**, then throw a quick or power punch. Fatigue reduces speed and damage.
- Fighters underneath mount or in open guard brace their gloves against their temples. Hold **Shift** to tighten the guard.

### Fixed
- Aligned the kicking foot with the shin during head kicks and smoothed arm movement during takedowns.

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
