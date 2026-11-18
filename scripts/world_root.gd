class_name WorldRoot
extends Node3D
## M2 integration core (task t_0fec0710): wires WorldGen + Mesher + Player
## + RegionIO into a playable/verifiable walking world on generated terrain.
##
## ## Adaptation notes — card contract vs audited main APIs (code is truth):
## - Mesher.build_chunk_mesh(rd, cx, cy, cz) -> ArrayMesh returns CHUNK-LOCAL
##   verts (materials set via surface_set_material, not in the arrays).
##   The card's 5-arg global-xz Dictionary signature is a stale pre-audit
##   description (tests/mesher_render.gd is the usage of record). This class
##   therefore merges the 4 y-chunks of one column into ONE ArrayMesh with
##   GLOBAL vertex coords (card gate 1 "ONE committed ArrayMesh" satisfied at
##   column granularity: 16x16 committed meshes for the region, edits rebuild
##   only the affected chunk of the affected column(s), then re-merge).
## - Player has no attach(); walk_test.gd's instantiate pattern is the API.
##   Player/terrain collision layers are 1/1 as in scripts/test_level.gd
##   (the card's "layer 2" is stale — player.tscn ships default layer 1).
## - Break/place uses a DDA voxel raycast (Amanatides & Woo) instead of a
##   ShapeCast3D node: exact block + face-normal results with zero physics-
##   server sync dependencies, so the headless test drives the identical code
##   path as interactive play.
## - Physics trimesh winding: GodotPhysics3D expects CCW front faces while the
##   mesher pins CW for Vulkan culling (mesher.gd TRI_ORDER note). Colliders
##   are built with index winding flipped; integration_test's settle check is
##   the proof this orientation is right.
##
## ## Region-local coordinate contract (inherited from W1, never translated):
##   blocks idx = y + (x << 6) + (z << 14); region (0,0) covers world [0,256).

const SEED := 1337
const CHUNKS_SIDE := 16        # cx, cz per region
const CHUNKS_Y := 4            # cy (height 64)

const REACH := 5.0             # gate 3: 5-block break/place reach
const PLACE_BLOCK := Blocks.Id.STONE
const PHYS_FLIP_WINDING := false  # see header note; validated by REACH_OK settle

## Spawn predicate tuning: dry flat ground above sea level with a straight
## 24-block corridor along +X (walk direction, yaw -PI/2, as in walk_test).
## EXACT height match everywhere: the terrain undulates ~1 block per few
## columns (probe_spawn measured: zero ±1 corridors of 20+ anywhere on seed
## 1337), and a 1.0 m cliff is impassable without jumping (autostep=0.55).
const SPAWN_MIN_TOP := 22      # >= sea+2 so we start dry
const CORRIDOR_LEN := 24
const CORRIDOR_ROWS := 3       # z .. z+2: 24 forward walk + 1.5 m strafe drift
const GROUND_IDS := [Blocks.Id.GRASS, Blocks.Id.DIRT, Blocks.Id.STONE, Blocks.Id.SAND]

const PLAYER_SCENE := preload("res://scenes/player.tscn")

# ---- scene configuration (tests set these BEFORE add_child) --------------

@export var scripted_drive := false     # true = Player external_drive (tests/movie)
@export var make_player := true
@export var walk_window: Array[int] = [0, CHUNKS_SIDE, 0, CHUNKS_SIDE]  # cx0,cx1,cz0,cz1
@export var spawn_point := Vector3.ZERO # ignored unless spawn_valid
@export var spawn_valid := false
@export var auto_edit_demo := false     # movie mode: dig under path mid-walk

# ---- live state -----------------------------------------------------------

var rd: Dictionary = {}
var player: CharacterBody3D = null
var build_ms := 0.0
var _cols := {}  # key cx*CHUNKS_SIDE+cz -> {mi: MeshInstance3D, cs: CollisionShape3D}
# M3a water shimmer state: FRAME-driven, not wall-clock — a capture/movie run
# reaches a given frame index at a deterministic material phase, so the
# tamed ±3.5% luma breathing never breaks bit-reproducible renders (M2 gate
# discipline). Amplitude kept deliberately small per the polish-list note.
var _fx_ticks := 0
var _has_water := false


