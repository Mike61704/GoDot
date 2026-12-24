extends RefCounted
## Runtime dressing, not generated terrain: the same counter works in a saved
## keep. Its permanent key also owns the stock and trust across reloads.
const ID := 'court/quartermaster'
const TITLE := 'Royal Quartermaster'
const Kit = preload('res://scripts/architecture46.gd')
const Builder = preload('res://scripts/bastion.gd')
const HOURS := '08:00–16:00'
static var meshes := {}

static func populate(live,key:String,base:Vector3,site:Dictionary) -> void:
	var city:bool = site.get('city',false)
	var home:bool = site.get('prototype',false)
	var village:Node3D = live.homes[key]
	if not village.has_node('DayShops'): _day_shops(village,city,home)
	var post := Vector3(-4,0,11) if city else (Vector3(8,0,11) if home else Vector3(14,0,6))
	var yaw := PI/2 if city else (0.0 if home else -PI/2)
	# If a returning player built over the pitch, use the other gate pier.
	var inside := _clear(live,base+post,yaw)
	if not inside:
		post = Vector3(6,0,1) if city else Vector3(15,0,2)
		yaw = PI
	var booth := village.get_node_or_null('WatchCounter') as Node3D
	var ready := inside or _clear(live,base+post,yaw)
	if booth and (not ready or booth.position!=post):
		village.remove_child(booth)
		booth.queue_free()
		booth = null
	var actor:Dictionary = live.actors.get(key+ID,{})
	if not actor.is_empty() and (not ready or actor.home!=base+post): live.remove_actor(key+ID)
	if not ready: return
	live.Life.recruit(live,key,base,ID,'merchant',TITLE,[post],2)
	actor = live.actors.get(key+ID,{})
	if actor.is_empty(): return
	if not actor.has('quartermaster_yaw'):
		actor.quartermaster_yaw = yaw
		actor.node.rotation.y = yaw
	if not booth:
		_counter(village,post,yaw,city,inside)

static func _clear(live,at:Vector3,yaw:float) -> bool:
	for i in [-1,0,1]:
		var p := at+Vector3(i,0,0).rotated(Vector3.UP,yaw)
		var c := Vector3i(p.floor())
		if not Blocks.is_solid(live.world.get_block_world(c.x,c.y-1,c.z)): return false
		for y in 4:
			if live.world.get_block_world(c.x,c.y+y,c.z)!=Blocks.Id.AIR: return false
		if not live.clear_body(p,.45) or not live.clear_body(p+Vector3.UP*2,.45): return false
	return true

static func _day_shops(v:Node3D,city:bool,home:bool) -> void:
	var shops := Node3D.new()
	shops.name = 'DayShops'
	v.add_child(shops)
	var late := 'After hours: castle gate'
	if city:
		for side in Kit.SIDES:
			for z in [-7,-19]:
				_sign(shops,Vector3(side*5.7,2.57,z),-side*PI/2,'Buy & Sell   '+HOURS,late)
		_sign(shops,Vector3(-14,2.68,12.56),0,'Blacksmith',HOURS)
	else:
		# Span the market canopies without covering the sealed notices.
		var shop := preload('res://scripts/guild_street.gd').center(2)
		_sign(shops,shop+Vector3(0,2.62,2.53),0,'Buy & Sell   '+HOURS,late)
		if home: _sign(shops,Vector3(10.56,3.15,17.6),PI/2,'Blacksmith',HOURS)

