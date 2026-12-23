extends SceneTree

const Groups = preload("res://scripts/craft_groups.gd")
const Assets = preload("res://scripts/frontier_assets.gd")
const Notes = preload("res://scripts/craft_notes_core.gd")

func _initialize() -> void:
	SettingsStore.current()["keys/interact"] = KEY_F
	var rows := {}
	for row in Groups.ordered():
		rows[int(row.output.id)] = row
	var bad := []
	var purposes := {624:"tie", 640:"ride", 641:"rope", 642:"fodder", 643:"boat", 644:"companion"}
	for id in purposes:
		var note := Notes.describe(id)
		var touch := Notes.describe(id, true)
		if id in [640,643] and ("press F " not in note or "press Interact " not in touch):
			bad.append("Interact: " + str(id))
		if id != 643 and ("Right-click" not in note or "Use" not in touch):
			bad.append("Use: " + str(id))
		if not rows.has(id) or rows[id].station != "hand":
			bad.append(id)
			continue
		if purposes[id] not in Groups.keywords(rows[id]) or not Groups.includes("outdoors", rows[id]):
			bad.append(id)
		if id != 624 and (id in Groups.Fittings.IDS or Items.place_entity(id) != "" or not Assets.model(id) or not Items.icon(id)):
			bad.append(id)
	if "2 damage" not in Notes.describe(644): bad.append("wolf protection benefit")
	var hunt := preload("res://scripts/hunt_rewards.gd").drops("skeleton")
	if not rows.has(312) or "wolf" not in Groups.keywords(rows[312]) or rows[312].station != "hunt" or not hunt.has(312) or not Items.icon(312):
		bad.append("Bone source")
	var inv := PlayerInventory.new()
	inv.ensure_ready()
	if not rows.has(644) or Items.item_name(644) != "Wolf Armor" or Items.category(644) != "armor":
		bad.append("Wolf Armor missing from recipes or Creative Armor")
	else:
		inv.add(311, 3)
		inv.add(302, 1)
		if Crafting.craft(inv, rows[644]) != "REFUSED_INPUT" or inv.count_of(311) != 3:
			bad.append("refuse short iron")
		inv.add(302, 1)
		if Crafting.craft(inv, rows[644]) != "CRAFTED" or inv.count_of(644) != 1 or inv.has(311) or inv.has(302):
			bad.append("craft from 3 leather + 2 iron")
		if not inv.gear_slot(644).is_empty() or not Assets.model(644) or not Items.icon(644):
			bad.append("wolf-only gear model or icon")
	inv.free()
	if not bad.is_empty():
		printerr("TRAVEL_CATALOG_FAIL ", bad)
		quit(1)
		return
	print("TRAVEL_CATALOG_OK ", rows.size())
	quit()
