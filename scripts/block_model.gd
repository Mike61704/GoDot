extends RefCounted
## Shared unit meshes. Use the terrain's face order, orientation and atlas rects.
static var _cache := {}


static func cube(id: int, chip := -1) -> ArrayMesh:
	var key := Vector2i(id,chip)
	if _cache.has(key):
		return _cache[key]
	if id == Blocks.Id.SAPLING and chip < 0:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var u := PackedVector2Array()
		var idx := PackedInt32Array()
		Mesher.append_sapling(Vector3.DOWN*.45,v,n,c,u,idx)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,WorldRoot._arrays(v,n,c,u,idx))
		var green := StandardMaterial3D.new()
		green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		green.vertex_color_use_as_albedo = true
		green.albedo_texture = TexturesPlants.texture()
		green.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mesh.surface_set_material(0,green)
		_cache[key] = mesh
		return mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	# Keep small pickups readable in shadow without losing the tile pattern.
	mat.albedo_color = Color(1.5,1.5,1.5) if chip < 0 else Color.WHITE
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var plant := Blocks.is_plant(id)
	var pbr := TexturesPBR.FACES_PBR.has(id)
	if plant:
		mat.albedo_texture = TexturesPlants.texture()
	elif id in [Blocks.Id.LEAF,Blocks.Id.GLASS]:
		mat.albedo_texture = TexturesPBR.foliage_tex() if id==Blocks.Id.LEAF else TexturesPBR.glass_tex()
	elif pbr:
		mat.albedo_texture = TexturesPBR.albedo_tex()
	else:
		mat.albedo_texture = TexturesAtlas.texture()
	if plant or id in [Blocks.Id.LEAF,Blocks.Id.GLASS]:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = .4
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	for face in ([0,4] if plant else range(6)):
		var f: Array = Mesher.FACES[face]
		var rect: Rect2
		if pbr:
			rect = TexturesPBR.uv_rect(TexturesPBR.tile_for(id,face))
		elif id in [Blocks.Id.LEAF,Blocks.Id.GLASS]:
			rect = Rect2(0,0,1,1)
		elif plant:
			var tile := TexturesPlants.TILE
			rect = Rect2((TexturesPlants.col_of(id)*tile+.5)/TexturesPlants.W,.5/tile,(tile-1.0)/TexturesPlants.W,1.0-1.0/tile)
		else:
			rect = Rect2(TexturesAtlas.uv_of(id,0,0),TexturesAtlas.uv_of(id,1,1)-TexturesAtlas.uv_of(id,0,0))
		if chip >= 0 and pbr:
			rect.position += rect.size * Vector2(.08+.19*chip,.11+.16*((chip+face)%4))
			rect.size *= .23
		if chip < 0 and not plant and pbr:
			_beveled_face(st,face,rect)
			continue
		for corner in Mesher.TRI_ORDER:
			var v: Vector3 = f[corner+2] - Vector3.ONE*.5
			if plant:
				v -= Vector3(f[0])*.5
			st.set_normal(f[0])
			st.set_color(f[1] if not plant else Color.WHITE)
			st.set_uv(rect.position + Mesher.FACE_UV[face][corner]*rect.size)
			st.add_vertex(v)
	st.index()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh

# A narrow bevel catches light on the silhouette while the center carries
# the complete face texture. All six face grids meet at shared positions.
static func _beveled_face(st: SurfaceTool, face: int, rect: Rect2) -> void:
	var f: Array = Mesher.FACES[face]
	var ring: Array = Mesher.FACE_UV[face]
	var grid := [0.0,.065,.935,1.0]
	for i in 3:
		for j in 3:
			for corner in Mesher.TRI_ORDER:
				var u: float = grid[i+int(corner in [1,2])]
				var v: float = grid[j+int(corner >= 2)]
				var raw: Vector3 = f[2] + (f[3]-f[2])*u + (f[5]-f[2])*v - Vector3.ONE*.5
				var core := raw.clampf(-.435,.435)
				var n := (raw-core).normalized()
				var uv: Vector2 = ring[0] + (ring[1]-ring[0])*u + (ring[3]-ring[0])*v
				var value := .79 + n.y*.40 + n.z*.09 - absf(n.x)*.34
				st.set_color(Color(value,value,value))
				st.set_normal(n)
				st.set_uv(rect.position + rect.size*uv)
				st.add_vertex(core + n*.065)
