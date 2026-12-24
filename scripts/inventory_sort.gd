extends RefCounted
## Sort on request only. Never rebuild a customized item from its id.
const Groups = preload("res://scripts/craft_groups.gd")
const ORDER := ["blocks", "stairs", "walls", "roofing", "doors", "lighting", "workshop",
	"furniture", "decorations", "outdoors", "material", "tool", "weapon", "armor",
	"gear", "food", "potions", "other"]

static func _group(id: int) -> String:
	if id in [577,578]: return "potions"
	var category := Items.category(id)
	if category in ["material", "tool", "weapon", "armor", "food"]: return category
	var section := Groups.section(id)
	return section if section in ORDER else "other"

static func _before(a: int, b: int) -> bool:
	var left := ORDER.find(_group(a))
	var right := ORDER.find(_group(b))
	if left != right: return left < right
	var names := PlayerInventory.item_name(a).naturalnocasecmp_to(PlayerInventory.item_name(b))
	return a < b if names == 0 else names < 0

# Sort only a detached snapshot. Preserve the relative order of unique copies.
static func arrange(slots: Array, first: int, end: int) -> bool:
	var groups := {}
	for i in range(first,end):
		var stack: Dictionary = slots[i]
		if stack.is_empty(): continue
		if not stack.has("id") or not stack.has("count") or stack.id<=0 or stack.count<1 or stack.count>PlayerInventory.MAX_STACK:
			return false
		var id := int(stack.id)
		if not groups.has(id): groups[id] = []
		var rows: Array = groups[id]
		for row in rows:
			if not PlayerInventory.can_merge(stack,row): continue
			var moved := mini(PlayerInventory.MAX_STACK-row.count,stack.count)
			row.count += moved
			stack.count -= moved
			if stack.count == 0: break
		if stack.count > 0: rows.append(stack)
	var ids := groups.keys()
	ids.sort_custom(_before)
	var cursor := first
	for id in ids:
		for row in groups[id]:
			slots[cursor] = row
			cursor += 1
	for i in range(cursor,end): slots[i] = {}
	return true

static func bag(inv: PlayerInventory, include_reserve: bool) -> bool:
	if inv.is_creative(): return false
	var slots := inv.snapshot_slots()
	var end := slots.size() if include_reserve else PlayerInventory.HOTBAR_SIZE + PlayerInventory.GRID_SIZE
	if not arrange(slots,PlayerInventory.HOTBAR_SIZE,end): return false
	if slots != inv.snapshot_slots(): inv.restore_slots(slots)
	return true