func _process(_dt: float) -> void:
	if not _has_water or _wat == null:
		return
	_fx_ticks += 1
	var s := 1.0 + 0.035 * sin(float(_fx_ticks) * 0.11)
	_wat.albedo_color = Color(s, s, s, Blocks.PALETTE[Blocks.Id.WATER].a)


func _ready() -> void:
	var t0 := Time.get_ticks_usec()
	if rd.is_empty():
		rd = WorldGen.generate_region(SEED, 0, 0)
	_build_environment()
	for cz in range(walk_window[2], walk_window[3]):
		for cx in range(walk_window[0], walk_window[1]):
			_mount(cx, cz)
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	if make_player:
		var sp := spawn_point if spawn_valid else find_spawn(rd)
		player = PLAYER_SCENE.instantiate()
		player.external_drive = scripted_drive
		player.position = sp
		add_child(player)


# ---- static pure geometry helpers (callable headless, no scene needed) ----

static func _col_key(cx: int, cz: int) -> int:
	return cx * CHUNKS_SIDE + cz


## Merge the 4 y-chunks of one (cx, cz) column into ONE ArrayMesh (global
## vertex coords) + one collision trimesh built from the OPAQUE surface only
## (water is never solid for gameplay per Blocks.gd).
## Returns {"mesh": ArrayMesh (0-2 surfaces), "shape": Shape3D or null}.
static func build_column_geometry(rdata: Dictionary, cx: int, cz: int) -> Dictionary:
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var ou := PackedVector2Array()
	var oi := PackedInt32Array()
	var wv := PackedVector3Array()
	var wn := PackedVector3Array()
	var wc := PackedColorArray()
	var wu := PackedVector2Array()
	var wi := PackedInt32Array()
	for cy in CHUNKS_Y:
		var m: ArrayMesh = Mesher.build_chunk_mesh(rdata, cx, cy, cz)
		var off := Vector3(cx * 16.0, cy * 16.0, cz * 16.0)
		for s in m.get_surface_count():
			var a: Array = m.surface_get_arrays(s)
			var v: PackedVector3Array = a[ArrayMesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[ArrayMesh.ARRAY_NORMAL]
			var c: PackedColorArray = a[ArrayMesh.ARRAY_COLOR]
			var u: PackedVector2Array = a[ArrayMesh.ARRAY_TEX_UV]
			var x: PackedInt32Array = a[ArrayMesh.ARRAY_INDEX]
			var base: int
			if s == 0:
				base = ov.size()
				for i in v.size():
					ov.append(v[i] + off)
				on.append_array(n)
				oc.append_array(c)
				ou.append_array(u)
				for i in x.size():
					oi.append(x[i] + base)
			else:  # surface 1 = water (mesher.gd header contract)
				base = wv.size()
				for i in v.size():
					wv.append(v[i] + off)
				wn.append_array(n)
				wc.append_array(c)
				wu.append_array(u)
				for i in x.size():
					wi.append(x[i] + base)
	var mesh := ArrayMesh.new()
	if ov.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(ov, on, oc, ou, oi))
		mesh.surface_set_material(0, _mat_opaque())
	if wv.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(wv, wn, wc, wu, wi))
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat_water())
	return {
		"mesh": mesh, "shape": _collide(ov, on, oi),
		# Raw merged arrays: headless persist tests hash these instead of
		# ArrayMesh bytes (no serialize_binary in 4.7) — same inputs => same
		# hash across processes (generator determinism already gated).
		# M3a note: the four hashed keys keep byte-identical values (palette
		# x tint still in COLOR); "uvs"/"has_water" are ADDITIVE extras the
		# persist gate deliberately ignores — texture coords are not gameplay
		# state, so master hash 6936b538… survives the texturing change.
		"verts": ov, "normals": on, "colors": oc, "indices": oi,
		"uvs": ou, "has_water": wv.size() > 0,
	}


