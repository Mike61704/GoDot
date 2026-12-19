# VoxelCraft audio production

Sound and music run alongside every feature. Phase 7 is the final mix. Use [the cue list](audio-cues.csv) as the starting queue for ElevenLabs. Rows are proposals. No generated recordings or playback systems are implied. The existing menu synthesizes hover and click in scripts/menu.gd. Preserve these until replacements win a listening comparison.

## Each feature gets an audio decision

1. The feature author names the player action, the exact event confirming it, the source position and what the player must understand with sound muted. If an existing cue fits, reuse it. Silence is appropriate for frequent passive updates.
2. While gameplay takes shape, the sound designer prepares prompts and auditions candidates against a timed mock sequence. Use a separate branch and checkout for concurrent writers. With one checkout, prepare the briefs independently and serialize code changes. Agree on cue IDs first. Only the integration owner edits shared gameplay scripts.
3. Begin with one effect and one music excerpt. Use ElevenLabs Sound Effects for individual physical events and ambience, and ElevenLabs Music for original instrumental material. Keep prompts free of artist names and existing scores. Confirm the approved credit allowance before paid generation, record actual spend and stop at the limit. Never put account credentials in the repo, game client, prompts or logs.
4. Track each candidate by cue ID, take, exact prompt, settings, service, generation date, credit cost, source file and usage documentation. Keep rejected takes out of the game. Verify release rights for selected assets before shipping. Keep clean masters and export only approved takes into the project. Playback must work offline.
5. Attach a short in-game recording with the relevant action and a comparison against silence or the previous mix. A reviewer must hear it. A waveform, file import or passing test alone cannot establish timing or quality. Report listening pending if playback is unavailable.

## First session alongside crafting

Start with mine.stone.contact and music.frontier. Listen to the transient against the pickaxe contact and to the melody over repeated strikes. If the hit feels late, distinguish leading silence in the recording from a late trigger before moving animation timing. If the music masks the impact, simplify the arrangement or rebalance the mix. Approve the sound direction before generating variants.

Next, cut a short sequence of chopping wood, crafting planks, mining stone and lighting the furnace. A listener with eyes closed should distinguish impact, successful conversion and sustained furnace burn. Keep click feedback separate from successful crafting. A full inventory or failed recipe must never sound like a reward.

## Musical identity

Use a short rising fourth followed by a descending step as a proposed frontier motif. Let quiet exploration leave long spaces between statements. Revoice it on fiddle at the market, slow it on low strings outside a damaged ward and leave the final note unresolved during danger. Use sparse percussion so repeated tool sounds remain distinct. Let wind and birds carry stretches of travel without music. Audition transitions between neighboring locations and rapid border crossings before producing full tracks.

| Phase | Produce during development | Listen for |
| --- | --- | --- |
| 1 | Gathering, crafting, storage, furnace and the frontier motif | One result sound per transaction and no duplicate loops on reload |
| 2 | Wood and iron doors, mill wheel, hearth and inn variation | Sound comes from the correct room and stops when unloaded |
| 3 | Breath, injury, staff charge, release, spell failure and danger variation | Warning stays audible under combat and has a visible counterpart |
| 4 | Surface splash, underwater movement, lava and fire | Smooth transition at the waterline without rapid toggling |
| 5 | Forest, cave, wind, rain, thunder and sparse night music | Shelter changes the mix and rapid travel never stacks tracks |
| 6 | Animal calls, villagers at work, watch bells and market arrangement | Directional warnings survive a crowded town and distant actors stay quiet |
| 7 | Complete the mix across all systems | Walk forest to town to cave in a storm with independent volume settings |

## Godot integration brief

- Plan separate Music, Effects, Ambience and UI buses under Master. Persist sliders and mute through scripts/settings_store.gd. Verify mute survives reopening and restarting. Keep non-spatial UI and music separate from positional world sources.
- Route gameplay events to a shared cue lookup. For mining, inspect ArmSwing.struck and actual target validity. A swing in air gets no stone impact. Completion of a block break is distinct from contact. Prevent several identical transients landing on one frame.
- Use a small pool for repeated one-shots. Avoid immediate repeats when alternate takes exist. Use a single managed loop per active furnace and release it on extinguish, unload or scene exit. Restore current state without replaying past rewards.
- Check three consecutive loop boundaries, headphones and speakers, quiet and dense scenes, and a sustained mining session. Reject clipping, clicks, distracting repetition, abrupt transitions or masked warnings. Compare at matched loudness. Test rapid inputs, cancel, reload and mute with event counts plus a real listening pass.
- Add a focused automated test when implementing playback. Until a route exists, report the actual test command and result separately. Do not claim the existing visual suite tests audio.
