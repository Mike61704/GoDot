# How to make one good thing in VoxelCraft

Read the opening and the matching sections before editing. Use [the roadmap](ROADMAP.md) for the world and [the QA guide](QUALITY.md) for test commands. Examples here illustrate decisions. They do not authorize extra features.

## Start with the player

Write a short working brief. Fill it from the request and the actual game. Continue without waiting for approval unless a consequential choice cannot be resolved.

- **Moment** — What will someone see, do or feel in the first five seconds?
- **Reference** — Open the closest working example. Name one property to copy, one to improve and one thing that must stay unchanged.
- **Failure** — What would make this look cheap, feel wrong or lose player progress even if tests pass?
- **Proof** — Choose a repeatable scene, camera, seed or input sequence that exposes that failure. Capture the starting state before editing.

Example for a requested blacksmith's hammer: "A player can recognize the flat striking face and short peen from the hotbar and feel the head land at contact. Match the iron pickaxe's grip and metal finish. Keep shared swing timing. Reject if the head reads as an axe, the fingers slip, or the sound trails the hit. Compare the two tools at idle, contact and return against the same stone wall."

## Art direction

Build for a working late-medieval frontier. Start from how the object is made and used. A smith's hammer can have a wedged haft, a broad dark forged head and a narrow polished striking face. Put wear where hands grip and materials collide. A magical version might have a recessed rune that briefly lights when charged. Preserve an ordinary recognizable shape when the effect is off.

1. Sketch two distinct silhouettes in words. Choose by function and readability at actual screen size. Establish proportions against the player, nearby blocks and a similar item before adding detail.
2. Check the plain shape against a light sky and dark stone. If the tool, animal or building cannot be identified, change its proportions first. Extra surface noise will not rescue the outline.
3. Separate materials by how they reflect light, grain direction and construction. Follow the existing reference's scale and detail density. Avoid uniform scratches, identical bevels, glows on every edge and highlights painted into the base color.
4. Inspect the actual inventory slot, held view and world view where applicable. If any fails, fix the shared source or the specific presentation responsible. Avoid changing global lighting to flatter one model.

## Choose the failure you can observe

### Held tools and motion

Open [the tool lineup](../artifacts/tool_catalog.png), [idle](../artifacts/grip_00.png) and [a second pose](../artifacts/grip_17.png). These tracked examples show framing. Render the current build to confirm behavior.

- Trace [iron pickaxe data](../items/iron_pickaxe.json) through [Items](../scripts/items.gd) and [ArmView](../scripts/arm_view.gd). Check the snake_case model name and confirm the GLB loads. A fallback can look plausible and still hide a missing model.
- One tool floats or points backward? Check upright orientation, handle centered on X/Z, cutting end toward -X and the optional Grip marker inside the palm. Compare [the pickaxe model](../assets/models/iron_pickaxe.glb). Correct the asset before moving the shared camera or hand.
- Every tool feels weightless? Watch a full-speed loop, then step through anticipation, accelerating drive, contact, short recoil and relaxed recovery. Keep hand and handle on the same pivot. Use [ArmSwing](../scripts/arm_swing.gd) as the clock. At this revision struck crosses 0.285 s and tick returns completion at 0.35 s. Check sound, chips and the visible strike together. Avoid a second timer or awarding a block on every contact.
- Hold, release, swap and repeat. Compare a short and a long tool. Reject clipping through the camera, a wrist snapping at loop boundaries or a blade hiding the aiming point.

### Terrain, vegetation and lighting

Compare [blocks](../artifacts/block_review.png) and [a grove](../artifacts/grove.png). If a repeating line appears, freeze the camera and change one variable per comparison.

