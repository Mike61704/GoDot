# Gold and trade

Use Survival for balance testing. You begin with zero coins. The wallet appears in the HUD and backpack. Walk up to an awake resident and press Interact (F) to pause and trade. Escape or Interact closes the panel. Sell logs to a merchant for 2 gold each. The blacksmith pays 25 for a gold ore block or raw gold ore and 40 for an ingot. At base prices ten gold ore buy one iron chestplate. Smelting recipes are independent of shop prices.

A quantity is shown in units. For bulk goods the price in the list covers the indicated lot. The controls change quantity one lot at a time. Selling adds stock, buying consumes stock, and a new day resets stock. Trust is personal to each resident. Three successful transactions reduce purchase prices by 5 percent, six by 10 percent. Prices round up. Shops have no spending limit. Creative can supply free goods, so its balance is unrestricted.

Player kills leave collectible gold for eligible monsters. Walk within 2.4 blocks to collect. First hunt pays an additional 15 gold once. The warden bounty pays 60 per crypt and the chest awards more coins with its ore. No quest log or dialogue is required. Wallet, daily stocks, trust, uncollected gold and reward claims travel with the inventory.

## Editing the catalog

Use data/economy.json. Keys under goods are registered decimal item or block IDs. Zero is the healer service. Buy and sell are from the player's perspective, per lot. Stock counts lots. Keep discounted buy prices above sell prices, use positive integral lots and include each item in the relevant shops. Drops are inclusive gold ranges. For future rewards add a named amount under rewards and call Economy.reward with the inventory, name and a stable nonempty quest instance ID on completion. Persist the inventory after granting. Replaying that instance returns zero.

Run python tools/verify.py economy realms ui --visual on a staged snapshot. The economy route tests inventory, persistence, drops and the real trading window. Check artifacts/economy.png.
