extends RefCounted

const Buyers = preload("res://scripts/buyers516.gd")
var data:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/economy.json"))

func merchant(inv:PlayerInventory,key:String,role:String,day:int) -> Dictionary:
	if not inv.shops.has(key):
		inv.shops[key] = {"trust":0,"day":-1,"stock":{}}
	var shop:Dictionary = inv.shops[key]
	if int(shop.day)!=day:
		shop.day = day
		shop.stock = {}
	for id in data.shops[role]:
		var code := str(int(id))
		if not shop.stock.has(code): shop.stock[code] = int(data.goods[code].stock)
	return shop

func _accepts(role:String,id:int) -> bool:
	if not data.shops.has(role) or not Items.exists(id) or Items.royal(id): return false
	return data.shops[role].has(float(id)) or Buyers.accepts(role,id)

func sale_ids(inv:PlayerInventory,role:String) -> Array:
	var owned := {}
	for slot in inv.snapshot_slots():
		var id := int(slot.get("id",0))
		if slot.get("count",0) > 0 and PlayerInventory._plain_stack(slot,id) and _accepts(role,id):
			owned[id] = true
	# Keep familiar stocked rows in shop order, then extras in pack order.
	var ids := []
	for code in data.shops.get(role,[]):
		if owned.erase(int(code)): ids.append(int(code))
	return ids + owned.keys()

# Stock is fungible: it can't restore a named, worn or enchanted copy on buyback.
# Keep such copies intact and never touch inv.equipped, even with a matching ID.
func _take_plain(inv:PlayerInventory,id:int,count:int) -> bool:
	var slots := inv.snapshot_slots()
	for slot in slots:
		if not PlayerInventory._plain_stack(slot,id): continue
		var n := mini(count,int(slot.count))
		slot.count -= n
		if slot.count == 0: slot.clear()
		count -= n
		if count == 0:
			inv.restore_slots(slots)
			return true
	return false

func lot(id:int) -> int:
	if data.goods.has(str(id)): return int(data.goods[str(id)].lot)
	return Buyers.lot(id)

func price(shop:Dictionary,id:int,buy:bool) -> int:
	if Items.royal(id): return 0
	if not data.goods.has(str(id)):
		return Buyers.payout(id) if not buy and Items.exists(id) else 0
	var row:Dictionary = data.goods[str(id)]
	if not buy: return int(row.sell)
	var discount := mini(10,int(shop.trust)/3*5)
	return maxi(1,ceili(float(row.buy)*(100-discount)/100.0))

func trade(live,key:String,role:String,id:int,buy:bool,lots:int) -> String:
	if lots<1 or lots>64 or not data.shops.has(role): return "Unavailable"
	var stocked:bool = data.shops[role].has(float(id))
	if buy and not stocked: return "Unavailable"
	if not buy and not _accepts(role,id): return "Unavailable"
	var inv:PlayerInventory = live.world._inventory
	var code := str(id)
	var count := lots*lot(id)
	var shop:Dictionary = inv.shops.get(key,{"trust":0})
	var cost := lots*price(shop,id,buy)
	if cost<=0 or count<=0: return "Unavailable"
	# Goods, gold and the seller's ledger share one player save. Don't
	# confirm a deal if that write failed, even if Living saved separately.
	var slots:=inv.snapshot_slots()
	var gold:=inv.gold
	var had_shop:=inv.shops.has(key)
	var ledger:=shop.duplicate(true)
	var health:int=live.health if id==0 else 0
	if not buy and not _take_plain(inv,id,count):
		return "Custom items are protected" if inv.has(id,count) else "Not enough items"
	shop = merchant(inv,key,role,live.world._day)
	if buy:
		if id==0 and (lots!=1 or live.health>=live.max_health): return "No healing needed"
		if lots>int(shop.stock[code]): return "Out of stock until tomorrow"
		if inv.gold<cost: return "Not enough gold"
		if id==0: live.health = live.max_health
		elif not inv.fits(id,count): return "No room in your pack"
		else: inv.add(id,count)
		inv.gold -= cost
		shop.stock[code] = int(shop.stock[code])-lots
	else:
		inv.gold += cost
		if stocked: shop.stock[code] = int(shop.stock[code])+lots
	shop.trust = int(shop.trust)+1
	inv.mark_dirty()
	if live.world is WorldRoot:
		# Healing spans two saves. Suppress try_save's unchecked inventory
		# flush so we can verify payment ourselves and undo the heal if needed.
		if id==0: inv.take_dirty()
		var living_ok:bool = id!=0 or live.try_save()
		if not living_ok or not live.world._save_player():
			inv.gold=gold
			if not had_shop: inv.shops.erase(key)
			elif id==0: shop.assign(ledger) # The open healer holds this dictionary.
			else: inv.shops[key]=ledger
			if id==0:
				live.health=health
				live.state.health=health
				if living_ok and not live.try_save(): live.mana_dirty=true
			inv.restore_slots(slots)
			return 'Could not save. Trade cancelled.'
		inv.take_dirty()
		if id==0: return ""
	live.save()
	return ""

func roll(kind:String) -> int:
	# A missing coin table must never abort a kill or its other drops.
	var drops:Variant = data.get("drops")
	if not drops is Dictionary: return 0
	var bounds:Variant = drops.get(kind)
	if not bounds is Array or bounds.size() != 2: return 0
	for n in bounds:
		if not (n is int or n is float): return 0
		if not is_finite(n) or n < 0 or n > 2147483647 or n != floor(n): return 0
	if bounds[0] > bounds[1]: return 0
	return randi_range(int(bounds[0]),int(bounds[1]))

# One claim per reward and persistent quest instance.
func reward(inv:PlayerInventory,kind:String,instance:String) -> int:
	var key := kind+"/"+instance
	if instance.is_empty() or inv.rewards.has(key) or not data.rewards.has(kind): return 0
	var n := int(data.rewards[kind])
	inv.rewards[key] = true
	inv.gold += n
	inv.mark_dirty()
	return n