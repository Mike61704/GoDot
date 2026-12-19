class_name Crafting
extends RefCounted
## Phase 1 (issue #31): the crafting transaction. All consumption AND
## insertion are simulated against a slot snapshot first; the real
## inventory commits only on full success, and every failure restores
## the EXACT previous slot contents (per-slot, not just totals).
## Stacking is governed by PlayerInventory.MAX_STACK (the real
## implementation — verified 12-19 that item JSON "stack" metadata is
## decorative), and fit is measured by add()'s own return, so there is
## no second stacking rule to drift out of sync.


static func can_craft(inv: PlayerInventory, r: Dictionary) -> bool:
	if inv.is_creative():
		return true
	for inp in (r["inputs"] as Array):
		var need := int(inp["count"])
		if inp.has("any_of"):
			var have := 0
			for o in (inp["any_of"] as Array):
				have += inv.count_of(int(o["id"]))
			# Summed across options BY DESIGN: any_of is a material CLASS,
			# mixed sources pay it (_consume). Options must stay disjoint
			# ids (validator-enforced convention) or the sum overcounts.
			if have < need:
				return false
		elif not inv.has(int(inp["id"]), need):
			return false
	return true


## Which concrete ids an any_of input consumes, and how much of each:
## MIXED sources are legal (2 stone + 1 cobblestone pays a x3 stone
## line — Qwen critic 12-18 caught that single-source-only contradicted
## the summed can_craft check). Options are consumed in list order.
## Returns false only on a race (state changed between check and
## consume); the caller's snapshot restore covers it.
static func _consume(inv: PlayerInventory, inp: Dictionary) -> bool:
	var remaining := int(inp["count"])
	if not inp.has("any_of"):
		return inv.remove(int(inp["id"]), remaining)
	for o in (inp["any_of"] as Array):
		if remaining <= 0:
			break
		var take := mini(inv.count_of(int(o["id"])), remaining)
		if take > 0 and not inv.remove(int(o["id"]), take):
			return false
		remaining -= take
	return remaining <= 0


## [{label, need, have, ok}] for the panel's non-destructive ingredient
## line. "have" for any_of sums the options (they stay disjoint).
static func short_of(inv: PlayerInventory, r: Dictionary) -> Array:
	var rows: Array = []
	for inp in (r["inputs"] as Array):
		var need := int(inp["count"])
		var have := 0
		var label := ""
		if inp.has("any_of"):
			var names: Array[String] = []
			for o in (inp["any_of"] as Array):
				names.append(String(o["label"]))
				have += inv.count_of(int(o["id"]))
			label = " / ".join(names)
		else:
			label = String(inp["label"])
			have = inv.count_of(int(inp["id"]))
		rows.append({"label": label, "need": need, "have": have,
			"ok": inv.is_creative() or have >= need})
	return rows


## Returns "CRAFTED" | "REFUSED_INPUT" | "NO_SPACE". Creative skips
## consumption (infinite-mode rule), still respects output space.
static func craft(inv: PlayerInventory, r: Dictionary) -> String:
	if not can_craft(inv, r):
		return "REFUSED_INPUT"
	var snap := inv.snapshot_slots()
	if not inv.is_creative():
		for inp in (r["inputs"] as Array):
			if not _consume(inv, inp):
				inv.restore_slots(snap)
				return "REFUSED_INPUT"
	var o: Dictionary = r["output"]
	var added := inv.add(int(o["id"]), int(o["count"]))
	if added < int(o["count"]):
		inv.restore_slots(snap)
		return "NO_SPACE"
	inv.mark_dirty()
	return "CRAFTED"
