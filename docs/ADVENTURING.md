# Arms & Arcana

Creative → Gear exposes these 24 single items. Each has a mesh, pickup, held view and inventory sprite. They are visual assets only. No damage, blocking, shooting, spell effects, storage, consumption or recipes are registered here.

| IDs in order | Names |
| --- | --- |
| 562–567 | Ash Spear, Watch Halberd, War Hammer, Battle Axe, Rondel Dagger, Flanged Mace |
| 568–573 | Round Shield, Stag Shield, Kite Shield, Crossbow, Arrow Quiver, Trail Pack |
| 574–579 | Ember Staff, Frost Staff, Grove Staff, Healing Potion, Mana Potion, Antidote |
| 580–585 | Sun Codex, Moon Grimoire, Rune Blade, Ward Shield, Star Wand, Sun Pendant |

## Hermes handoff

After the asset and crafting branches land, start with the spear, dagger and round shield. Use the existing recipe registry, check collisions and inventory capacity, and test actual crafting and save/reload. Keep IDs and display properties stable. The gear category is for browsing. Neither category nor swing_pose grants combat abilities. Plan sound cues alongside the actual actions. This pack uses no ElevenLabs credits.

## Rebuild

Run python tools/adventuring.py with the same dependencies as tools/trades.py. Existing item records are preserved. Keep their pose metadata in sync with generator defaults. Socket coordinates use 32 design units per metre, Y up, Z toward the viewer. Held height is in metres. Pitch and yaw use degrees.

Import with Godot, run tests/adventure_review.gd with -- --icons to bake sprites, then reimport. Run python tools/verify.py blocks tools ui --visual. Inspect adventure.png, adventure_grip.png and adventure_hall.png under artifacts. The hall is a staged review scene.
