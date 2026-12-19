"""Check VoxelCraft's staged snapshot. Never stage, commit, push or edit a save."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "work" / "quality"
ROUTES = {
    # Script names and the actual success markers printed by each harness.
    "blocks": ("texture_test:TEXTURE_OK tile_edges:TILES_OK mesher_test:MESHER_OK", "block_review"),
    "tools": ("arm_test:ARM_OK grip_test:GRIP_OK torch_probe:TORCH_PROBE_OK inventory_test:INV_OK", "tool_catalog grip_capture"),
    "mining": ("mining_probe:MINING_PROBE_RESULT mining_clock_test:HOLD_OK inventory_test:INV_OK", "mining_capture"),
    "world": ("worldgen_test:WORLDGEN_OK ore_test:ORE_OK garden_test:GARDEN_OK mesher_test:MESHER_OK leaf_probe:LEAFSOLID_OK", "grove_capture"),
    "sky": ("weather_test:WEATHER_OK fog_test:FOG_OK water_test:WATER_OK", "fog_capture"),
    "ui": ("menu_test:MENU_OK ui_test:UI_OK delete_world_test:DELETE_OK inventory_test:INV_OK", "menu_review"),
    "input": ("mouse_look_test:LOOK_OK water_test:WATER_OK ui_test:UI_OK", ""),
    "crafting": ("recipes_test:RECIPES_OK craft_test:CRAFT_OK", "craft_review craft_input"),
}
CAPTURES = {
    "block_review": "block_review", "tool_catalog": "tool_catalog",
    "grip_capture": "grip_00 grip_17", "mining_capture": "mining",
    "grove_capture": "grove", "fog_capture": "fog_sun fog_dawn fog_night fog_rain",
    "menu_review": "ui_title ui_worlds ui_graphics ui_keys ui_inventory ui_creative",
    "craft_review": "craft_review craft_review_denied craft_review_filter",
    "craft_input": "craft_input",
}

# Codex QA 12-19 audio policy: WASAPI boot failures are host state, not
# test failures — but they are NEVER folded into success. Every run
# whose log contains them is recorded here and the summary states, in
# plain text, that audio was not exercised.
_AUDIO_ENV = ("WASAPI: init_output_device error.",
              'Condition "hr != ((HRESULT)0x00000000)" is true. Returning: ERR_CANT_OPEN')
AUDIO_ENV_SEEN = []


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def engine():
    if os.environ.get("GODOT"):
        return Path(os.environ["GODOT"]).resolve(strict=True)
    base = Path.home() / "Tools" / "Godot"
    for suffix in ("_mono_win64", "_win64"):
        name = "Godot_v4.7.2-stable" + suffix
        path = base / name / (name + "_console.exe")
        if path.is_file():
            return path
    if shutil.which("godot"):
        return Path(shutil.which("godot"))
    raise RuntimeError("Set GODOT to the Godot 4.7.2 console executable.")


def inspect_log(text, marker, importing=False, name_hint=""):
    # This PC's Mono editor emits these diagnostics during import even on
    # clean main. Surface each explicitly. Never discount gameplay errors.
    known = (".NET Sdk not found. The required version is '10.0.15'.",
             'EditorSettings not instantiated yet when getting setting "export/android/shutdown_adb_on_exit".',
             "Cannot represent 0x9E3779B97F4A7C15 as a 64-bit signed integer, since the value is too large.",
             "Cannot represent 0xC2B2AE3D27D4EB4F as a 64-bit signed integer, since the value is too large.")
    # Host audio endpoint absent (Windows switched/muted the default
    # output): Godot's own driver init fails on EVERY boot while no
    # audio device exists. The repo has no audio code yet (integration
    # branch pending, docs/AUDIO.md), so these two exact lines are
    # machine state, never gameplay. Codex QA 12-19: they must stay
    # VISIBLE and must never read as "audio verified" — they are
    # printed AUDIO-ENV-ERR, recorded, and the run summary then
    # states audio was NOT exercised. They skip only the generic
    # ERROR fatality; every real marker still has to be earned.
    success = ""
    for line in text.splitlines():
        line = line.strip()
        if importing and line.startswith("ERROR: ") and line[7:] in known:
            print("BASELINE", line)
            continue
        if line.startswith("ERROR: ") and line[7:] in _AUDIO_ENV:
            print("AUDIO-ENV-ERR", line)
            AUDIO_ENV_SEEN.append(name_hint)
            continue
        if re.search(r"(^|\s)(ERROR:|FAIL:|[A-Z_]+_FAIL\b|[A-Z_]+_FAILED\b)", line):
            raise RuntimeError(line[:300])
        if marker and (line == marker or line.startswith(marker + " ")):
            success = line
    if marker and not success:
        raise RuntimeError("missing " + marker)
    return success


def run(exe, project, report, name, marker="", visual=False):
    log = report / (name + ".log")
    cmd = [str(exe), "--path", str(project), "--log-file", str(report / (name + ".engine.log"))]
    if not visual:
        cmd.append("--headless")
    if name == "import":
        cmd.append("--import")
    else:
        cmd += ["--fixed-fps", "60", "--script", "res://tests/" + name + ".gd"]
        if visual:
            cmd += ["--windowed", "--resolution", "1280x720"]
    print("RUN", name, flush=True)
    with log.open("wb") as f:
        result = subprocess.run(cmd, cwd=project, stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT,
                                # Cold .godot imports on a busy box measured 5min+
                                # (12-19: fresh worktree + 3 live games); the shared
                                # 240s budget flaked twice. Import gets 600s; every
                                # test/capture route keeps its 240s contract.
                                timeout=600 if name == "import" else 240,
                                env={k:v for k,v in os.environ.items() if k != "GRIP_FRAMES"})
    text = log.read_text(encoding="utf-8", errors="replace")
    if result.returncode:
        raise RuntimeError(f"{name} exited {result.returncode}. See {log}")
    line = inspect_log(text, marker, name == "import", name)
    if line:
        print(line[:180])
    if visual:
        for stem in CAPTURES[name].split():
            path = project / "artifacts" / (stem + ".png")
            if "CAPTURE_OK res://artifacts/" + path.name not in text or not path.is_file():
                raise RuntimeError("Missing capture " + path.name)
            with path.open("rb") as f:
                if f.read(8) != b"\x89PNG\r\n\x1a\n" or path.stat().st_size < 1024:
                    raise RuntimeError("Invalid capture " + path.name)
            shutil.copyfile(path, report / path.name)
            print("REVIEW", report / path.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("routes", nargs="+", choices=[*ROUTES, "all"])
    parser.add_argument("--visual", action="store_true", help="Render fresh PNGs for human or vision review")
    parser.add_argument("--check", action="store_true", help="Check that the same staged files passed this exact run")
    args = parser.parse_args()
    routes = sorted(ROUTES if "all" in args.routes else set(args.routes))
    tests = dict.fromkeys(t for r in routes for t in ROUTES[r][0].split())
    captures = dict.fromkeys(c for r in routes for c in ROUTES[r][1].split()) if args.visual else {}
    branch = git("branch", "--show-current")
    if not branch.startswith("dev/"):
        raise RuntimeError("Use a dev/<task> branch. Leave main for approved merges.")
    subprocess.run(["git","diff","--cached","--check"], cwd=ROOT, check=True)
    tree = git("write-tree")
    key = {"branch": branch, "tree": tree, "routes": routes, "visual": args.visual,
           "runner": hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
    receipt = OUT / "last-pass.json"
    if args.check:
        if not receipt.exists() or json.loads(receipt.read_text())["key"] != key:
            raise RuntimeError("No matching pass. Rerun without --check.")
        print("STAGED_OK", tree)
        return
    exe = engine()
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ".gdignore").touch()
    receipt.unlink(missing_ok=True)
    report = Path(tempfile.mkdtemp(prefix="run-", dir=OUT))
    print("STAGED TREE", tree, "\nLOGS", report, flush=True)
    with tempfile.TemporaryDirectory(dir=OUT, prefix="snapshot-") as temp:
        project = Path(temp)
        git("checkout-index", "--all", "--prefix=" + project.as_posix() + "/")
        if git("write-tree") != tree:
            raise RuntimeError("Index changed during checkout")
        # Godot's user:// otherwise points at the player's real settings and worlds.
        override = project / "override.cfg"
        if override.exists():
            raise RuntimeError("Unexpected override.cfg in staged project")
        override.write_text('[application]\nconfig/name="VoxelCraftQA-' + report.name + '"\nconfig/use_custom_user_dir=false\n')
        (project / "work").mkdir(exist_ok=True)
        (project / "work" / ".gdignore").touch()
        run(exe, project, report, "import")
        for spec in tests:
            name, marker = spec.split(":")
            marker = {"TORCH_PROBE_OK":"TORCH_PROBE OK",
                      "MINING_PROBE_RESULT":"MINING_PROBE_RESULT ok=true"}.get(marker, marker)
            run(exe, project, report, name, marker)
        for name in captures:
            for stem in CAPTURES[name].split():
                (project / "artifacts" / (stem + ".png")).unlink(missing_ok=True)
            run(exe, project, report, name, visual=True)
    if git("write-tree") != tree:
        raise RuntimeError("Index changed during verification")
    receipt.write_text(json.dumps({"key":key, "logs":str(report)}, indent=2))
    # Codex QA 12-19: the WASAPI lines above are tolerated ONLY as
    # host state. They never contribute to this pass; the summary says
    # so out loud on EVERY run either way (Qwen-critic: silence when
    # the device works would read like an audio pass).
    if AUDIO_ENV_SEEN:
        print("AUDIO-NOT-EXERCISED boot audio endpoint failed in runs: "
              + ", ".join(sorted(set(AUDIO_ENV_SEEN)))
              + "; audio features were NOT verified by this pass")
    else:
        print("AUDIO-NOT-EXERCISED no audio feature tests exist on this "
              "branch; VERIFY_OK makes no claim about audio")
    print("VERIFY_OK", tree, f"tests={len(tests)} captures={len(captures)}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
        sys.exit("VERIFY_FAIL " + str(exc))
