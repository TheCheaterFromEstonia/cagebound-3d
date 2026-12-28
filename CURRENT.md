# CAGEBOUND

Last reviewed 2026-12-28. Local branch `cagebound-godot` starts at web main `5102518`. Local milestones include the Godot prototype `1646515`, gameplay build tag `1680abb` and decision panel `67692f5`. Use `git log -1 --oneline` for current HEAD. GitHub upload blocked by approval review.

## Current goal
Collect feedback through [[DESIGN]]. Keep real gameplay testing pending until Valter returns. No release or merge. Verify boot, movement, joint direction, hook/kick contacts, defense, grappling, KO, fight flow, audio and HUD before asking for 0.1.0 approval.

## Evidence and outstanding issues
Godot MCP returned CAGEBOUND and Godot 4.8. Headless checks verified tag bounds at 640x360 through 3440x1440. Launcher test verified a decision write, reload and new frame discovery. Private headless browser rendered all four choice cards. Archived frames predate the current changes.

Crowd still uses the original tiny motion. The proposed spectator shader is unconnected. New ringside samples and rack are present, but reaction timing, body and mat routing and mix need work. Check ragdoll sliding and joint behavior in actual play. See [[ARCHITECTURE]].
