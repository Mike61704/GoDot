extends SceneTree

const Groups = preload("res://scripts/craft_groups.gd")
const Assets = preload("res://scripts/frontier_assets.gd")
const Notes = preload("res://scripts/craft_notes_core.gd")

func _initialize() -> void:
	var rows := {}
	for row in Groups.ordered():
		rows[int(row.output.id)] = row
	var bad := []
	var purposes := {624:"tie", 640:"ride", 641:"rope", 642:"fodder", 643:"boat"}
	for id in purposes:
		if not rows.has(id) or rows[id].station != "hand" or "F " not in Notes.describe(id):
			bad.append(id)
			continue
		if purposes[id] not in Groups.keywords(rows[id]) or not Groups.includes("outdoors", rows[id]):
			bad.append(id)
		if id != 624 and (id in Groups.Fittings.IDS or Items.place_entity(id) != "" or not Assets.model(id) or not Items.icon(id)):
			bad.append(id)
	if not bad.is_empty():
		printerr("TRAVEL_CATALOG_FAIL ", bad)
		quit(1)
		return
	print("TRAVEL_CATALOG_OK ", rows.size())
	quit()
