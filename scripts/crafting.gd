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


const Workshop = preload("res://scripts/workshop56.gd")

static func can_craft(inv: PlayerInventory, r: Dictionary, world = null) -> bool:
	return ready(inv, r, Workshop.target(world, inv) if r.has("requires") else 0)


# Panel previews share a single raycast. Never use that cached result for a transaction.
static func ready(inv: PlayerInventory, r: Dictionary, station: int) -> bool:
	if r.has("source") or r.inputs.is_empty() or Items.royal(int(r.output.id)):
		return false
	var required := Workshop.requirement(int(r.output.id))
	if r.get("requires", 0) != required: return false
	if required == 0 and r.get("station", "hand") != "hand": return false
	if not inv.is_creative() and required != 0 and required != station: return false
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
static func _consume(inv: PlayerInventory, inp: Dictionary, batches: int) -> bool:
	var remaining := int(inp["count"]) * batches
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


const CAPACITY := PlayerInventory.TOTAL_SLOTS * PlayerInventory.MAX_STACK


# Both preview and purchase use real stack/metadata rules on detached slots.
# Return the number of items that fit, or -1 for insufficient inputs.
static func _try_batch(probe: PlayerInventory, r: Dictionary, batches: int, creative: bool) -> int:
	if not creative:
		for inp in r.inputs:
			if not _consume(probe, inp, batches): return -1
	return probe.add(int(r.output.id), batches * int(r.output.count))


static func max_batches(inv: PlayerInventory, r: Dictionary, station: int) -> int:
	if not ready(inv, r, station): return 0
	var per := int(r.output.count)
	if per < 1: return 0
	var limit := floori(float(CAPACITY) / per)
	if not inv.is_creative():
		for row in short_of(inv, r):
			limit = mini(limit, floori(float(row.have) / row.need))
	var probe := PlayerInventory.new()
	var slots := inv.snapshot_slots()
	# Start high: spending the last log can free a slot, so even if one
	# batch fails, two might fit. Spending less never frees MORE space.
	while limit > 0:
		probe.restore_slots(slots)
		var added := _try_batch(probe, r, limit, inv.is_creative())
		if added == limit * per: break
		limit = limit - 1 if added < 0 else floori(float(added) / per)
	probe.free()
	return limit


## Pay the displayed quantity in full or leave every slot untouched.
static func craft(inv: PlayerInventory, r: Dictionary, world = null, batches := 1) -> String:
	var station := Workshop.target(world, inv) if r.has("requires") else 0
	if not inv.is_creative() and r.has("requires") and r.requires != station:
		return "REFUSED_STATION"
	if batches < 1 or batches > CAPACITY or not ready(inv, r, station):
		return "REFUSED_INPUT"
	var probe := PlayerInventory.new()
	probe.restore_slots(inv.snapshot_slots())
	var added := _try_batch(probe, r, batches, inv.is_creative())
	var success := added > 0 and added == batches * int(r.output.count)
	if success: inv.restore_slots(probe.snapshot_slots())
	probe.free()
	if added < 0: return "REFUSED_INPUT"
	return "CRAFTED" if success else "NO_SPACE"
