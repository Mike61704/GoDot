# VoxelCraft QA guide

Start Hermes in the project directory with a fresh conversation. Check that it can name the current branch, the relevant test route and the approval rule before it edits. If project context is disabled, explicitly ask it to read AGENTS.md. Use one task per dev branch.

## Decide what to test

Combine routes when a change crosses systems. Read the matching tests in tools/verify.py before choosing. Use all for shared infrastructure or uncertain impact.

| Route | Inspect first | Evidence a reviewer needs |
| --- | --- | --- |
| blocks | scripts/blocks.gd, atlas builder, mesh UVs | Tile the raw source 3 by 3. If the edges match there, isolate padding, UV rotation, filtering and lighting one at a time. Check near and distant grazing views at noon and dusk. Ore must share the surrounding stone base. Compare top, side, drop and icon. |
| tools | scripts/items.gd and scripts/arm_view.gd, existing pickaxe grip | Compare a new model against the pickaxe at game scale. Check fingers, grip, swing arc, contact, recovery and switching mid-swing in motion. Reuse the shared arm animation. Check icon and held model. |
| mining | mining clock and inventory tests | Compare dirt and stone by hand and with matching and wrong tools. Release early, change targets, hold through a break. Check cracks, small fragments and exactly one intended payout. |
| world | worldgen, ore and garden tests | Repeat one seed, compare another and cross a chunk edge. Check spawn safety, rarity by depth, saved edits after reload and growth across unload. Measure generation time before expanding density. |
| sky | fog, water and weather tests | Compare day, dusk, rain and night. Check foliage brightness against terrain, fog off and on, immersion, diving and resurfacing. |
| ui | menu tests and scripts/settings_store.gd | Inspect 577x360, 1280x720 and 1920x1080. Check focus, clipping, centering, cancel, rebind and reopen. Test deletion only on disposable worlds. |
| input | mouse look test and capture transitions | Rotate through two turns, alt-tab, reopen inventory and resume. Check for jumps or frozen look locally and via Remote Desktop. This route has no automatic camera capture. Record manual evidence. |

Keep the medieval fantasy silhouette readable at normal distance. Match nearby texel density, material wear and light response. Check scale against the player. Reject floating parts, painted highlights that glow at night and obvious repeated borders. For scenes use format 3 and unique UIDs. Keep GDScript for gameplay and Forward+ for rendering.

For a new system, write a small test in tests/ and register its success marker in tools/verify.py. For example, if a proposed staff costs 25 mana, test 24, 25, interruption, held input and reload. Verify one debit per completed cast and no free effect on failure. Specify cancellation behavior before coding. For an NPC, test a blocked path, an unavailable target, a changed schedule and unload during a job. Check that retries cannot duplicate resources. These are examples for future features.

## Prove the candidate

Use Python 3.11+ and the Godot 4.7.2 mono console executable. Set GODOT to its absolute path if needed. After staging only task files, a tool that also changes mining would use

    python tools/verify.py tools mining --visual
    python tools/verify.py tools mining --visual --check

The first command imports a fresh copy of the Git index with a separate Godot user directory. It runs the selected tests and windowed capture scripts. Open the PNGs in the printed work/quality/run-* folder. Baseline import diagnostics for the SDK, Android editor shutdown and two integer constants are reported separately. Investigate new errors. If the feature is missing from the images, extend the capture script. Check stills and play the interaction before judging motion.

Copy one reviewed image to a new artifacts/<task>-<view>.png and stage only that image with git add -f -- followed by its path. Rerun both commands after any staging change. The second command compares the local pass record to the branch, staged tree, runner and options. It cannot judge quality. Record VERIFY_OK in the commit and compare its tree to the output of git rev-parse HEAD^{tree} (quote 'HEAD^{tree}' in PowerShell).

## Divide the work

- Builder prompt for Qwen or Hermes: Read AGENTS.md. Give me the branch, one reference asset or code path, the likely failure, the chosen routes and a concrete acceptance test. Implement one example, run the checks and show evidence. Leave approval pending.
- Fresh reviewer prompt: Read the task and diff independently. Try to disprove the result with a boundary case. Inspect the actual captures and logs. Return defects by severity with file, reproduction and expected result. Identify missing evidence. Do not edit or approve.

## Release decision

Run python tools/install_guards.py once per clone and python -B tools/test_quality.py to test the guards in isolation. They reject ordinary main commits, merge commits and pushes targeting main. They cannot stop bypasses, local fast-forwards, other clones or GitHub edits. Do not give unattended workers merge credentials.

Open a draft PR from dev/<task> to main. Read the final diff against current main. If main changed in a related area, integrate on dev and retest. Mike or a separate Codex reviewer checks the evidence and play steps, then records **QA APPROVED <full commit SHA>** in chat or the PR only if satisfied. Missing evidence or unresolved defects keep it in draft. Any new head requires fresh review.

Only Mike or an authorized Codex session may mark it ready and merge. Verify the head again and use gh pr merge <number> --merge --match-head-commit <approved-SHA> if merge commits are enabled. Sync a clean local main with git pull --ff-only origin main. Never have Hermes perform the merge.
