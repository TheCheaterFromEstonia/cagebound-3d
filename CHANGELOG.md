# Cagebound Changelog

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