| Observation | Next experiment | Decision |
| --- | --- | --- |
| Bright grid in a 3 by 3 repeat of the source | Offset the tile by half its width and height with wrapping. Inspect the crossing and broad brightness bands. | Repair edge continuity and uneven lighting in the source. Check all material maps together. |
| Clean source, stretched strips on block edges | Compare a plain test grid on adjacent faces. Check UV endpoints, gutter sampling and rotation. | Fix the mapping if the grid stretches. Preserve good source art. |
| Only distant or oblique views show lines | Compare filtering and mip levels at the same camera angle. | Inspect adjacent atlas cells and padding. Restore normal rendering settings after diagnosis. |
| Straight joins disappear under flat lighting | Inspect normals, normal map orientation, ambient occlusion and per-face tint separately. | Correct the lighting input that reproduces the seam. |
| Flowers stay bright at night | Put one flower beside grass at noon, dusk and night. Compare shader lighting, emission, fog and vertex tint. | Match the terrain response while preserving alpha cutouts. |

Trace the active material first. [Opaque PBR](../scripts/textures_pbr.gd) currently uses 256 px interiors and 8 px gutters per side. Keep [the baker](../tools/bake_atlas.py) and runtime tile order aligned. [The 16 px atlas](../scripts/textures_atlas.gd) covers other paths including fallback. Check the actual [mesher](../scripts/mesher.gd). For ore, compare the exposed host rock directly to ordinary stone. For sand, inspect repeated directional ripples across a field even when every edge joins perfectly.

### Creatures, villagers and gameplay

For a new mechanic, define who owns the state, what triggers a change, what the player perceives, and what survives a reload. Trace one successful action, one refusal and one interruption. Add a test that would fail if the action ran twice. Avoid inventing a parallel inventory, clock or save format.

- **Wildlife** — Start with one species. A deer should read as a deer through leg length, neck posture, ears and gait. Check planted feet on slopes and turns at normal speed. Test an obstacle, a threat and a safe return to grazing. Reject skating, instant reversals and repeated path searches every frame.
- **Villagers** — Show personality through a choice. A cautious smith may wait for a guarded road while an impatient one seeks a nearer supplier. For a first delivery, trace one ore from stockpile to forge. Block the route, remove the destination and reload mid-job. Require a bounded retry, released reservations and conserved inventory. Show the player why the smith is waiting.
- **Magic and combat** — Make the warning, commitment, effect and recovery distinguishable. If a cast costs 25 mana, compare 24 and 25, interrupt before commitment, then hold input through recovery. Check resource totals, effect count and feedback. Keep enemy warnings readable without relying on color alone.
- **UI and controls** — Walk the task with keyboard and mouse. Check focus on open, escape, reopen and return to play. For erratic camera motion, record event source, focus and capture state around the first jump before touching sensitivity. Verify local and remote input separately.

## Use a second model well

Hermes owns integration. Give a builder only the requested slice, reference files, constraints, allowed edit scope and proof. Give a critic the original request, the diff, matched before/after images and test results before showing the builder's explanation. Keep the critic read-only. If only one model is available, repeat the review in a fresh context when possible.

**Builder prompt** — "Read AGENTS.md and the relevant CRAFT section. State the player moment, reference, likely failure and proof in four lines. Implement one working example. Compare it to the reference in game. Fix the largest visible or behavioral defect and repeat the same check. Return changed paths, evidence and remaining gaps."

**Critic prompt** — "Which specific detail would a player notice first? Point to the image region, frame, state transition or code line. Give one reproduction and the smallest experiment that separates two plausible causes. Rank defects by player impact. If evidence is missing, say exactly what view or test you need. Do not edit or grant QA approval."

**Useful criticism** — "In the contact frame there is daylight between the index finger and handle. Compare the idle frame and a known-good pickaxe at contact. If only the new tool slips, inspect its Grip transform. If both slip, trace the shared pivot."

Fix the highest-impact confirmed defect first. Repeat the same view or sequence and check a neighboring case for regressions. Preserve working details. If the evidence contradicts the diagnosis, change the diagnosis. Stop when the brief is satisfied. Report actual observations and unresolved checks separately. Never present a generated file, a passing test or a critic's opinion as proof that the player experience is good.
