extends RefCounted
## Terrain is authored once by WorldGen. Dressing never writes to the world.
const Plan = preload("res://scripts/old_mines_plan.gd")
const Decay = preload("res://scripts/vault_decay.gd")
const Cart = preload("res://scripts/minecart.gd")
const IRON_ORE := 307 # loose ore, not the placeable block
const B = Blocks.Id
var next_scan := 0.0
var root:Node3D
var cart:MeshInstance3D
var key := ""
var cart_cell:Vector3i
var region:Vector2i
var footprint := PackedByteArray()

# Rebuild only the plan for a generated mine. Editable flooring controls
# individual props via clear_tile, never whether the site exists.
static func recover(rd:Dictionary) -> Dictionary:
	if not rd.has("blocks") or not rd.get("mine_generated",false): return {}
	var gen := WorldGen.new()
	gen._setup(rd.seed)
	var town := preload("res://scripts/realm_sites.gd").plan(gen,rd.rx,rd.rz)
	var vault := preload("res://scripts/deep_vault.gd").plan(gen,rd.rx,rd.rz)
	return Plan.plan(gen,rd.rx,rd.rz,town,vault)

static func clear_tile(data:PackedByteArray, q:Vector3i, track:bool) -> bool:
	var i := q.y+(q.x<<8)+(q.z<<16)
	return data[i]==B.AIR and data[i+1]==B.AIR and (data[i-1]==B.PLANKS if track else Blocks.is_solid(data[i-1]))

func tick(live,p:Vector3) -> void:
	var cell := Vector2i(floori(p.x)>>8,floori(p.z)>>8)
	var loaded = live.world.regions.get(cell)
	var rd:Dictionary = loaded if loaded is Dictionary else {}
	if cell!=region or rd.is_empty() or p.y>95:
		_clear()
		region = cell
		if rd.is_empty() or p.y>95: return
	if live.clock<next_scan: return
	next_scan = live.clock+.28
	if not rd.has("old_mine"): rd.old_mine = recover(rd)
	var mine:Dictionary = rd.old_mine
	var origin := Vector3i(cell.x*256,0,cell.y*256)
	if mine.is_empty() or p.distance_to(Vector3(origin+mine.mouth))>64 or absf(p.y-mine.mouth.y)>20:
		_clear()
		return
	# One compact occupancy snapshot. Rebatch only on support or clearance changes.
	var data:PackedByteArray = rd.blocks
	var mask := PackedByteArray()
	for run in mine.runs:
		var side := Vector3i(run[1].z,0,-run[1].x)
		for j in run[2]:
			var q:Vector3i = run[0]+run[1]*j
			mask.append(int(clear_tile(data,q,true)))
			for s in [-1,1]: mask.append(int(clear_tile(data,q+side*s,false)))
	if mask==footprint: return
	_clear()
	footprint = mask
	root = Node3D.new()
	root.position = Vector3(origin)
	live.add_child(root)
	var cube := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .91
	cube.material = mat
	for run in mine.runs: _dress(run,mine,data,cube)
	cart_cell = origin+mine.cart
	key = "old_mine/%d/%d"%[cell.x,cell.y]
	if clear_tile(data,mine.cart,true):
		cart = MeshInstance3D.new()
		cart.mesh = Cart.mesh(not live.state.has(key))
		cart.position = Vector3(mine.cart)+Vector3(.5,.112,.5)
		cart.rotation.y = PI*.5 if mine.direction.z!=0 else 0.0
		root.add_child(cart)

func _clear() -> void:
	if not root: return
	root.queue_free()
	root = null
	cart = null
	footprint.clear()

func _dress(run:Array,mine:Dictionary,data:PackedByteArray,cube:BoxMesh) -> void:
	var batch := Decay.new()
	var axis:Vector3i = run[1]
	var side := Vector3i(axis.z,0,-axis.x)
	for j in run[2]:
		var q:Vector3i = run[0]+axis*j
		if not clear_tile(data,q,true): continue
		batch.rng.seed = mine.roll+q.x*256+q.z
		var pos:Vector3 = Vector3.BACK*j
		var broken:bool = j%11==4 and q!=mine.cart
		batch._box(pos+Vector3.UP*.032,Vector3(.96,.064,.19),Color("73452b"),Basis(Vector3.UP,batch.rng.randf_range(-.09,.09)))
		for s in [-1,1]:
			var rail:Vector3 = pos+Vector3.RIGHT*(s*.34)
			if not broken or s<0:
				batch._box(rail+Vector3.UP*.082,Vector3(.068,.054,.998),Color("834930"))
				batch._box(rail+Vector3.UP*.109,Vector3(.079,.016,.998),Color("99918a"))
				batch._box(rail+Vector3(.068*s,.078,0),Vector3(.05,.04,.05),Color("322929"))
			if not clear_tile(data,q+side*s,false): continue
			var edge:Vector3 = pos+Vector3.RIGHT*(s*1.04)
			if s<0 and (q==mine.cart or (axis==mine.runs[0][1] and j in [0,5])):
				var at := Vector3(q-side)+Vector3(.5,0,.5)
				preload("res://scripts/vault_candles.gd")._place(root,j,at,false,atan2(-side.x,-side.z))
			if j in [0,5] and s==1:
				batch._web(pos+Vector3(.48,0,.49),pos+Vector3(1.48,0,-.47),2.99,1.9)
			if j%5==3 and s==1: batch._rubble(edge)
			if broken and s<0: batch._timbers(edge)
			if j%10==2 and s<0 and Plan.frame(mine,run,j-1):
				batch._web(edge-Vector3.BACK*.55+Vector3.RIGHT*.47,edge+Vector3.BACK*1.5-Vector3.RIGHT*.38,2.99,2.13)
	if not batch.transforms.is_empty():
		batch._mount(root,cube,"Drift",Vector3(run[0]),atan2(axis.x,axis.z))

func hint(live,p:Vector3,use:bool) -> String:
	if not cart or live.state.has(key): return ""
	var rd = live.world.regions.get(region)
	if not rd is Dictionary or not rd.has("blocks"): return ""
	var at := cart.global_position+Vector3.UP*.42
	if p.distance_to(at)>2.55: return ""
	if not clear_tile(rd.blocks,Vector3i(cart_cell.x&255,cart_cell.y,cart_cell.z&255),true): return ""
	if not live.unobstructed(p+Vector3.UP*1.45,at): return ""
	if use:
		var inv:PlayerInventory = live.world._inventory
		if inv.add(IRON_ORE)==1:
			live.state[key] = true
			live.save()
			cart.mesh = Cart.mesh(false)
			live.Audio.pickup(live.field)
			live.say("Recovered iron ore")
		else: live.say("Inventory full")
	return OS.get_keycode_string(Bindings.key("interact"))+"   Take iron ore from minecart"