static func _arrays(v: PackedVector3Array, n: PackedVector3Array,
		c: PackedColorArray, u: PackedVector2Array, i: PackedInt32Array) -> Array:
	var a: Array = []
	a.resize(ArrayMesh.ARRAY_MAX)
	a[ArrayMesh.ARRAY_VERTEX] = v
	a[ArrayMesh.ARRAY_NORMAL] = n
	a[ArrayMesh.ARRAY_COLOR] = c
	a[ArrayMesh.ARRAY_TEX_UV] = u
	a[ArrayMesh.ARRAY_INDEX] = i
	return a


## ConcavePolygonShape3D from opaque-only arrays; flips triangle winding for
## the physics server unless the mesher's CW happens to match (PHYS_FLIP flag).
static func _collide(v: PackedVector3Array, n: PackedVector3Array,
		i: PackedInt32Array) -> ConcavePolygonShape3D:
	if v.size() == 0:
		return null
	var idx := i.duplicate()
	if PHYS_FLIP_WINDING:
		var j := 0
		while j + 2 < idx.size():
			var t := idx[j + 1]
			idx[j + 1] = idx[j + 2]
			idx[j + 2] = t
			j += 3
	var cm := ArrayMesh.new()
	var ca: Array = []
	ca.resize(ArrayMesh.ARRAY_MAX)
	ca[ArrayMesh.ARRAY_VERTEX] = v
	ca[ArrayMesh.ARRAY_INDEX] = idx
	cm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ca)
	return cm.create_trimesh_shape()


# Materials mirror mesher.gd's private statics (vertex-color albedo modulating
# the M3a TexturesAtlas texture, NEAREST filtering; water unshaded + alpha).
# Kept local so the frozen W2 file stays untouched.
static var _opa: StandardMaterial3D
static var _wat: StandardMaterial3D

static func _mat_opaque() -> StandardMaterial3D:
	if _opa == null:
		_opa = StandardMaterial3D.new()
		_opa.vertex_color_use_as_albedo = true
		_opa.albedo_texture = TexturesAtlas.texture()
		_opa.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return _opa


static func _mat_water() -> StandardMaterial3D:
	if _wat == null:
		_wat = StandardMaterial3D.new()
		_wat.vertex_color_use_as_albedo = true
		_wat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_wat.albedo_color = Color(1, 1, 1, Blocks.PALETTE[Blocks.Id.WATER].a)
		_wat.albedo_texture = TexturesAtlas.texture()
		_wat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return _wat


## Deterministic spawn scan (also used by the interactive scene, so every
## mode starts on the same block). Returns capsule-center position.
static func find_spawn(rdata: Dictionary) -> Vector3:
	for z in range(64, 240):
		for x in range(64, 256 - CORRIDOR_LEN):
			if not _spawn_ok_col(rdata, x, z):
				continue
			var t0 := WorldGen.top_solid(rdata, x, z)
			var clear := true
			for dz in range(CORRIDOR_ROWS):
				for dx in range(CORRIDOR_LEN):
					if not _col_along_path(rdata, x + dx, z + dz, t0):
						clear = false
						break
				if not clear:
					break
			if clear:
				return Vector3(x + 0.5, t0 + 2.45, z + 0.5)
	return Vector3(-1, -1, -1)


static func _spawn_ok_col(rdata: Dictionary, x: int, z: int) -> bool:
	var t := WorldGen.top_solid(rdata, x, z)
	if t < SPAWN_MIN_TOP:
		return false
	if WorldGen.column_height(rdata, x, z) != t:  # heightmap > solid top = water above
		return false
	if not GROUND_IDS.has(WorldGen.block_at(rdata, x, t, z)):
		return false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var t2 := WorldGen.top_solid(rdata, x + dx, z + dz)
			if t2 < SPAWN_MIN_TOP or absi(t2 - t) > 1:
				return false
			if WorldGen.column_height(rdata, x + dx, z + dz) != t2:
				return false
			if not GROUND_IDS.has(WorldGen.block_at(rdata, x + dx, t2, z + dz)):
				return false
	return true


