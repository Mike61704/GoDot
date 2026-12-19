"""Install local, branch-independent VoxelCraft guardrails in this clone."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
COMMIT = """#!/bin/sh
# VoxelCraft local guard v1
if test "$(git symbolic-ref -q HEAD)" = refs/heads/main; then
    echo "Main is for reviewed PRs. Create a dev/<task> branch first." >&2
    exit 1
fi
"""
PUSH = """#!/bin/sh
# VoxelCraft local guard v1
while read -r local_ref local_oid remote_ref remote_oid; do
    if test "$remote_ref" = refs/heads/main; then
        echo "Direct changes to main are blocked here. Push dev/<task> and use an approved GitHub PR." >&2
        exit 1
    fi
done
"""


def install():
    if subprocess.run(["git", "config", "--get", "core.hooksPath"], cwd=ROOT).returncode != 1:
        raise SystemExit("Existing hooks configuration. Integrate manually without replacing it.")
    folder = Path(subprocess.check_output(
        ["git", "rev-parse", "--path-format=absolute", "--git-path", "hooks"],
        cwd=ROOT, text=True).strip())
    folder.mkdir(exist_ok=True)
    files = {folder / "pre-commit": COMMIT, folder / "pre-merge-commit": COMMIT,
             folder / "pre-push": PUSH}
    for path, script in files.items():
        if path.is_symlink() or (path.exists() and path.read_bytes() != script.encode()):
            raise SystemExit(f"Existing hook left intact: {path}")
    for path, script in files.items():
        if not path.exists():
            with path.open("xb") as f:
                f.write(script.encode())
        path.chmod(0o755)
    print("GUARDS_OK", folder)


if __name__ == "__main__":
    install()
