extends RefCounted
## Living state has a single writer. Never rename over a live destination:
## the Windows backend can unlink it before the replacement succeeds.

func _snapshot(path:String) -> Variant:
	if not FileAccess.file_exists(path): return null
	var parsed:=JSON.new()
	if parsed.parse(FileAccess.get_file_as_string(path))!=OK: return null
	return parsed.data if parsed.data is Dictionary else null

func read(path:String) -> Dictionary:
	# A crash after parking the old file leaves only .prev and uncommitted
	# .tmp. Never load the latter, even if it happens to parse.
	for source in [path,path+'.prev']:
		var saved=_snapshot(source)
		if saved is Dictionary: return saved
	return {}

func _stage(temp:String,data:PackedByteArray) -> bool:
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if not file: return false
	var written:=file.store_buffer(data)
	file.close()
	return written

func _publish(dir:DirAccess,temp:String,dest:String) -> bool:
	return not dir.file_exists(dest) and dir.rename(temp,dest)==OK

func _park(dir:DirAccess,dest:String,backup:String) -> bool:
	if not dir.file_exists(dest): return true
	if dir.file_exists(backup):
		# A crash after publishing can leave both files. Keep the same
		# valid snapshot that read() selected throughout this replacement.
		if not _snapshot(dir.get_current_dir().path_join(dest)) is Dictionary:
			if not _snapshot(dir.get_current_dir().path_join(backup)) is Dictionary: return false
			return dir.remove(dest)==OK
		if dir.remove(backup)!=OK: return false
	return dir.rename(dest,backup)==OK

func write(path:String,state:Dictionary) -> bool:
	if path.is_empty() or DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK: return false
	var dir:=DirAccess.open(path.get_base_dir())
	if not dir: return false
	var dest:=path.get_file()
	var temp:=dest+'.tmp'
	var backup:=dest+'.prev'
	for entry in [dest,temp,backup]:
		if dir.dir_exists(entry) or dir.is_link(entry): return false
	var data:=JSON.stringify(state).to_utf8_buffer()
	# A buffered write can report success before a failed flush on close.
	if not _stage(path+'.tmp',data) or FileAccess.get_file_as_bytes(path+'.tmp')!=data:
		if dir.file_exists(temp): dir.remove(temp)
		return false
	if not _park(dir,dest,backup):
		dir.remove(temp)
		return false
	if not _publish(dir,temp,dest):
		if dir.file_exists(backup) and not dir.file_exists(dest): dir.rename(backup,dest)
		dir.remove(temp)
		return false
	if dir.file_exists(backup): dir.remove(backup)
	return true
