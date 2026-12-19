# VoxelCraft medieval fantasy roadmap

**Setting** — A medieval fantasy frontier where the player can live as a craftsperson, farmer, trader, explorer or defender. A village should keep working when the player walks away. A missed ore delivery might delay a smith's order, leave the watch short of spearheads and create a job for the player.

**Status** — Planned work. Follow the linked GitHub issues for progress. The examples below are design proposals. Monsters, witches, sorcerers and magic belong in the core setting. Specific spells, factions and creatures below are proposed starting points.

## World and technology

- Use a fictional late-medieval countryside as a working reference. Travel follows footpaths, cart roads, rivers and bridges. A settlement's wealth shows in its roofs, defenses, clothing, tools and food.
- Start with hand tools, draft animals, charcoal, water power, rope, gears, bows and crossbows. Use trade, apprenticeships and reputation for progression. Keep essential survival skills accessible outside towns.
- Build the first playable settlement around a mill, smithy, market, inn, farms and watch post. Give it a name, local heraldry, a trade specialty and a need the player can address.
- Magic is part of daily life. An apothecary needs herbs, a sorcerer needs a focus, and guards may depend on a ward at the gate. Keep blacksmiths, scouts and healers useful alongside spellcasters. Give players practical, nonmagical ways to survive supernatural threats.
- Use gold and gems for jewelry, enchanted equipment and magical trade. Keep existing saves and item IDs compatible. Favor runes and mechanical devices for puzzles.
- Use wolves as wildlife with territorial behavior. Give human opponents motives and factions. A guard should distinguish an armed traveler from a raider attacking a villager.

## Parallel sound and music production