static func _counter(v,post:Vector3,yaw:float,city:bool,inside:bool) -> void:
	var booth := MeshInstance3D.new()
	booth.name = 'WatchCounter'
	booth.mesh = _model(true)
	v.add_child(booth)
	booth.position = post
	booth.rotation.y = yaw
	for s in Kit.SIDES:
		v.collider(booth,Vector3(s*1.07,.43,0),Vector3(.68,.86,.84))
		v.collider(booth,Vector3(s*1.27,1.6,-.3),Vector3(.14,1.6,.14))
	_sign(booth,Vector3(0,2.45,-.29),0,'BUY & SELL','Quartermaster  •  Always open')
	if inside:
		var wall := Vector3(-6,2.68,2.39) if city else Vector3(7 if yaw==0 else 6,2.68,3.39)
		_sign(booth,booth.to_local(v.to_global(wall)),PI-yaw,'BUY & SELL','Inside on the '+('right' if yaw>=0 else 'left'))
		if not city and yaw==0:
			# A projecting board on the tower corner faces arrivals from the square.
			_sign(booth,Vector3(4.4,3.55,2.1)-post,-PI/2,'BUY & SELL','Castle gate  •  All hours')
	var light := OmniLight3D.new()
	light.position = Vector3(-.54,1.86,1.43)
	light.omni_range = 5.0
	light.light_color = Color('ffcc8a')
	light.light_energy = 2.7
	booth.add_child(light)

static func _sign(parent:Node3D,pos:Vector3,yaw:float,headline:String,detail:String) -> void:
	var board := MeshInstance3D.new()
	board.mesh = _model(false)
	board.position = pos
	board.rotation.y = yaw
	parent.add_child(board)
	for top in [true,false]:
		var label := Label3D.new()
		label.text = headline if top else detail
		label.font_size = 64
		label.pixel_size = minf(.0048 if top else .0033,.071/label.text.length())
		label.outline_size = 5
		label.modulate = Color('ffd271' if top else 'fff2cb')
		label.outline_modulate = Color('211512')
		label.double_sided = false
		label.position = Vector3(0,.114 if top else -.151,.071)
		board.add_child(label)

static func _model(booth:bool) -> Mesh:
	if meshes.has(booth): return meshes[booth]
	var b := Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if booth:
		_stall(b)
	else:
		b.box(Vector3.ZERO,Vector3(2.78,.72,.14),'392321')
		for s in Kit.SIDES:
			b.box(Vector3(0,s*.34,0),Vector3(2.86,.055,.18),Kit.PEG)
			b.box(Vector3(s*1.31,0,0),Vector3(.11,.74,.16),Kit.IRON)
			for y in [-.23,.23]: b.box(Vector3(s*1.31,y,.085),Vector3(.061,.061,.03),Kit.GOLD)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	b.surface.set_material(mat)
	b.surface.index()
	meshes[booth] = b.surface.commit()
	return meshes[booth]

static func _stall(b) -> void:
	# Indigo and saffron awning, two strapped chests, an open service gap.
	for s in Kit.SIDES:
		b.box(Vector3(s*1.27,1.53,-.3),Vector3(.14,3.06,.14),Kit.BEAM)
		b.box(Vector3(s*1.27,2.92,0),Vector3(.15,.11,.88),Kit.BEAM)
		b.box(Vector3(s*1.07,.39,0),Vector3(.68,.78,.79),Kit.OAK)
		b.box(Vector3(s*1.07,.82,0),Vector3(.74,.08,.86),Kit.PEG)
		for x in [.86,1.28]:
			b.box(Vector3(s*x,.4,.4),Vector3(.075,.8,.04),Kit.IRON)
			for y in [.13,.65]: b.box(Vector3(s*x,y,.43),Vector3(.04,.04,.02),Kit.GOLD)
		for i in 3:
			b.box(Vector3(-1.06,.91+i*.105,s*.15),Vector3(.48,.097,.22),['96213d','e6ce93','2e6383'][i])
			b.box(Vector3(1.07+s*.13,.91+i*.105,0),Vector3(.2,.091,.37),Kit.GOLD if s>0 else 'aaa4a1')
	for i in range(-4,5):
		var cloth:String = '233f75' if i%2==0 else 'e5ab43'
		for j in 4: b.box(Vector3(i*.32,3.11-.045*j,-.36+j*.24),Vector3(.32,.09,.24),cloth)
		b.box(Vector3(i*.32,2.89,.45),Vector3(.32,.17,.065),cloth)
		b.box(Vector3(i*.32,2.795,.45),Vector3(.22,.055,.065),Kit.PEG)
