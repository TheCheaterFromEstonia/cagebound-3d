# Cagebound 3D

**Cagebound** is a browser-based 3D MMA fighting game (v0.0.7). Step into a fully 3D octagon built with Three.js, trade strikes at range and in the pocket, level-change for takedowns, defend sprawls, scramble on the ground, and finish fights by knockout or submission — all simulated with a custom fixed-timestep engine and rendered with smooth interpolated animation.

## Game modes

- **Career** — climb the promotion ladder from regional shows to the top card, bout by bout.
- **Exhibition** — pick an opponent and fight a one-off bout.
- **AI Showcase** — CPU-vs-CPU fights; sit back and watch the AI styles clash.
- **Heavy Bag Gym** — free training against the bag to lab your combinations.
- **Balance Lab & Benchmark** — tuning tools for strike/fighter stats and a GPU performance benchmark.

## Fighting

- **Striking:** jab, cross, hooks and kicks at different ranges, with counters, guard-breaking pressure and rocked states. Kicks deal damage and can finish fights, but they can't rock you.
- **Clinches & grappling:** takedowns with a timed sprawl skill-check on defense, ground-and-pound, positional passes and escapes, and submission attempts with their own timing windows.
- **AI opponents:** distinct fighting styles (pressure, counter-striker, kicker, grappler…) with stamina-aware behavior, including sustained blitz flurries that mix punches instead of repeating one strike.
- **Judging:** rounds are scored on weighted damage, volume, impact and counters, with per-judge styles — a dominant round can earn a 10–8 on a judge's card.
- **Knockouts:** articulated ragdoll falls with varied joint motion and fencing-response poses; the fighter's detailed head (face, hair, swelling, cuts) stays attached and correctly oriented through the whole collapse.

## Controls

| Input | Action |
| --- | --- |
| `W A S D` | Move |
| `Shift` (hold) | Block / defend |
| `J` or `LMB` | Jab |
| `K` or `RMB` | Cross |
| `Q` / `E` | Hooks |
| `R` / `F` | Kicks |
| `T` | Takedown / pass / escape (timed) |
| `G` | Submission attempt |
| `Esc` | Pause |

Mouse-only play is supported for punches; a keyboard-only mode is available in Settings.

## Tech stack

- **React 19 + TypeScript** (strict) with **Vite 8**
- **Three.js 0.187** — custom-built fighters, octagon, crowd and effects (no model assets)
- **Tailwind CSS 4**, **Motion**, **Lucide** icons
- Fixed 60 Hz simulation with render interpolation for smooth motion on high-refresh displays
- Broadcast-style HUD with a UFC-inspired scorebug (corner names, round, clock)

## Running locally

Requires Node.js (npm). From the repository root:

```bash
npm install     # install dependencies
npm run dev     # development server (http://localhost:3000)
npm run build   # production build into dist/
npm run preview # preview the production build
npm run lint    # typecheck (tsc --noEmit)
```

## Project structure

```
src/
  App.tsx            screens: menu, career, fight, lab, benchmark, settings
  components/        FightArena, FightHud, menus, results, settings
  game/
    engine.ts        core simulation: physics, combat, grappling, AI, scoring
    engine/          extracted engine modules (AI styles, stats, scoring, judging, interpolation)
    constants.ts     fighters, promotions, strike frame data, balance values
    fighterRig3d.ts  articulated 3D fighter rigs and pose/ragdoll sync
    scene3d.ts       octagon, crowd, lighting and effects
    ragdoll.ts       KO ragdoll simulation
  index.css          global styles
```

## Releases

Version history and detailed per-release changes live in [`CHANGELOG.md`](CHANGELOG.md). Each release is also published as a GitHub Release with a full source ZIP attached.

**Current version:** 0.0.7
