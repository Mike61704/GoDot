# GoDot — Agent Rules

Voxel game ("GoDot", Godot 4.7.2-stable .NET build). GDScript for gameplay/systems,
C# reserved for hot paths later. Config version 5, Forward+ renderer.

## Engine & commands

- Editor binary: `C:/Users/Mike6/Tools/Godot/Godot_v4.7.2-stable_mono_win64/Godot_v4.7.2-stable_mono_win64_console.exe`
- Import assets (run after adding/changing any resource):
  `<editor> --headless --path <repo> --import`
- Run a scene windowed: `<editor> --path <repo> --scene res://scenes/main.tscn`
- Run a headless test: `<editor> --headless --path <repo> --script res://tests/foo.gd`
  (test script extends SceneTree or MainLoop; `print()` output goes to stdout.)

## The Verify Loop (non-negotiable)

Every feature PR must be proven, not claimed:

1. headless import exits 0
2. relevant headless test prints its `*_OK` line
3. for visual work: windowed run with a script that calls
   `get_viewport().get_texture().get_image().save_png(...)`, commits the PNG into
   `artifacts/`, and prints `CAPTURE_OK <path>`
4. all of the above run from a fresh clone/worktree, not the author's dir

Never claim "renders correctly" without an attached capture.

## Conventions

- Scripts in `scripts/`, scenes in `scenes/`, tests in `tests/`, screenshots in `artifacts/`.
- Chunk = 16x16x16. Region = 16x16 chunks (256x256 columns). World height 64 for now.
- Block ids: `scripts/blocks.gd` is the single source of truth (enum + palette). Don't
  hardcode block ints elsewhere.
- Deterministic worldgen: seed passed explicitly, stored in region files. No time-based
  seeds in gameplay code.
- Do NOT edit `project.godot` main_scene or add autoloads without noting it in your PR —
  parallel branches will collide there.

## Git

- Work on a branch per task (the worktree flow gives you one). Never commit to main.
- Workers push their branch to `origin` when done. Do not merge, do not force-push.
- Keep commits focused; final commit message must include the test output line
  (e.g. `WORLDGEN_OK rows=128 ...`).

## Known gotchas

- `.godot/` is gitignored; a fresh worktree needs one `--import` pass before anything runs.
- Scene/script text files: keep `format=3` and unique `uid://` tags when hand-authoring .tscn.
- The first GPU enumerated is the 5060 Ti (display); Vulkan Forward+ is the render method —
  don't switch to GL Compatibility to "fix" headless.
