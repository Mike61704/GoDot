# 5.13 crafting and use audit

**711 distinct outputs can be made from the crafting menu.** The other 39 entries in the [750-item catalog](CRAFT_AUDIT_513.json) are instructions for obtaining something elsewhere. The furnace and Bloomery make real products, but their source cards cannot craft them. Counting all cards as recipes would also count hunting, digging and buying.

| What the player can do | Outputs by route |
|---|---|
| Craft in the menu | 616 by hand, 41 at a Crafting Table, 47 at a Smithing Anvil, 5 at a Market Stall, 2 at a Village Well |
| Process with fuel | 7 in a furnace, 4 in a Bloomery |
| Obtain from the world | 16 gather, 7 hunt, 5 trade guides |

## What to try

- **Wolf Armor (644):** Hand-craft one with 3 Leather and 2 Iron Ingots. Hunt cows or deer for leather. Make a furnace from 8 stone, turn logs into charcoal with separate fuel, then use 8 stone, 4 planks and 2 charcoal for a Bloomery. Smelt iron there. No town or anvil required. Get **Bone (312)** from a skeleton. Right-click a wild wolf with Bone, then right-click your tame wolf with the armor. It reduces incoming melee damage by up to 2, never below 1 damage. This is not a player armor slot.
- **Find both items:** Search `wolf` under All. In Creative, Bone lives in Supplies and Wolf Armor in Armor; the existing Gear tab is full. In crafting, the armor is in Outdoors and the Bone guide in Sources.
- **Horses:** Right-click a wild horse with a lasso and pull twice on green. Right-click the tame horse with feed or a saddle. Aim at the **post** with a lasso to hitch or release a nearby owned horse. Use **F** to ride. A rowboat still launches with **F** aimed at water. On touch, right-click means **Use**; F means **Interact**. The prompts follow the actual Interact binding.

### Stable props that now earn their space

Place the prop, select the indicated material, aim at the prop and press **F / Interact**. These are alternate conversions, not additional menu cards. The prop stays in place. Shift + Interact picks it up instead.

| Prop | Hold and spend in Survival | Receive | Why use it? |
|---|---|---|---|
| Horse Trough (625) | 1 Water Bucket (401) | 1 loose Water (5) + empty Bucket (400) | Reuse the well bucket; loose water works in the obsidian recipe. |
| Hay Rack (626) | 1 Hay Bale (539) | 2 Horse Feed (642) | Turn a stored bale into feed without gathering flowers. |
| Saddle Stand (627) | 2 Leather (311); also spend 2 Sticks (100) | 1 Saddle (640) | Save one hide per saddle compared with hand crafting. |

[Prop actions](../scripts/prop_use.gd) use the current four-block aim ray and the existing inventory save. No new station contents or save migration. The whole exchange rolls back if either product will not fit. Creative still requires selecting the material but does not spend it. Only successful exchanges request sound at the target: `water.splash`, `trail.lasso` (binding rustle), or `trail.saddle`, respectively. Hints, refusals and reloads are silent. The result is also shown as text. Listening review is separate from these checks.

## Primary use of the 711 menu outputs

Each output counts once. For example, a lantern is a light even though it can also be worn. These are gameplay classifications, not crafting tabs. A **craft shortcut** opens crafting but does not satisfy a different station's requirement. **Scenery** means the placed model has no dedicated action identified here; it can still provide cover, collision, decoration or a landmark. **Animated scenery** adds effects such as candles, smoke or flames, not necessarily illumination or cooking.

| Function | Count | Function | Count |
|---|---:|---|---:|
| scenery | 293 | construction | 230 |
| wearable | 24 | animated scenery | 17 |
| building block | 15 | gathering tool | 15 |
| held prop | 14 | material | 13 |
| melee | 12 | station | 10 |
| consumable | 9 | craft shortcut | 8 |
| moving mechanism | 7 | light | 6 |
| storage | 6 | spell | 6 |
| placeable ingredient | 5 | travel | 5 |
| terrain | 4 | archery | 3 |
| sleep and home | 3 | stable exchange | 3 |
| water handling | 2 | wolf care | 1 |

### Inert or misleading items

The **14 held props** have no dedicated player action or further crafting dependency in this audit. Avoid spending scarce materials on them for the following purposes:

- Flint and Steel (402) does not light a furnace; use fuel. Compass (403) and Map (404) are not needed to navigate. Bone Meal (406) does not fertilize plants. Wool Fleece (545) does not spin into yarn; use flax.
- Rolling Pin (552), Chopping Board (553), Sickle (554) and Hay Fork (555) give no cooking or harvest bonus. A first useful extension would be a bounded harvest action on ripe crops, not a blanket drop multiplier.
- Arrow Quiver (572) and Trail Pack (573) do not increase capacity. Antidote (579) is not a working cure. Windmill (631) and Millhouse (632) are held models, not working buildings. The component recipes are real; flour still comes from the Crafting Table.

Placed lookalikes are a separate problem. The stationary River Skiff (1180), Striped Sailboat (1181), Timber Raft (1182) and Canal Barge (1188) do not replace the Rowboat (643). The Minecart (639) is storage. A Brick Bread Oven (905) is a display; Bread Oven (549) cooks. The flickering Trail Cookpot (1153) does not cook. Prioritize explicit limitations in notes over implying that every display has a simulation.

## Method, limits and reproduction

[The audit](../tests/craft_audit513.gd) joins the live ordered recipes and source cards to `Items.catalog_ids()` by integer ID, not display name (loose and block ores can share a label). It checks unique coverage, recipe validation, non-block icons and a role and use for every output. It reads actual CraftPanel benefits with the default desktop binding; source-only entries also have a `source` guide. Functions use the station, mechanism, storage, equipment, spell, food, placement and effects registries plus explicit role mappings for special cases. This is not a playthrough of every object.

Reachability starts from the gather, hunt and trade cards and repeatedly adds products whose ingredients and required station are reachable. Processing also requires separate compatible fuel. **750/750** entries resolve; without trade cards, **743/750**, including **709/711 menu recipes**, resolve. The unresolved menu recipes are Apple Pie and Healing Potion. This conservative second pass omits alternate monster drops, loot, merchants and world shortcuts not represented by the source graph. It does not prove a resource is absent from a particular world or measure how long gathering takes.

The JSON array is sorted by ID. Filter `craft: true` for menu recipes only. For each `inputs` line, spend `count` across its allowed `ids`; `yield_count` is the batch output and `requires` is the station ID. `exchange` describes an additional placed-prop action. `without_trade` refers only to the graph above.

Run in the project with Godot 4.7.2 Mono and a disposable native Windows `APPDATA`. The first command only checks; the second deliberately regenerates the JSON after a reviewed change. Recheck the counts in this document after regenerating.

```sh
"$GODOT" --headless --script res://tests/craft_audit513.gd
"$GODOT" --headless --script res://tests/craft_audit513.gd -- --write-audit
```

For actual transactions run `recipes_test` (hand), `workshop56` (station payment and refusal), `travel_catalog` (armor recipe and Bone drop) and `prop_use_test` (placed props, remapped input, refusal, rollback, remount and disk reload) with the same `--headless --script res://tests/<name>.gd` form. `craft_benefits` checks touch and desktop controls. Run `travel_held513` windowed for the held comparison at `user://travel_held513.png`; `travel_icons` with `-- --wolf --icon` rebuilds only the Wolf Armor icon.
