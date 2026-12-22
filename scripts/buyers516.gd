extends RefCounted
## Additional demand only. economy.json still owns retail stock, lots and prices.
const B := Blocks.Id

static func accepts(role:String,id:int) -> bool:
	match role:
		"merchant":
			# All registered inventory, including crafted blocks. Wallet gold,
			# services and quest state aren't item IDs.
			return true
		"blacksmith":
			if Items.category(id) in ["tool","weapon","armor"]: return true
			# Gear also includes the three vials and horse feed. Spellbooks,
			# shields, quivers and tack belong with weapons and equipment.
			if Items.category(id) == "gear": return id not in [577,578,579,642]
			return id in [206,309,310,400,401,402,403,404,524,532,533,551,552,553,554,555,638]
		"healer":
			# Gems and ore, brewing supplies, flowers, fungi and crystal displays.
			return id in [B.DIAMOND_ORE,B.DIAMOND_BLOCK,B.GLASS,301,304,305,306,312,
				357,406,407,531,548,551,561,577,578,579,969,970,1050,1051,1053,1054,
				1085,1093,1104,1171] or id in range(B.FLOWER_RED,B.FLOWER_ORANGE+1) \
				or id in range(1000,1020)
	return false

# Cheap split outputs sell by the batch, not at a whole gold per piece.
static func lot(id:int) -> int:
	if id == B.WATER: return 64 # Reusable bucket and trough.
	if id in [B.GRASS,B.SAND,B.LEAF,B.GRASS_TUFT,B.BRICK,B.LIMEWASH,B.ASHLAR,508,509]: return 4
	if id in [313,510,511,598,599,600]: return 2
	if id in [406,543]: return 3
	if id in range(1200,1280):
		# One cobble costs exactly 1g in bulk. Require two batches for the
		# single-cobble cuts so resale can't build trust for free.
		var batches := 2 if id in [1221,1222,1229] else 1
		return batches * Recipes.FAMILY_YIELD[id%10]
	return 1

# Gold per lot. Keep inexpensive construction, ingredients and trinkets at
# one gold unless the inputs justify more. Never multiply by trust or rarity.
const PAYOUT := {
	B.FLOWER_YELLOW:2, B.FLOWER_ORANGE:2, B.OBSIDIAN:5,
	B.IRON_BLOCK:100, B.GOLD_BLOCK:300, B.DIAMOND_BLOCK:800,
	101:2,102:3,104:80,105:200,106:2,107:3,109:80,110:200,
	114:35,115:90,200:1,201:2,203:65,204:175,
	258:145,259:240,260:200,261:115,262:400,263:640,264:560,265:320,
	301:2,305:50,306:6,309:4,310:18,311:5,312:2,
	354:4,355:7,356:4,400:30,401:30,402:12,403:35,404:8,407:3,
	501:40,504:2,505:3,507:3,521:8,530:16,548:30,554:20,555:30,
	557:4,559:3,560:4,561:5,562:2,563:35,564:45,565:30,566:12,
	567:35,569:45,571:55,572:12,573:20,579:8,
	593:60,594:20,595:20,637:10,638:2,639:30,640:5,641:2,643:4,644:30,
}

static func payout(id:int) -> int:
	return PAYOUT.get(id,1)
