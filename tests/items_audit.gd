extends SceneTree
# M13l items audit: iterate the item id space, verify each registered item has a
# loadable icon, a valid category, and a well-formed model (if present).
func _init() -> void:
	var present := []
	var missing_icon := []
	var bad_cat := []
	var bad_model := []
	var cats := {}
	var valid_cats := ["tool", "weapon", "armor", "material", "food", "misc", "placeable", "block"]
	for id in range(100, 400):
		if not Items.exists(id):
			continue
		present.append(id)
		var cat := Items.category(id)
		cats[cat] = int(cats.get(cat, 0)) + 1
		if not valid_cats.has(cat):
			bad_cat.append("%d:%s" % [id, cat])
		if Items.icon(id) == null:
			missing_icon.append("%d:%s" % [id, Items.item_name(id)])
		var m = Items.model(id)
		if m != null:
			if not (m is Array) or (m as Array).is_empty():
				bad_model.append("%d" % id)
			else:
				for box in (m as Array):
					if not (box is Dictionary) or not (box as Dictionary).has("size"):
						bad_model.append("%d:box" % id)
	var ok := missing_icon.is_empty() and bad_cat.is_empty() and bad_model.is_empty()
	print("AUDIT present=%d cats=%s" % [present.size(), str(cats)])
	print("  missing_icon=%s bad_cat=%s bad_model=%s" % [str(missing_icon), str(bad_cat), str(bad_model)])
	print("ITEMS_AUDIT_RESULT ok=%s" % str(ok))
	quit(0 if ok else 1)