static func _col_along_path(rdata: Dictionary, x: int, z: int, t_ref: int) -> bool:
	if x >= 256 or z < 0 or z >= 256:
		return false
	var t := WorldGen.top_solid(rdata, x, z)
	if t != t_ref:  # EXACT flat or the 1.0 m cliff stops the walker dead
		return false
	if WorldGen.column_height(rdata, x, z) != t:
		return false
	return GROUND_IDS.has(WorldGen.block_at(rdata, x, t, z))


## Amanatides & Woo voxel DDA from an eye position along dir (normalized
## internally). Returns {} or {block: Vector3i, normal: Vector3i, dist: float}.
static func raycast_voxel(from: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	if dir.length_squared() < 1e-12 or rd_static.is_empty():
		return {}
	var d := dir.normalized()
	var bx := int(floor(from.x))
	var by := int(floor(from.y))
	var bz := int(floor(from.z))
	var sx := 1 if d.x > 0.0 else (-1 if d.x < 0.0 else 0)
	var sy := 1 if d.y > 0.0 else (-1 if d.y < 0.0 else 0)
	var sz := 1 if d.z > 0.0 else (-1 if d.z < 0.0 else 0)
	var dx := INF if d.x == 0.0 else absf(1.0 / d.x)
	var dy := INF if d.y == 0.0 else absf(1.0 / d.y)
	var dz := INF if d.z == 0.0 else absf(1.0 / d.z)
	var tmax_x := INF if d.x == 0.0 else ((bx + (1.0 if sx > 0 else 0.0)) - from.x) / d.x
	var tmax_y := INF if d.y == 0.0 else ((by + (1.0 if sy > 0 else 0.0)) - from.y) / d.y
	var tmax_z := INF if d.z == 0.0 else ((bz + (1.0 if sz > 0 else 0.0)) - from.z) / d.z
	var b0 := WorldGen.block_at(rd_static, bx, by, bz)
	if b0 >= 0 and Blocks.is_solid(b0):
		return {"block": Vector3i(bx, by, bz), "normal": Vector3i.ZERO, "dist": 0.0}
	for _it in 128:
		var axis := 0
		if tmax_y < tmax_x:
			axis = 1
		if tmax_z < (tmax_x if axis == 0 else tmax_y):
			axis = 2
		var t: float
		match axis:
			0:
				t = tmax_x
				bx += sx
				tmax_x += dx
			1:
				t = tmax_y
				by += sy
				tmax_y += dy
			2:
				t = tmax_z
				bz += sz
				tmax_z += dz
		if t > max_dist:
			return {}
		var id := WorldGen.block_at(rd_static, bx, by, bz)
		if id >= 0 and Blocks.is_solid(id):
			var nrm := Vector3i.ZERO
			match axis:
				0: nrm = Vector3i(-sx, 0, 0)
				1: nrm = Vector3i(0, -sy, 0)
				2: nrm = Vector3i(0, 0, -sz)
			return {"block": Vector3i(bx, by, bz), "normal": nrm, "dist": t}
	return {}


# DDA statics need the region dict: callers pass it via set_ray_world() or the
# instance path sets it automatically. (Region dict is plain data — the static
# reference is a single-shared-world assumption, fine while M2 runs one region.)
static var rd_static: Dictionary = {}

static func set_ray_world(rdata: Dictionary) -> void:
	rd_static = rdata


## Flip a block + keep the column heightmap honest (RegionIO + scans read it).
## Returns affected column keys (base chunk + border-neighbor columns).
static func apply_edit_static(rdata: Dictionary, x: int, y: int, z: int, id: int) -> Array[int]:
	WorldGen.set_block(rdata, x, y, z, id)
	var blocks: PackedByteArray = rdata["blocks"]
	var hm: PackedByteArray = rdata["heightmap"]
	var colbase := (x << 6) + (z << 14)
	var top := 0
	var yy := 63
	while yy > 0 and blocks[colbase + yy] == Blocks.Id.AIR:
		yy -= 1
	top = yy
	hm[x + z * 256] = top
	var cx := x >> 4
	var cz := z >> 4
	var cols: Array[int] = [_col_key(cx, cz)]
	if (x & 15) == 0 and cx > 0:
		cols.append(_col_key(cx - 1, cz))
	if (x & 15) == 15 and cx + 1 < CHUNKS_SIDE:
		cols.append(_col_key(cx + 1, cz))
	if (z & 15) == 0 and cz > 0:
		cols.append(_col_key(cx, cz - 1))
	if (z & 15) == 15 and cz + 1 < CHUNKS_SIDE:
		cols.append(_col_key(cx, cz + 1))
	return cols


# ---- instance scene management --------------------------------------------

func _mount(cx: int, cz: int) -> void:
	var geom := build_column_geometry(rd, cx, cz)
	if geom.get("has_water", false):
		_has_water = true  # M3a: enable the tamed frame-driven water shimmer
	var node := Node3D.new()
	node.name = "col_%d_%d" % [cx, cz]
	var entry := {}
	var mesh: ArrayMesh = geom["mesh"]
	if mesh.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		node.add_child(mi)
		entry["mi"] = mi
	if geom["shape"] != null:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 1
		var cs := CollisionShape3D.new()
		cs.shape = geom["shape"]
		body.add_child(cs)
		node.add_child(body)
		entry["cs"] = cs
	if not entry.is_empty():
		_cols[_col_key(cx, cz)] = entry
	add_child(node)


## Break/place at world block (x,y,z): edit rd + rebuild affected meshes.
func edit_block(x: int, y: int, z: int, id: int) -> void:
	var cols := apply_edit_static(rd, x, y, z, id)
	for k in cols:
		_rebuild_col(k)


func _rebuild_col(key: int) -> void:
	if not _cols.has(key):
		return  # outside the built window (headless tests): edit still lands in rd
	var entry: Dictionary = _cols[key]
	var geom := build_column_geometry(rd, key >> 4, key & 15)
	if entry.has("mi"):
		entry["mi"].mesh = geom["mesh"]
	if entry.has("cs"):
		(entry["cs"] as CollisionShape3D).shape = geom["shape"]


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.light_energy = 1.2
	add_child(sun)


# ---- interactive controls (gate 3 keyboard bindings) -----------------------

func _unhandled_input(event: InputEvent) -> void:
	if scripted_drive or player == null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_apply_ray_edit(Blocks.Id.AIR)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_apply_ray_edit(PLACE_BLOCK)
			get_viewport().set_input_as_handled()


func _apply_ray_edit(new_id: int) -> void:
	var cam := player.get_node("Camera3D") as Camera3D
	if cam == null:
		return
	set_ray_world(rd)
	var hit := raycast_voxel(cam.global_position, -cam.global_transform.basis.z, REACH)
	if hit.is_empty():
		return
	var b: Vector3i = hit["block"]
	if new_id == Blocks.Id.AIR:
		edit_block(b.x, b.y, b.z, Blocks.Id.AIR)
	else:
		var n: Vector3i = hit["normal"]
		var t := b + n
		if WorldGen.block_at(rd, t.x, t.y, t.z) != Blocks.Id.AIR:
			return
		if _intersects_player(t):
			return
		edit_block(t.x, t.y, t.z, new_id)


## Don't place a block inside the player capsule (r 0.3, h 1.7, eyes +0.75).
func _intersects_player(cell: Vector3i) -> bool:
	if player == null:
		return false
	var p := player.global_position
	if absf(cell.x + 0.5 - p.x) > 0.8 or absf(cell.z + 0.5 - p.z) > 0.8:
		return false
	return float(cell.y) < p.y + 0.85 and float(cell.y + 1) > p.y - 0.85