Use [the audio guide](AUDIO.md) and [ElevenLabs cue queue](audio-cues.csv) during every phase. Start the frontier theme and material impacts alongside crafting. Use [#37](https://github.com/Mike61704/GoDot/issues/37) to coordinate the final mix.

## Phase tracker

| Phase | Goal | GitHub |
|---|---|---|
| 1 | Crafting, smelting and storage | [#31](https://github.com/Mike61704/GoDot/issues/31) |
| 2 | Building blocks and functional interiors | [#32](https://github.com/Mike61704/GoDot/issues/32) |
| 3 | Health, mana, experience, combat and magic | [#33](https://github.com/Mike61704/GoDot/issues/33) |
| 4 | Water, lava, gravity and fire | [#34](https://github.com/Mike61704/GoDot/issues/34) |
| 5 | Biomes, resources and exploration | [#35](https://github.com/Mike61704/GoDot/issues/35) |
| 6 | Wildlife, farming, towns and enemies | [#36](https://github.com/Mike61704/GoDot/issues/36) |
| 7 | Audio, animation and environmental polish | [#37](https://github.com/Mike61704/GoDot/issues/37) |

The [item plan](ITEMS_PLAN.md) and [texture plan](TEXTURES_PLAN.md) describe the existing asset pipeline. A model or inventory icon alone does not mark a gameplay task complete. Existing swimming, weather, vegetation, mining and inventory systems are starting points.

## Phase 1 — Crafting, smelting and storage

Give a new Survival player a path from gathering wood to making an iron tool.

- [ ] Add a hand-crafting grid and recipe browser. Show ingredients, quantities, output, missing materials and what the player can make now.
- [ ] Model a crafting table, charcoal-fired furnace, bellows, anvil, chest and barrel. Give each its own interaction, inventory and saved state.
- [ ] Connect logs, planks, sticks, stone tools, ore drops, fuel, ingots and iron tools. Decide which ores drop materials directly. Keep block IDs distinct from inventory item IDs.
- [ ] Support fuel burn time, partial smelting, repairs, charcoal making and safe transfers. Preserve contents across unloads and return them once when storage breaks.
- [ ] Replace the automatic showcase kit in normal Survival with an intentional starting inventory. Keep Creative independent.

- [ ] Add an apothecary bench, cauldron, mortar, potion bottles and rune tools. Let witches brew remedies and poisons from gathered herbs. Let enchanters bind a gem to a crafted item with a visible cost and effect.

**Play check** — Start empty, make a pickaxe, mine iron, smelt it, craft an iron axe and store it. Reload during smelting and again after storage. Verify exact item counts.

## Phase 2 — Building blocks and functional interiors

Build with timber frames, wattle and daub, thatch, wooden shingles, limewash, dressed stone and iron fittings. Give the player and future town builders the same working construction pieces. Depends on Phase 1 for recipes and storage.

- [ ] Add stairs, slabs, fences, gates, doors, trapdoors, walls, ladders and leaded glass panes, shutters, roof ridges, beams, arches, palisades, portcullises and drawbridges. Make existing glass transparent and remove hidden faces between connected panes.
- [ ] Support rotation, upper and lower placement, connected shapes, collision, light transmission, opening and closing. Define how multi-block objects break.
- [ ] Add beds, tables, chairs, shelves, bookshelves, crates, signs, carpets, paintings, tapestries, heraldic banners and flowerpots. Support dyeable finishes.
- [ ] Add hanging and standing lanterns, candles and campfires. Add a hammer for construction and repair. Give beds, seats, doors and workstations interaction points NPCs can reach.

- [ ] Add witch cottages, sorcerer towers, alchemy shelves, spellbook stands, rune-carved doors and protective ward stones. Give players a physical way to disable or bypass magical locks.

**Play check** — Build a furnished house across a chunk boundary. Walk through its gate, climb the stairs, use its bed, look through the windows and reload with door states and furniture intact.

## Phase 3 — Health, experience and combat

Establish the rules shared by players, animals, guards and enemies before introducing populations.

#### Health and survival

- [ ] Track current and maximum health, hunger, breathing underwater, healing, temporary damage immunity and status effects. Show health, food, air and damage direction on the HUD.
- [ ] Apply damage from falls, drowning, attacks, fire and lava through one system. Respect armor, resistances and Creative immunity. Record cause of death.
- [ ] Give food nutrition and healing effects. Connect cooking to the furnace. Add death, item recovery, safe respawn and bed spawn points.

#### Experience and progression

- [ ] Award XP for mining, crafting, exploration, farming, helping townsfolk and combat. Credit the actual contributor once. Prevent repeat rewards from placing and mining the same ore or cycling a trade.
- [ ] Show level, XP earned and progress to the next level. Save progress per world. Define level rewards, the leveling curve, death penalties and Creative eligibility before balancing.
- [ ] Start with apprentice, journeyman and master ranks in trades such as smithing or carpentry. Keep essential survival recipes available from the start.

#### Equipment and combat

- [ ] Equip visible gambesons, mail, helmets and plate armor with protection and wear. Track durability per tool, repair costs, broken gear and remaining uses.
- [ ] Give swords reach, timing and hit feedback. Add bow draw, projectile flight, arrow recovery, shields, crossbows, spears and daggers. Share hit detection, blocking, knockback and cooldowns with Phase 6.

#### Mana, spells and imbued equipment

**First adventure** — A village witch teaches you Wisp Light before you enter a flooded mine. You can spend mana lighting the tunnels and freezing a crossing, or carry torches and save your energy for the wraith below. Bring a shard from the mine to the smith and choose whether to bind it to your staff or your pickaxe.

The numbers below are starting values for balance tests. Keep them in shared data so players, NPCs and enemies follow the same rules.

- [ ] Show health, mana and level progress together on the HUD, with distinct icons and optional numbers. Preview the selected spell's cost on the mana bar and show its remaining cooldown. Show casting time, range and resistances in the spellbook. Explain failed casts.
- [ ] Start with 100 mana. Recover 4 per second after three seconds without spending mana. A mana draught restores 30 with a shared 20-second potion cooldown. Cap recovery at maximum mana. An empty pool prevents casting and never drains health.
- [ ] Earn general XP for useful outcomes such as rescuing a wounded guard or cleansing a curse. Award credit once per objective. Casting repeatedly into empty space gives no XP. Offer level-up choices between vitality, increased mana and nonmagical skills.
- [ ] Learn spells from mentors, quest rewards and recovered grimoires. Prepare three in a spellbook. Equip a staff or wand, cycle prepared spells and hold then release to cast. Support rebinding and a cancel action. Keep mining, building and ordinary hotbar selection available.
- [ ] Check range, line of sight, valid targets, cooldown and available mana at release. Spend mana and start the cooldown exactly once on success. Canceling or being interrupted during preparation costs nothing. A released projectile that misses still costs mana.

| Starter spell | Mana | Cooldown | Effect and limits |
|---|---:|---:|---|
| Wisp Light | 10 | 2 s | A floating light follows the caster for 45 seconds. Recasting refreshes it. |
| Ember Bolt | 15 | 1 s | Launch a fire projectile. Rain weakens it and a shield can block it. |
| Frost Step | 20 | 5 s | Freeze a short path across water for 12 seconds. Warn before thawing and preserve later player edits. |
| Mend | 25 | 8 s | Heal yourself or one wounded ally. Reject full-health targets. |
| Aegis | 30 | 12 s | Absorb one frontal hit within four seconds. Flanking bypasses the ward. |
| Wither Hex | 20 | 10 s | Weaken one enemy for six seconds. A brewed antidote clears the effect. |
| Dispel | 20 | 6 s | Remove one hostile enchantment or interrupt a summoned creature. Respect protected town wards. |

#### Staves, wands and item abilities

- [ ] Model a two-handed staff and a one-handed wand with distinct grips, casting motions, sounds and readable spell effects. Let the player inspect a focus before equipping it. An ash staff can extend Wisp Light, a frost staff can widen the ice path and a duelist's wand can shorten Ember Bolt's windup.
- [ ] At a rune bench, combine a compatible item, a cut gem and a learned rune. Preview the exact ability, trigger, cost and cooldown before consuming materials. Start with one rune slot per item. Explain replacement and salvage rules before confirming.
- [ ] Store the rune, charges, cooldown and durability on each item instance. Keep differently imbued items separate. Moving, trading, dropping or reloading an item must never refill it or reset its cooldown.
- [ ] Give noncasters useful enchanted equipment. Passive effects and charged items work without a staff. Show charges separately from personal mana and allow a smith or enchanter to recharge items with gems.

| Imbued item | Trigger | Ability and tradeoff |
|---|---|---|
| Prospector's pickaxe | Activate | Spend one of three charges to hear a directional chime near ore. No automatic mining. |
| Lantern ring | Equip | Cast a faint glow at no mana cost while occupying a ring slot. |
| Ember blade | Land a hit | Spend one charge to ignite a target, with a five-second cooldown. The empty sword still deals physical damage. |
| Wayfarer's boots | Take a long fall | Spend 15 mana to soften the landing. Show a warning when mana is low. |
| Mirror shield | Time a block | Reflect a hostile spell once every 20 seconds. A reflected spell cannot bounce again. |

**Magic play check** — Learn a spell, equip a staff, cast until mana runs low, cancel a cast and recover. Verify that a spell costing 25 works at exactly 25 mana and fails at 24. Imbue one of two identical pickaxes, use a charge, trade it and reload. Only the enchanted pickaxe should carry two remaining charges. Complete the mine encounter again using torches, a bridge and a shield.

**Play check** — Survive a fall, eat, equip armor, block an attack, defeat a training target and level up. Die, respawn and reload. Confirm health, inventory, XP and durability follow the chosen rules.

## Phase 4 — Water, lava, gravity and fire

Extend the existing swimming and underwater systems. Use Phase 3 damage rules for hazards.

- [ ] Implement water sources, bounded flow, downhill spreading and waterfalls. Use flowing water to power mill wheels and sluice gates. Make empty and filled buckets collect and place fluids.
- [ ] Add lava, cooling and water contact reactions that can form stone or obsidian.
- [ ] Give sand and gravel gravity. Resolve landing, blocked cells, water interaction and player damage.
- [ ] Add flint and steel, ignition, fuel, fire spread, smoke and extinguishing by water or rain. Decide town and player build protection before enabling destructive spread.
- [ ] Queue updates across chunk boundaries with per-frame limits. Save unresolved changes safely.

- [ ] Define how spells interact with the world. Frost can temporarily freeze water, fire can ignite dry vegetation and rain can weaken flames. Restore temporary changes safely after saving. Respect town protections and player ownership.

**Play check** — Pour water downhill across a region border, redirect it, cool lava, collapse gravel and extinguish a fire. Reload mid-flow without duplication or runaway updates.

## Phase 5 — Biomes, resources and exploration

Make journeys worthwhile and provide habitat and settlement data for Phase 6. Keep generation repeatable for a given seed and generator version.

- [ ] Generate forests, plains, mountains, wetlands, deserts and snowy areas using elevation, temperature and moisture. Add rivers, lakes, waterfalls and cave formations.
- [ ] Add clay, mud, moss, snow, ice, bedrock, granite, marble, limestone, slate and deep stone. Add copper, emerald, silver, tin, crystals, glowing crystals, stalactites and stalagmites with regional or depth-based rarity.
- [ ] Extend the existing tree system with birch, pine, dark oak and cherry wood families, matching planks and saplings. Add mushrooms, bushes, vines and reeds.
- [ ] Generate abandoned mines, ruined keeps, roadside shrines, stone bridges, watchtowers and viable town sites. Expose water access, flat land, resources and danger to the settlement planner.
- [ ] Make maps reveal explored terrain and compasses indicate a destination. Add climbing ropes and fishing rods.

- [ ] Generate enchanted groves, haunted barrows, cursed marshes, witch huts, wizard towers, ruined sanctuaries and monster dens. Place magical herbs, relics and spell fragments near clues to their uses and dangers.

**Play check** — Explore two seeds, revisit a known landmark and cross old and new region borders. Verify repeatability, distinct habitats, ore distribution and preservation of saved builds.

## Phase 6 — Wildlife, farming, towns and enemies

Build four independently testable systems on shared movement, perception, health and persistence. Start with one farm and one village before scaling to many regions.

#### 6A · Wildlife and companions

| Animal | Everyday behavior | Player and ecosystem interactions |
|---|---|---|
| Birds | Flock, fly, perch, nest and roost | Scatter near danger and return to safe trees |
| Cows | Graze, herd, seek water and shelter | Feed, breed, milk and lead to pasture |
| Chickens | Peck, flock, lay eggs and return to coops | Collect eggs, feed and breed |
| Wolves | Patrol territory, hunt in packs and rest | Track prey, warn before attacking and retreat when hurt |
| Deer | Browse in herds and seek cover | Detect threats, flee together and return cautiously |
| Horses | Graze, roam and return to stables | Tame, saddle, ride, dismount and call |
| Dogs | Follow an owner, rest at home or patrol | Befriend, train, command to stay, follow or guard |

- [ ] Give every species distinct models, sizes, sounds, idle and movement animations, habitat rules, food, offspring and population limits. Keep wild wolves and domestic dogs behaviorally distinct.
- [ ] Implement walking, flying, swimming and mounted navigation. Detect cliffs, closed gates, flooding and blocked routes. Preserve named pets, ownership and mounts when regions unload.

**Play check** — Spook a herd, watch birds return to roost, lead livestock home, ride across a region border and recall a dog after reloading.

#### 6B · Farms and food

- [ ] Add farmland, irrigation, seeds, growth stages, harvesting, regrowth and crop failure. Start with wheat, barley, rye, carrots, turnips, peas, flax and orchard fruit. Reserve potatoes and pumpkins for an alternate crop set.
- [ ] Add hoes, watering cans, scythes and shears. Make bone meal accelerate growth. Connect eggs, meat, milk, crops and fish to cooking and trade.
- [ ] Let NPC farmers use the same fields, tools and storage rules as players.

**Play check** — Raise crops and livestock, cook a meal, sell surplus and verify the next harvest after leaving and returning.

#### 6C · Procedural towns, residents and guards

- [ ] Generate towns from the world seed. Include farming hamlets, river market towns, mining villages and fortified castle towns. Vary size, layout, building styles, occupations and local goods with terrain and resources. Reserve plots across region borders before construction. Avoid building over player edits.
- [ ] Connect homes, farms, wells, workshops, markets, inns, storage, gates, mills, guild halls, stables and guard posts with traversable roads. Assign each resident a stable identity, name, appearance, home and job.
- [ ] Separate personality from occupation. Combine traits such as cautious, curious, sociable, generous, industrious or short-tempered with needs, skills, relationships, memory and reputation. Reflect them in dialogue, prices, risk tolerance, work choices and reactions to the player.
- [ ] Give residents daily schedules for waking, eating, traveling, working, socializing and sleeping. Allow interruptions for danger, severe weather, shortages and requests. Resume or reassign unfinished work.
- [ ] Implement a shared job board, resource reservations, wages or barter, stock levels, demand, trading, requests and rewards. Use real materials and respect private property.
- [ ] Give guards shift rotations, patrol routes, gate checks, alarms, pursuit limits, ally recognition and a return to duty. Protect civilians, call reinforcements and distinguish accidental hits from persistent aggression.

- [ ] Give spellcasters homes, needs, allegiances and daily work. A village witch may forage at dawn, brew antidotes and trade at dusk. A court sorcerer may study, teach apprentices and renew gate wards. A hostile coven can bargain, curse or retaliate. Let reputation and individual motives determine who helps the player.

| Roles | Autonomous work and dependencies |
|---|---|
| Gatherers, foresters and miners | Find resources, harvest, replant and deliver wood, stone and ore |
| Farmers, herders and fishers | Tend fields, care for livestock and supply food |
| Haulers and storekeepers | Move reserved goods, record shortages and restock workshops |
| Builders and carpenters | Collect supplies, build in stages, repair damage and restore roads |
| Smiths and armorers | Request ore and fuel, smelt ingots, forge and repair equipment |
| Merchants and innkeepers | Open stalls, price goods, serve meals and offer lodging |
| Healers and herbalists | Gather herbs, treat injuries and respond to emergencies |
| Scouts, guards and captains | Report threats, organize patrols and defend gates |
| Reeves, guild masters and local lords | Prioritize repairs, assign public work and negotiate requests |

**Example day** — A timber bridge needs repairs before market day. A builder posts a timber request. A forester gathers logs and replants. A hauler delivers planks while a smith replaces a worn axe. A guard diverts travelers until the bridge opens. A cautious merchant waits at the inn while an adventurous trader seeks a detour.

**Play check** — Observe a full day without player instructions. Trace ore from mine to smith to guard. Block a road, remove a needed supply and trigger an alarm. Verify replanning, recovery, distinct personalities and persistent relationships after reloading.

#### 6D · Enemies and encounters

- [ ] Author enemy families with distinct silhouettes, sounds, movement and weaknesses. Start with a raider with an axe, a bandit archer, a mine outlaw, a hunting falcon trained by a hostile scout and an armored deserter. Expand to coordinated packs, elites, bosses such as a robber baron or siege captain, and regional variants.
- [ ] Use biome, depth, time, weather and local threat to choose encounters. Enforce population budgets, safe spawn distances, protected respawn areas and clear despawn rules.
- [ ] Implement sight, hearing, investigation, pursuit, searching, attack, retreat, regrouping and return to territory. Handle lost targets, blocked paths, doors, water, ledges and changing terrain.
- [ ] Telegraph strikes and ranged attacks. Define cooldowns, damage types, defenses, status effects, stagger, recovery windows and counterplay. Scale difficulty through behavior and composition as well as statistics.
- [ ] Define faction hostility, guard intervention, civilian evacuation, town raids, waves, victory, defeat and rebuilding. Prevent repeated raids from permanently disabling a settlement.
- [ ] Connect loot, XP, reputation, bounties and rare rewards. Persist important enemies, raid state and boss defeats. Ensure rewards cannot be collected twice.

#### Monster families and magical threats

| Family | Encounter and counterplay |
|---|---|
| Goblins and trolls | Goblins flank on forest roads. Trolls guard bridges and telegraph heavy strikes. Negotiate passage or dodge and counter. |
| Skeletons, revenants and wraiths | Patrol crypts after dark. Use light, blessed equipment or a ward to break their advantage. |
| Giant spiders and cave beasts | Ambush from tunnels. Spot webs, cut trapped allies free and use fire carefully. |
| Hostile witches and covens | Throw brews, lay traps and inflict curses. Interrupt rituals, bring antidotes or resolve the dispute through a quest. |
| Rogue sorcerers and necromancers | Raise barriers and summon minions. Break a focus, interrupt a cast or dispel the barrier. |
| Wyverns, dragons and ancient guardians | Defend rare lairs. Signal breath attacks and vulnerable phases through terrain, sound and animation. |

- [ ] Start with one village witch, one guard, a night patrol of skeletons and a rogue sorcerer. Test a town alarm, civilian shelter, a defensive ward and a player who wins without casting spells. Expand the roster after that encounter works.
- [ ] Define rival schools, covens and monster territories. Connect rumors, contracts, hunts, curses, cures and rare ingredients to town demand and faction standing.

**Play check** — Evade an enemy, interrupt a ranged attack, defend a town with guards and reload mid-raid. Test both outcomes, including civilian recovery, repair jobs and one-time rewards.

## Phase 7 — Audio, animation and environmental polish

Make actions, locations and danger readable through sound and motion. Add essential cues alongside each earlier system, then finish the complete mix here.

- [ ] Add material-specific footsteps, impacts, mining, placement, tool swings, doors, crafting, swimming and combat audio. Provide music, effects, ambience and UI volume controls.
- [ ] Use period instruments such as lutes, fiddles, pipes and frame drums. Layer forge hammers, market chatter, mill wheels, watch bells, wind, rivers, birds, forest, cave and town ambience by location, weather and time. Add directional enemy cues, guard alarms and distinct NPC voices or reactions.
- [ ] Extend moving clouds, rain and dynamic fog with thunder, lightning, snowfall, wind-driven grass, flowers and leaves. Add shelter-aware audio and weather transitions.
- [ ] Refine player, animal and NPC animation blending, visible equipment, work gestures, hit reactions, particles and accessible alternatives to flashes and sound-only cues.

- [ ] Create distinct monster calls, ritual chants, staff and wand animations, potion effects, glowing runes and spell impacts. Give each dangerous spell a readable windup, directional audio and a visual warning that remains visible in fog.

**Play check** — Walk from a forest through a busy town into a cave during a storm. Check transition quality, readable warnings, settings persistence and frame pacing at the busiest point.

## First town encounter — The failing ward

At dusk a protective stone cracks. The watch captain closes the gate, a witch asks for marsh herbs to treat the injured and the smith needs iron to replace the stone's casing. A sorcerer offers to restore the ward if someone holds off the skeletons. The player can fight, gather, craft or escort civilians. If the player leaves, residents still respond using available supplies. By morning the town should show the consequences in damaged buildings, depleted stores, relationships and repair schedules.

## Shared requirements

- Generate locations and initial populations from the world seed. Save changes separately for each world. Keep player edits, named residents, animals, inventories and unfinished work across upgrades.
- Simulate nearby characters in detail. Advance distant settlements using elapsed game time and bounded production. Never spend the same stock twice or spawn a second copy of a returning resident.
- Use stable IDs for actors, households, workplaces, jobs, factions and ownership. Give agents a fallback when a workplace, home, path or resource disappears.
- Test new and existing worlds, Survival and Creative, region boundaries, interrupted actions and save reloads. Record a reproducible seed, automated checks and in-game captures for visual work. Measure frame time with a busy settlement and active weather.

## First end-to-end milestone

Start a Survival world without a showcase kit. Gather wood, make tools, build a shelter and smelt iron. Use the iron to complete a smith's order in a generated hamlet. Earn XP, coin and trust, spend the night at the inn and return the next morning to see a guard carrying the equipment. Reload and confirm the order remains fulfilled and the reward was paid once.
