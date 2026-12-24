"""Run the gameplay regression in a temporary Defold project with Bob and dmengine."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--bob", required=True, help="Bob executable or wrapper")
parser.add_argument("--engine", required=True, help="Desktop dmengine executable")
parser.add_argument("--platform", default="arm64-macos")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
    project = Path(tmp)
    for name in ("src", "assets", "main", "input"):
        shutil.copytree(root / name, project / name)
    shutil.copy2(root / "game.project", project)
    gui = project / "main/hud.gui_script"
    gui.write_text(gui.read_text().replace('sys.get_save_file("quintessence", "wizard")',
                                          '"wizard-smoke.sav"'))
    with (project / "main/game.script").open("a") as script:
        script.write("\n" + (root / "tools/progression_smoke.lua").read_text())
    subprocess.run([args.bob, "--archive", "--platform", args.platform, "build"],
                   cwd=project, check=True)
    result = subprocess.run([args.engine, "build/default/game.projectc",
                             "--config=quintessence.self_checks=1"], cwd=project,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            timeout=90, text=True)
    print(result.stdout)
    result.check_returncode()
    if ("PROGRESSION SMOKE PASSED" not in result.stdout or
            any(s in result.stdout for s in ("FAIL  ", "ERROR:", "SKILL DATA PROBLEM"))):
        raise SystemExit("Defold reported a regression")
