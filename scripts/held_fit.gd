extends RefCounted
## Cache hand-local contact offsets, never GPU readbacks or triangle searches
## during animation. Only for display models without an authored grip socket.
static var _offsets := {}


static func support(part: MeshInstance3D, id: int) -> void:
	# The trade tools in tools/trades.py use 32 authoring units per metre.
	# Roll the pin's X handle upright. Grip the sickle and fork by the haft.
	if id in [552,554,555]:
		var socket := Vector3(0,7 if id == 554 else 12,0)
		var span := .4 if id == 554 else .52
		if id == 552:
			socket = Vector3(-10,3,0)
			part.rotation.z = PI/2
			span = .42
		part.rotation.x = 0
		var axis := Vector3.AXIS_X if id == 552 else Vector3.AXIS_Y
		part.scale = Vector3.ONE * span / part.get_aabb().size[axis]
		part.position = -(part.basis * (socket / 32.0))
		return
	if not _offsets.has(id):
		var points := part.mesh.get_faces()
		var best := INF
		var anchor := Vector3.ZERO
		# Prefer the underside at the centre. An arch or chair may have no
		# central foot, so include real corners rather than the empty bounds.
		for i in range(0,points.size(),3):
			var a := part.transform * points[i]
			var b := part.transform * points[i+1]
			var c := part.transform * points[i+2]
			var hit = Geometry3D.segment_intersects_triangle(Vector3.DOWN, Vector3.UP,a,b,c)
			for v: Vector3 in [a,b,c,hit if hit != null else a]:
				# Prefer the right jamb on a tie, so the opposite
				# end extends into view rather than offscreen.
				var cost := v.y + 1.4 * Vector2(v.x,v.z).length() - .35*v.x
				if cost < best:
					anchor = v
					best = cost
		_offsets[id] = Vector3(0,.039,0) - anchor
	part.position += _offsets[id]


static func sprite(part: MeshInstance3D, id: int, texture: Texture2D, size: float) -> void:
	if not _offsets.has(id):
		var image := texture.get_image()
		if image.is_compressed(): image.decompress()
		var best := INF
		var anchor := Vector3.ZERO
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x,y).a < .5: continue
				var uv := (Vector2(x,y)+Vector2(.5,.5))/Vector2(image.get_size())
				var point := part.basis * Vector3(uv.x-.5,.5-uv.y,0) * size
				var cost := point.y + absf(point.x)*.75
				if cost < best:
					best = cost
					anchor = point
		_offsets[id] = Vector3(0,.009,0) - anchor
	part.position = _offsets[id]
