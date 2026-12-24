extends SceneTree

const NOTES := "res://scripts/craft_notes_build.gd"

func _initialize() -> void:
	var notes = load(NOTES) if ResourceLoader.exists(NOTES) else null
	var checked := 0
	var failures := PackedStringArray()
	for recipe in Recipes.menu_recipes():
		var id := int(recipe.output.id)
		if id < 700:
			continue
		checked += 1
		var text: String = notes.describe(id) if notes != null else ""
		if text.strip_edges().is_empty() or text.length() > 74 or "\n" in text or text == recipe.output.label:
			failures.append("%d %s: %s" % [id, recipe.output.label, text])
	if notes != null:
		for unknown in [699, 722, 1190, 1280]:
			if not notes.describe(unknown).is_empty():
				failures.append("Unexpected note for %d" % unknown)
		var cues := {
			700: "outside", 702: "L-shaped", 721: "wall", 734: "flicker", 735: "beam",
			828: "wall", 843: "wall", 1018: "stew", 1062: "stew",
			1105: "does not teleport", 1180: "water", 1188: "water",
			1201: "lower", 1272: "upper", 1279: "quarter",
		}
		for id in cues:
			if not notes.describe(id).contains(cues[id]):
				failures.append("Expected %s for %d" % [cues[id], id])
	if checked == 0 or not failures.is_empty():
		printerr("Invalid build notes: %d/%d\n%s" % [failures.size(), checked, "\n".join(failures)])
		quit(1)
		return
	print("CRAFT_NOTES_BUILD_OK recipes=%d" % checked)
	quit()
