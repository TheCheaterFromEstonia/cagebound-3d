"""Build a self-contained Windows x64 game with Godot 4.8 and its matching export template.

Run py tools/build_windows.py [output.exe]. Override GODOT_BIN or GODOT_WINDOWS_TEMPLATE
if the editor or the official release template is in a nonstandard location.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"
EDITOR = Path(os.getenv("GODOT_BIN", Path(os.environ["LOCALAPPDATA"]) /
                        "Programs/Godot/Godot_v4.8-stable_win64_console.exe"))
TEMPLATE = DIST / "templates/windows_release_x86_64.exe"
if not TEMPLATE.is_file():
    TEMPLATE = Path(os.environ["APPDATA"]) / "Godot/export_templates/4.8.stable" / TEMPLATE.name
TEMPLATE = Path(os.getenv("GODOT_WINDOWS_TEMPLATE", TEMPLATE)).resolve()

# Only copy runtime data. Keep notes, private decisions, tests and raw takes out.
FILES = """
Menu.tscn menu.gd fight_broadcast.gd fight_icons.gd fight_print.gdshader game_settings.gd frame_meter.gd Arena.tscn arena.gd build_tag.gd canvas_mat.gd career.gd circuit.gd press_room.gd career_content.gd career_hub.gd camp_drill.gd chain.gdshader
combat_debug.gd crowd.gd facial_damage.gdshader fight_audio.gd fight_fx.gd
fighter_art.gd fighter.gd footwork.gd fighter_fade.glb portrait.glb haircuts.glb kit.gdshader ground_game.gd ground_pose.gd takedown.gd
hud.gd scorebug.gd impact_debug.gd ko_fall.gd live_test.gd lower_body.gd lower_body.json
athlete.glb legs.glb mma_glove.glb opponent.gd rig_debug.gd rocked.gdshader spectators.gdshader striker.json strike_transfer.glb
venue.gd voice.gd harbor_hall.glb northstar_pavilion.glb apex_dome.glb
""".split()


def build(output):
    if output.suffix.lower() != ".exe" or not output.parent.is_dir():
        raise SystemExit("Specify an .exe in an existing directory")
    if output.resolve() in (TEMPLATE, EDITOR.resolve()):
        raise SystemExit("Refusing to overwrite the runtime or editor")
    if not EDITOR.is_file() or not TEMPLATE.is_file():
        raise SystemExit(f"Need Godot 4.8 at {EDITOR} and matching Windows template at {TEMPLATE}")
    sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    DIST.mkdir(exist_ok=True)
    (DIST / ".gdignore").touch()
    with tempfile.TemporaryDirectory(dir=DIST) as tmp:
        stage = Path(tmp) / "game"
        stage.mkdir()
        for name in FILES:
            shutil.copyfile(ROOT / name, stage / name)
            if name.endswith(".glb"):
                # Fighter meshes are decoded at runtime by GLTFDocument.
                (stage / (name + ".import")).write_text('[remap]\nimporter="keep"\n')
        (stage / "fonts").mkdir()
        for name in ("ChakraPetch-Bold.ttf", "ChakraPetch-Bold-OFL.txt"):
            shutil.copyfile(ROOT / "fonts" / name, stage / "fonts" / name)
        (stage / "fonts/ChakraPetch-Bold.ttf.import").write_text('[remap]\nimporter="keep"\n')
        # Only the three game renders used in the front end, never panel data.
        (stage / "board").mkdir()
        for art in ("blue", "red", "arena"):
            name = f"board/art-{art}.webp"
            shutil.copyfile(ROOT / name, stage / name)
            Path(str(stage / name) + ".import").write_text('[remap]\nimporter="keep"\n')
        for folder in ("audio/ringside", "audio/voices"):
            for source in (ROOT / folder).rglob("*"):
                if source.suffix.lower() not in (".wav", ".mp3"):
                    continue
                dest = stage / source.relative_to(ROOT)
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, dest)
                Path(str(dest) + ".import").write_text('[remap]\nimporter="keep"\n')
        settings = (ROOT / "project.godot").read_text(encoding="utf-8")
        (stage / "project.godot").write_text(
            settings + f'\n[build]\nrevision="{sha}"\n', encoding="utf-8")
        (stage / "export_presets.cfg").write_text(f'''[preset.0]
name="CAGEBOUND"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.glb,*.wav,*.mp3,*.json,*.webp,*.ttf,*.txt"
exclude_filter=""
script_export_mode=2

[preset.0.options]
custom_template/release="{TEMPLATE.as_posix()}"
binary_format/architecture="x86_64"
binary_format/embed_pck=true
debug/export_console_wrapper=0
application/modify_resources=false
''', encoding="utf-8")
        exe = Path(tmp) / "CAGEBOUND.exe"
        result = subprocess.run([str(EDITOR), "--headless", "--path", str(stage),
                                 "--export-release", "CAGEBOUND", str(exe)],
                                capture_output=True, text=True, errors="replace", timeout=120)
        log = result.stdout + result.stderr
        (DIST / "export.log").write_text(log, encoding="utf-8")
        if result.returncode or "ERROR:" in log or not exe.is_file() or exe.with_suffix(".pck").exists():
            raise SystemExit("Export failed. See dist/export.log\n" + log[-1200:])
        exe.replace(output)
        print(f"Built {output} from {sha[:7]}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, nargs="?", default=DIST / "CAGEBOUND.exe")
    build(parser.parse_args().output.resolve())
