extends SceneTree
# Exercise selection, cancellation and confirmation without touching the OS bin.
class FakeMenu extends GameMenu:
	var calls := 0
	func _trash_world(path: String) -> Error:
		calls += 1
		return DirAccess.rename_absolute(path,path.get_base_dir().path_join("removed"))

func _initialize():
	run.call_deferred()

func run():
	var base := "res://work/delete_test_%d" % Time.get_ticks_usec()
	WorldConfig.save_root = base
	for name in ["seed_13","seed_29"]:
		DirAccess.make_dir_recursive_absolute(base.path_join(name))
	var m := FakeMenu.new()
	root.add_child(m)
	m.show_single()
	await process_frame
	m.saves_list.select(0)
	m.saves_list.item_selected.emit(0)
	m.delete_button.pressed.emit()
	var ok := m.confirm_delete.visible and m.calls == 0
	m.confirm_delete.hide()
	m.confirm_delete.canceled.emit()
	ok = ok and m.calls == 0
	m.delete_button.pressed.emit()
	m.confirm_delete.confirmed.emit()
	ok = ok and m.calls == 1 and m.seed_input.text == "13" and m._save_seeds == [29] and m.delete_button.disabled
	m.free()
	for dir in ["removed","seed_29","seed_13"]:
		if DirAccess.dir_exists_absolute(base.path_join(dir)): DirAccess.remove_absolute(base.path_join(dir))
	DirAccess.remove_absolute(base)
	print("DELETE_OK" if ok else "DELETE_FAIL")
	quit(int(not ok))
