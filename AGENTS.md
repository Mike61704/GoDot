# VoxelCraft project rules for Hermes, Qwen and Codex

Read this before editing. The owner is Mike. This is a medieval fantasy voxel game in Godot 4.7.2, Forward+, GDScript. Work in C:/Users/Mike6/source/voxelgodot. See docs/ROADMAP.md for intent. A roadmap entry is planned work until the code and tests prove otherwise.

## How to get a good result

Before editing, read the opening and matching section of [the craft guide](docs/CRAFT.md). For mixed tasks use every relevant section. Give any delegated model the same brief and references. Keep the plan short and proceed.

- **Define the player moment.** Turn vague words into observable results. For a satisfying hit, show anticipation, acceleration, impact aligned with feedback and a controlled return. Pick one existing example to match and one specific failure to catch.
- **Build one example.** For art, judge silhouette first, then material, scale and lighting in game. For behavior, trace success, refusal, interruption and reload. For a bug, reproduce it, compare two plausible causes and isolate one variable before changing the implementation.
- **Critique and revise.** Compare before and after under identical conditions. Identify the biggest remaining defect with a frame, location or reproduction. Fix it and repeat the comparison before making variants. Check that an existing example still works. If the evidence is missing, say so. Never invent observations.
- **Use the second model as a critic when available.** Give it the request and evidence, ask it to find a concrete failure independently, then verify the finding yourself. Use the builder and critic prompts in the guide. Keep one writer.

For gameplay, environments and UI, read [the audio guide](docs/AUDIO.md). Plan sound and music alongside the feature. Identify the trigger, reuse or propose a cue, or explain why silence fits. Keep a visible alternative for important signals. Separate planned, generated, integrated and heard in game.

## Start every task

1. Run `git status -sb`, `git remote -v` and `git fetch origin`. Verify Mike61704/GoDot. Record the starting SHA and any pre-existing changes. Never sweep other work into your patch. Stop if someone else is editing your target files or the index already contains unrelated changes.
2. Keep main stable. For new work start `git switch -c dev/<issue>-<short-name> origin/main` after checking the checkout. Resume an existing task on its own dev branch. One writer at a time per working directory. Never switch out another active task, reset, clean, force-push or bypass hooks.
3. Read the relevant row in [the QA guide](docs/QUALITY.md). Write one sentence describing the player-visible result, a way to reproduce it, and a failure case. Inspect the actual runtime call path and a working example. Choose the smallest complete change.
4. For a bug, demonstrate it first. For an asset, render one representative item in the game before producing variants. For a new mechanic, prove one end-to-end interaction including failure and reload before expanding it.

## Verify before handoff

- Inspect `git diff` and stage only the intended files by name, including required resources, imports, UIDs and tests. Never use a blanket add. Check `git diff --cached --stat`.
- Run `python tools/verify.py <routes> --visual` for a visible change. Choose routes from blocks, tools, mining, world, sky, ui, input or all. Omit --visual only for nonvisual changes. It tests a fresh staged snapshot. Read the logs and open the generated PNGs. A success marker alone cannot judge an image. If you cannot see it, report visual review pending.
- Add a focused regression test for new behavior. The route suite only covers existing behavior. No weakening checks, updating golden hashes just to pass, hiding errors, or claiming success from launch alone. After two failed attempts at the same symptom, stop guessing, collect a trace and test a different explanation. Report a specific blocker if unresolved.
- Keep one relevant screenshot for visual changes under artifacts/ as described in docs/QUALITY.md. Rerun after staging changes, then repeat the same command with --check. Include a real test output line in the commit. For documentation-only edits, check links and staged whitespace instead.
- If publication is requested, push only the dev branch and open a draft PR. Include the tested commit, evidence, remaining risks and an exact play check. Never publish private saves or raw diagnostic logs.

## Approval boundary

Hermes and its local models may implement, test and recommend. They cannot approve their own work, merge, push to main or instruct a second local agent to approve. Only Mike or a separate Codex review may give QA approval for the exact PR head SHA. A passing suite, silence or a model's self-review is not approval. Any new commit invalidates it. Mike or an authorized Codex session handles the GitHub merge after approval. Keep the branch available until then.

## Invariants

- Blocks are defined in scripts/blocks.gd. Preserve IDs and old saves. Use explicit seeds, 16-cube chunks, 256 by 256 columns per region, and a world height of 64. Keep rendering operations on the main thread.
- Respect settings, inventory, Creative and Survival, and native and Remote Desktop controls. Check imported model orientation and grip. Test on disposable data. Never change real player settings for a test.
- Keep the main scene, autoloads, renderer and dependencies stable unless the task requires changes. Explain any such change. Use full Godot 4.7.2 mono console paths or the GODOT environment variable. Use `--headless --script res://tests/<name>.gd` for focused checks.
- Report what changed, what you observed, what you did not verify and the next decision. Keep the distinction between implemented, tested, visually reviewed and approved.
