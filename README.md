# Scrapbook

**A three-round MMA fight can turn on a single read.** Slip inside a kick, shoot for the legs, or make your opponent pay for dropping their guard. Build a fighter across eight weight divisions or jump straight into an exhibition.

[**Download CAGEBOUND v0.1.0 for Windows x64**](https://github.com/TheCheaterFromEstonia/cagebound-3d/releases/download/v0.1.0/CAGEBOUND.exe) · [Release notes](https://github.com/TheCheaterFromEstonia/cagebound-3d/releases/tag/v0.1.0) · [Changelog](CHANGELOG.md)

![Head kick at Harbor Fight League](screenshots/striking.png)

## Windows nightly launcher

Download **Play Scrapbook.cmd** once from the newest [nightly prerelease](https://github.com/TheCheaterFromEstonia/cagebound-3d/releases). Put it in a writable folder beside Scrapbook.exe or in an empty folder. Double-click the script each time you play. It checks the public release list, verifies the EXE against GitHub’s SHA-256 digest and replaces it only when needed. If the check or download fails, the existing game remains available. Launch the EXE directly to skip updates.

## Private 1v1 · 0.2 development build

The v0.1.0 download above is the previous single-player CAGEBOUND release. Both players need the same Scrapbook 0.2 build for multiplayer.

1. Connect both Windows PCs to Tailscale. The guest needs permission to reach the host on UDP 27420.
2. Open **Multiplayer → Host game** and use **Copy IP** to share the displayed Tailscale IPv4 address with your friend.
3. On the other PC, open **Multiplayer**, enter that address and choose **Join game**.

The first guest to connect takes the right corner. The host starts on the left and resolves all strikes, grappling exchanges and results. Three rounds run automatically. Press **Esc** to leave. There is no match pause. To rematch, host again.

Use the same controls as exhibition. Match the highlighted key to counter a transition. During a submission, the first correct input wins each exchange. A wrong input concedes it. Private bouts never affect career saves.

## From Harbor to Apex

Choose a style and start around 60 overall. Book a full camp or take a short-notice fight for a bigger payday. Two wins unlock Northstar Combat. Five open the door to Apex Championship. Sign on the Home dashboard when your contract and title commitments are clear.

| Run your career | Make the camp count |
| --- | --- |
| ![Career Home and promotion offers](screenshots/home.png) | ![Training options and coaching](screenshots/camp.png) |

Your overall comes from striking, grappling, takedowns and cardio. Simulated training tops out at 80. Earn 3/5 in live drills to keep improving, 4/5 from 90 and perfect scores from 95. Each point beyond 95 also needs another Apex win. Four Apex wins unlock the path to 99.

## On the mat

Win top position and press **D** to posture up. Wait for **POSTURED** before punching. Quick shots keep the pressure on. Power shots take longer to load, and tired fighters hit softer. From underneath, cover up or time an escape.

![Postured ground strike from mount](screenshots/mount.png)

## Controls

| Action | Input |
| --- | --- |
| Move · guard · target body | WASD · Shift · hold Space with a strike |
| Jab · cross | Left · right mouse |
| Hooks · kicks | Q / E · R / F |
| Head kick | Shift + F |
| Shoot · timed sprawl | T |
| Ground transitions · counter | Follow the displayed direction |
| Ground punches | Left mouse or J for quick · right mouse or K for power |
| Submission · show details | G · Tab |
| Pause | Esc |
| Combat debug panel | F3 · F4 slow motion · F5 freeze · F6 step |

## Play and save

Download **CAGEBOUND.exe** from Releases and run it on Windows x64. The game data is embedded. No installer, Godot editor or separate data pack is needed.

Career autosaves use three slots under `%APPDATA%\Godot\app_userdata\CAGEBOUND\careers`. Paste that path into File Explorer to back up your saves. Copy the whole folder, including backups, when moving to another PC. Replacing the EXE leaves your saves in place.

Single-player and private 1v1 · Keyboard and mouse · Built with Godot 4.8
