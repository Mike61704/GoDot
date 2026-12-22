extends SceneTree

const Notes = preload("res://scripts/craft_notes_core.gd")


func _initialize() -> void:
	var seen := {}
	var bad := []
	var longest := 0
	for recipe in Recipes.menu_recipes():
		var id := int(recipe.output.id)
		if id < 1 or id >= 700 or (id >= 101 and id <= 115) or (id >= 200 and id <= 204):
			continue
		var text := Notes.describe(id)
		if seen.has(id):
			continue
		seen[id] = text
		longest = maxi(longest, text.length())
		if text.strip_edges().is_empty() or text.length() > 74 or "\n" in text or text == recipe.output.label:
			bad.append(id)
		if "--inspect" in OS.get_cmdline_user_args():
			print(id, " ", recipe.output.label, " | ", text)
	# Cover key distinctions that a nonempty label alone would miss.
	var uses := {15: "walls", 206: "crossbow", 255: "+6 armor", 356: "24 hunger",
		505: "charcoal", 516: "dawn", 566: "rapid", 574: "burn", 575: "slow",
		576: "heal", 583: "magic", 637: "steel"}
	for id in uses:
		if uses[id] not in seen.get(id, ""):
			bad.append(id)
	for id in [-1, 0, 101, 115, 200, 204, 700]:
		if not Notes.describe(id).is_empty():
			bad.append(id)
	if not bad.is_empty():
		printerr("Missing or invalid craft notes: ", bad)
		quit(1)
		return
	print("CRAFT_NOTES_CORE_OK outputs=", seen.size(), " longest=", longest)
	quit()
