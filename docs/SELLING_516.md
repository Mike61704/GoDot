# Selling in 5.16

Use **Sell** with the item in your pack. A shop can buy something it never puts on the counter. For example, one Emerald from a witch brings 50 gold at the Apothecary. Trying to buy it back there must fail, including after a reload. No new world or save conversion is needed.

| Buyer | Inventory IDs accepted | Of those, stocked here | What to bring |
|---|---:|---:|---|
| Blacksmith | 92 | 19 | All weapon, armor and tool tiers; bows, crossbows, arrows, quivers, shields, spellbooks, staves, wand, Rune Blade, accessories, Wolf Armor, tack and smithing supplies. |
| Healer (Apothecary) | 53 | 6 | Diamond, Diamond Ore, Diamond Block, Emerald, Redstone, both potions, Antidote, Bone, Bone Meal, brewing ingredients, flowers, fungi and crystal displays. Restore health remains a separate service. |
| Merchant | 750 | 26 | Every inventory ID, including all 711 hand and station recipes, kiln and Bloomery products, building pieces, dungeon treasure, animal and monster drops. |

The other buyers keep their old lists: Farmer 8, Innkeeper 7, Mage 12, Guard 9, Hunter 9 and Bard 5. Counts overlap across shops. [Retail data](../data/economy.json) is unchanged. Stocked sales replenish that shop; sale-only items never enter its stock or unlock a purchase. Trust increases once per completed transaction, not per item. The existing panel handles `trade.sell`, `trade.buy` or `ui.error` and visible feedback; the backend does not play a duplicate cue.

## What counts

- [Items](../scripts/items.gd) registers 37 blocks and 713 JSON items. None is a quest key or currency. Coin Chest and Inn Key Board are furnishings. The wallet, coin piles, claim flags, vault puzzle state, equipped gear and Creative picker shortcuts are not bag stacks. Air/service ID 0 and unknown IDs cannot be sold.
- `economy.sale_ids(inv,role)` returns unique integers: owned stock in shop order, then new matches in bag order. Partial lots can be shown; `trade` requires complete lots. `lot(id)` gives units; `price(shop,id,false)` gives gold **per lot**. Never infer purchase eligibility from a sell quote.
- The [transaction](../scripts/economy.gd) takes only plain stacks. A custom copy with wear, runes or other metadata cannot be reconstructed from the shop's numeric stock. It stays with the player even if it comes before a matching plain stack. Insufficient plain items cost nothing and grant no trust. Unequip an ordinary item to sell it.

## Price examples and limits

| Goods | Gold received |
|---|---:|
| Diamond or Diamond Ore / Emerald / Redstone | 100 / 50 / 6 each |
| Healing Potion / Mana Potion / Antidote | 15 / 15 / 8 each |
| Bone / Leather / Raw Pork / Copper Ingot | 2 / 5 / 4 / 4 each |
| Iron Pickaxe / Crossbow / Ember Staff / Rune Blade | 35 / 55 / 300 / 350 each |
| Arrows / Stone / Dirt | 3 per 5 / 1 per 5 / 1 per 10 |

See [sale-only prices and lots](../scripts/buyers516.gd). Common unlisted crafts pay 1 gold per lot. Split pieces generally sell by recipe yield; single-cobble slabs and trim need two batches. A reusable bucket and trough can gather water without buying materials, so loose water pays only 1 gold per 64. Actual hunt drops and the reliquary's Diamond Ore sell singly.

**Legacy balance exception.** Direct resale loses gold even at the maximum 10% discount. No new sale-only price breaks even or profits on the shop-funded paths tested. Seven existing payouts exceed the input cost through ordinary recipes. Two more do so with the copper byproduct from re-mining purchased iron ore. Preserving those prices, lots, recipes and transactions also preserves those margins. For example, five 5g Logs make 20 Planks, then four Wool Beds selling for 80g total. Removing this requires a separate pricing or recipe change.

| Existing output | Input cost per unit (gold, full batches) | Sale (gold) |
|---|---:|---:|
| Stone Bricks | 1.2 | 2 |
| Stick | 0.625 | 1 |
| Torch | 1.71875 | 2 |
| Wool Bed | 6.25 | 20 |
| Highback Chair | 3.75 | 6 |
| Trestle Table | 7.5 | 12 |
| Hay Bale | 2.5 | 3 |
| Iron Shovel | 21.375 | 25 |
| Iron Sword | 36.3125 | 45 |

[Mining](../scripts/world_root.gd) can convert one 17g ore block into loose iron **and** copper. The audit allocates 14g to iron and 3g to copper to avoid double-counting the input. Even without credit for any leftover copper, the Iron Sword inputs cost only 39.3125g. Copper Ore pays 2g and Copper Ingot 4g: selling the two metals alone after smelting no longer creates a margin.

## Reproduce

Run Godot 4.7.2 Mono in the project with a disposable native `APPDATA` and `--headless --fixed-fps 60 --script res://tests/<name>.gd --quit-after 3000`. Require the final marker and no script errors; an assertion can still exit with code 0.

- [buyers516_test](../tests/buyers516_test.gd): `BUYERS516_DISK_OK` — single Emerald, refusal and reload, mixed custom/plain/equipped copies, split stacks, arrows, shop order and the ten-ore-to-chestplate transaction.
- [buyers516_catalog](../tests/buyers516_catalog.gd): `BUYERS516_CATALOG_OK ids=750 recipes=711` and `BUYERS516_LOOT_OK kinds=29 drops=18 vault_seed=1337 mine=once` — list and commit each role/item sale, reject disallowed trades, check actual weapon and spell registries, exercise randomized hunt drops through a spoils pack, recover minecart ore, defeat a generated vault warden and sell the reliquary drop once.
- [buyers516_balance](../tests/buyers516_balance.gd): `BUYERS516_BALANCE_OK priced_paths=549` — compare trusted retail and stable costs with recipe chains, cheapest alternatives, yields, station jobs, kiln fuel, split ore and Bloomery batches. Treat trough water as free input. Reject any new break-even or better path, or a worse legacy margin. No assumption that a hunt-only ingredient can be purchased.
