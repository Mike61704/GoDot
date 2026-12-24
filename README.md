# VoxelCraft · The King's Highway

**A single-player medieval survival RPG in a world you can dig through, build on and ride across.** Leave the keep with a horse and a handful of supplies. Follow a merchant to the next settlement, mark a mineshaft on your atlas, or take the long way home with a wolf carrying your spoils.

[**Download the 5.16 playtest**](https://github.com/Mike61704/GoDot/releases/tag/v5.16.0-playtest) · [Illustrated fieldbook (offline HTML)](https://github.com/Mike61704/GoDot/releases/download/v5.16.0-playtest/VoxelCraft-Fieldbook.html) · [All releases](https://github.com/Mike61704/GoDot/releases) · [Trading guide](docs/SELLING_516.md) · [Roadmap](docs/ROADMAP.md)

![Horse and carriage crossing a river on the King's Highway](docs/gallery/coach.jpg)

## Play on your device

Choose a file under **Assets** on the release page, not the automatic source archives. No Godot installation is needed to play a build.

| Device | Download | Start |
| --- | --- | --- |
| Windows PC with an Intel or AMD processor | `VoxelCraft-Windows-x64.zip` | Extract the whole ZIP, then open `VoxelCraft.exe`. |
| Windows on Arm, including Snapdragon Surface | `VoxelCraft-Windows-ARM64.zip` | Extract first. Try `Compatibility.cmd` if the default renderer has trouble. |
| Android ARM64 | `VoxelCraft-5.16-Playtest-ARM64.apk` | Open the signed playtest APK on the device. Install over the previous playtest to keep its app data. |

**Before updating**, back up your saves. On Windows, copy `%APPDATA%\Godot\app_userdata\VoxelCraft\saves` while the game is closed. Worlds have editable names, but each seed still identifies one save. Choosing an existing seed resumes that world. Look under `guild_v1\seed_<number>` for its files.

## A first ride in 5.16

For the new roads, choose **a seed you haven't played** or travel beyond previously saved terrain. Old regions keep your buildings and their old bridges.

1. **Leave the south gate.** On a fresh `1337`, ride south from **X 128, Z 156**. The road steps down toward the river. Look for a short timber crossing near **128, 364**. Press **F3** for coordinates.
2. **Choose your route.** On fresh `885`, reach the hamlet near **X −112, Z 357** by riding west then south, or south then west. Elsewhere, roads favor dry land, skirt the sea and use short bridges over rivers. Some coastlines have no highway. Watch for fingerposts and lanterns at dusk.
3. **Meet the traffic.** A laden merchant might buy your loot. A horse-drawn coach, a walking family or a lone patrol may pass instead. On a fresh `1234`, look for the lantern wayhouse near **45, 85** and step inside when it rains.
4. **Bring the haul home.** Sell weapons to the blacksmith, gems to the Apothecary, or ordinary loot and crafted items to a general merchant. Unequip gear first. Items with individual wear or rune data stay out of bulk sales. Ordinary potions and axes stack again when moved back from chests.

[![Field guide: compare the old and new routes on seed 1337, then find a bridge, wayhouse or coach](artifacts/highway516-field-guide.png)](artifacts/highway516-field-guide.png)

## Life beyond the roads

| The guild | The homestead |
| --- | --- |
| ![Spell selection and training in the Grimoire](artifacts/arcana-grimoire.png) | ![A furnished hearth](artifacts/hearth.png) |
| Visit the Archmage in the east courtyard. Study **Conjuration, Binding, Restoration** or **Elements**. Train a longer-lasting cohort, conjure a bow, set a rune trap or heal your wolf. | Build in Survival or Creative. Work iron at the Bloomery, furnish a shelter and bind a bed or household chest as your home. The [craft audit](docs/CRAFT_AUDIT_513.md) maps 711 craftable outputs. |

- **Companions.** Buy tack at the stable or Paddock & Livestock. Tame a wild wolf with a bone, craft its armor, train it and open its pack. Wolves hunt wild prey. Spirits and wolves wander and pause independently when you stop, rather than circling as you turn the camera.
- **Expeditions.** Follow the compass to your pins and companions. Zoom out on the atlas to see explored regions. Find forgotten mines, forest witches and sealed vaults. Dungeon fights and bosses reward more experience than ordinary roadside fights.
- **Settlements.** Catch shopkeepers during their shifts, listen to a lesson in the guild and watch guards and mages defend the grounds. A merchant can buy an item without offering it for sale afterward.

## Controls

Press **Esc**, **Start** on a controller, or **Pause** on touch. The world stops. Choose **Settings** to change **Key bindings & Magic** or **HUD** without leaving your save. Esc backs out of a panel first; from the pause menu, Esc or **Resume** returns to play. Use **Save & Return to Title** to leave.

HUD sizes are saved for this device. Choose **Auto** or **75–200%** separately for compass and clock, player stats, minimap and hotbar. Sizes fit available space. Use **Reset all to Auto** for screen-based sizing. These settings are separate from 3D rendering resolution.

Default controls:

| Action | Keyboard & mouse | Gamepad |
| --- | --- | --- |
| Move / look | WASD / mouse | Left / right stick |
| Jump (including on horseback) / sprint | Space / hold Shift | A / hold L3 |
| Attack or mine / place or use held item | Left / right click | RT / LT |
| Talk, open, mount or dismount | F | X |
| Lasso, saddle, feed, hitch or use a bone | Aim and right-click | Aim and press LT |
| Eat, drink or nock | R | R3 |
| Inventory / crafting | E / C | Y / D-pad left |
| Character, skills and companion orders | K | D-pad right |
| World map | M | D-pad up |
| Summon / open Grimoire | V / P | Tap / hold D-pad down |

Hold **View/Select** for the controller guide. In menus, use the left stick as a pointer and A to click or drag. On touch, **Interact** corresponds to F, **Use** to right-click, and **Magic** opens the book. Shift-click a stack to transfer it between a chest and your pack, or tap it on touch.

## Run from source

Use **Godot 4.7.2 Mono**, GDScript and the Forward+ renderer. From the repository root, with the console executable on your path as `godot`:

```sh
godot --headless --path . --import
godot --path .
```

On Windows, [play.bat](play.bat) also launches the game if the engine path in [scripts/play.bat](scripts/play.bat) matches your installation. Export templates are only needed for packaging. Use disposable save data for tests.

For contributors: [project rules](AGENTS.md) · [verification and capture routes](docs/QUALITY.md) · [audio coverage](docs/AUDIO.md) · [asset licenses](LICENSES.md). The [roadmap](docs/ROADMAP.md) describes plans as well as playable features.
