# CAGEBOUND file map

- Godot 4.8 starts at Arena.tscn and arena.gd. fighter.gd resolves timing and contact. opponent.gd controls AI. combat_debug.gd drives F3 inspection.
- fighter_art.gd, lower_body.gd, the JSON skins and GLBs draw the fighter. ko_fall.gd handles collapse. venue.gd and crowd.gd build the arena.
- fight_audio.gd caches raw PCM from audio/ringside. tools/prepare_ringside.py requires local original takes. voice.gd skips missing optional voice lines.
- hud.gd hosts build_tag.gd. project.godot stores the version. Git supplies the checked-out SHA at startup. check_tag.gd tests viewport placement headlessly.
- Swarm Board.cmd starts board/panel.py on loopback using Python 3. Run with --check for an isolated HTTP persistence test. board/astra.json holds the most recent task and UTC timestamp. Keep private feedback and frames under ignored board/private.
- During authorized visual work, refresh meaningful stages via verify.gd or poses.gd when visuals change. capture_frame.gd writes a digest and build beside the PNG. The panel checks the five named outputs every eight seconds while open, archives new images and skips duplicates. No desktop capture or model polling. Never run a visible game without authorization.
- The studio feed combines real renders, decisions, private preview images and updates from board/astra.json. Set its optional preview field to the current card ID during visual work. While open, the panel checks that card at most once per minute and captures changes using an isolated headless Brave profile. Omit preview when finished. To record a specific milestone with the panel running, use `py board/progress.py camera-1`. Previews omit private feedback.
