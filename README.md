# VoxelCraft (GoDot)

VoxelCraft is a streamed voxel sandbox built with Godot 4.7 and GDScript.
The planned medieval fantasy world brings together survival, trade and magic.
Townsfolk, guards, witches and sorcerers have daily lives of their own,
and monsters threaten the roads and settlements after dark.

**[Medieval fantasy roadmap and seven phase trackers](docs/ROADMAP.md)**

- [Health, mana, experience and combat](https://github.com/Mike61704/GoDot/issues/33)
- [Spellbook, staves and imbued items](docs/ROADMAP.md#mana-spells-and-imbued-equipment)
- [Wildlife, farming, autonomous towns, guards and enemies](https://github.com/Mike61704/GoDot/issues/36)

## PLAYING

Double-click **`play.bat`** in the repo root (the real script lives at
`scripts\play.bat`; both do the same thing). It launches the game with the
pinned Godot 4.7.2-mono engine console exe. If that engine is not at the
hard-coded path on your machine, edit the `GODOT=` line near the top of
`scripts\play.bat`. Equivalent command line:

```
"C:\Users\Mike6\Tools\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe" --path <this repo>
```

First launch imports assets once (~1 min), then a 1600x900 window opens
**already playing** — the mouse is captured from frame one.

### Controls

| Input | Action |
|---|---|
| WASD / arrow keys | walk (auto-steps up to 0.55 blocks) |
| mouse | look (captured on start) |
| **ESC** | release mouse; **left-click** grabs it again |
| space | jump |
| left click | break the block under the crosshair (5-block reach) |
| right click | place **stone** against the face you're aiming at |
| **F3** | debug panel: fps, position, region+seed, loaded/dirty/flushed region counts, worst-frame ms, aim target |
| window X / Alt+F4 | **saves your world, then quits** (edited regions flush to disk on the close notification) |

The translucent white box shows exactly which block your click will hit.

### World & saves

- World **seed 1337** (change in `scripts/world_config.gd`, `DEFAULT_SEED`).
- Terrain + textures are deterministic: the same seed builds the same world
  in any checkout of this repo.
- The world is infinite — regions stream in around the player (worst hitch
  budget 500 ms; F3 shows the live worst frame).
- Your dug/built edits persist per seed. Edited regions are written as
  `r_<x>_<z>.gdr` (GDR1 format) under Godot's user data dir:

```
%APPDATA%\Godot\app_userdata\VoxelCraft\saves\seed_1337\r_<x>_<z>.gdr
```

  Delete that folder to regenerate the world from the seed.

## Building / running from source

`play.bat` does exactly this (plus a one-time `--import`):

```
<godot 4.7.2 mono console exe> --headless --path <repo> --import    # once
<same exe> --path <repo>                                            # play
```

No export templates needed to play. `docs/M4_HANDOFF.md` maps the module
APIs; `docs/M3b_HANDOFF.md` / `docs/M3a` notes cover streaming internals.

## Verification gates (all headless unless stated)

Every milestone is pinned by committed test drivers; each prints an `*_OK`
line with machine-checkable numbers:

```
tests/smoke_test.gd            SMOKE_OK
tests/worldgen_test.gd         WORLDGEN_OK
tests/mesher_test.gd           MESHER_OK      (tri counts pinned)
tests/walk_test.gd             WALK_OK        (bit-identical positions)
tests/integration_test.gd      WORLD_OK / REACH_OK
tests/persist_test.gd          PERSIST_OK     (master 6936b538...)
tests/texture_test.gd          TEXTURE_OK     (atlas + grain gate)
tests/stream_test.gd           STREAM_OK      (run twice; master 6ca94490...)
tests/play_test.gd             INPUT_OK + HUD_OK + PLAY_FLUSH_OK /
                               PLAY_RELOAD_OK (run twice, M4 battery)
tests/capture_view.tscn        CAPTURE_OK     (windowed, 645ab564... pin)
tests/hud_capture.tscn         CAPTURE_OK     (windowed, HUD proof image)
tests/movie_walk.tscn          MOVIE_OK       (legacy 22 s driver)
tests/movie_m4.tscn            MOVIE_OK       (windowed, 30 s through M4 build)
```

Run e.g. `"<console exe>" --headless --path . --script res://tests/play_test.gd`.
The two-process gates (`play_test`, `stream_test`) prove quit-save round
trips: wipe their `res://cache/*` scratch dir, run once, run again — the
second process must reload edited regions from disk and print `disk>=1`.
