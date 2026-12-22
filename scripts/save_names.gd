extends RefCounted
## A display label travels with the seed folder. Never parse it as a path,
## resource or settings data. Missing/invalid labels use the old World caption.
const LIMIT := 20 # Leave room for a signed 64-bit seed even next to wide letters.
const FILE := "world_name.txt"

static func clean(text: String) -> String:
	# Keep pasted and externally edited names on one line. Direction overrides
	# must not be allowed to reorder the seed printed alongside the name.
	var label := ""
	for c in text:
		var n := c.unicode_at(0)
		if n < 32 or (n >= 127 and n <= 159):
			continue
		if (n >= 0x2028 and n <= 0x202f) or (n >= 0x2066 and n <= 0x2069):
			continue
		label += c
	return label.strip_edges().left(LIMIT).strip_edges()

static func _folder(sd: int, create: bool) -> DirAccess:
	var base := WorldConfig.save_root
	if create and DirAccess.make_dir_recursive_absolute(base) != OK:
		return null
	var parent := DirAccess.open(base)
	var leaf := "seed_%d" % sd
	if parent == null or parent.is_link(leaf):
		return null
	if create and parent.make_dir(leaf) != OK:
		return null # Never overwrite an existing save when starting a new seed.
	return DirAccess.open(base.path_join(leaf))

static func read(sd: int) -> String:
	var dir := _folder(sd, false)
	if dir == null or dir.is_link(FILE):
		return ""
	var file := FileAccess.open(dir.get_current_dir().path_join(FILE), FileAccess.READ)
	if file == null or file.get_length() > LIMIT * 4:
		return ""
	return clean(file.get_as_text())

static func write(sd: int, text: String, create: bool) -> bool:
	var label := clean(text)
	if create and label.is_empty():
		return true # Leave unnamed world creation to the game as before.
	var dir := _folder(sd, create)
	if dir == null:
		return false
	var ok := _replace(dir, label)
	if not ok and create:
		DirAccess.remove_absolute(dir.get_current_dir()) # Empty directory only.
	return ok

static func _replace(dir: DirAccess, label: String) -> bool:
	var temp := FILE + ".tmp"
	if dir.is_link(FILE) or dir.is_link(temp):
		return false
	if label.is_empty():
		return not dir.file_exists(FILE) or dir.remove(FILE) == OK
	var file := FileAccess.open(dir.get_current_dir().path_join(temp), FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(label)
	file.flush()
	var ok := written and file.get_error() == OK
	file.close()
	if ok and dir.rename(temp, FILE) == OK:
		return true
	dir.remove(temp)
	return false
