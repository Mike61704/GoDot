extends RefCounted
## Only Crown Wards can offer a deed. Never infer vacancy from a bed, an
## absent resident, or a nearby front door. Costs and title share one save.
const Register = preload('res://scripts/estate_panel.gd')
const Beds = preload('res://scripts/royal_beds.gd')
const WARDS := 'res://scripts/crown_wards.gd'
const PRICES := [1250,3200,7500]
const SIZES := ['Small','Medium','Large']
const STATIONS := {
	'hall':[Vector2i(21,26),Vector2i(17,26),Vector2i(21,20),Vector2i(17,20)],
	'city':[Vector2i(2,37),Vector2i(-2,37),Vector2i(2,31),Vector2i(-2,31)],
	'keep':[Vector2i(13,7),Vector2i(13,12),Vector2i(9,12),Vector2i(12,6)]}
var source:Callable = _wards

static func _wards(live,town:String) -> Array:
	if not ResourceLoader.exists(WARDS): return []
	return load(WARDS).lots(live,town)

func staff(live,town:String,base:Vector3,player:Vector3,kind:String) -> void:
	var id := 'court/steward'
	var key := town+id
	if live.actors.has(key): return
	for post:Vector2i in STATIONS[kind]:
		var offset := Vector3(post.x,0,post.y)
		var point := base+offset
		if point.distance_to(player)>85: continue
		# The gate counter also occupies the two cells beside the merchant.
		var counter:Dictionary=live.actors.get(town+'court/quartermaster',{})
		if not counter.is_empty() and (point.distance_to(counter.home)<3.5 or (point+Vector3.FORWARD*1.8).distance_to(counter.home)<3.5): continue
		if not clear(live,point) or not clear(live,point+Vector3.FORWARD): continue
		live.Life.recruit(live,town,base,id,'villager','Crown Steward',[offset])
		if not live.actors.has(key): return
		var actor:Dictionary=live.actors[key]
		actor.steward=true
		actor.node.rotation.y=PI
		_lectern(actor.node)
		return

static func clear(live,feet:Vector3) -> bool:
	var c:=Vector3i(feet.floor())
	if not Beds._clear_column(live.world,c) or not live.clear_body(feet,.32): return false
	return not live.decor.occupied(c) and not live.decor.occupied(c+Vector3i.UP)

static func _timber(parent:Node3D,at:Vector3,extent:Vector3,color:String) -> void:
	var part:=MeshInstance3D.new()
	part.set_meta(&'exclude_from_body_bounds',true)
	part.mesh=BoxMesh.new()
	part.mesh.size=extent
	part.material_override=StandardMaterial3D.new()
	part.material_override.albedo_color=Color(color)
	parent.add_child(part)
	part.position=at

static func _lectern(actor:Node3D) -> void:
	# A physical sign facing down the aisle, not a floating quest marker.
	var desk:=Node3D.new()
	actor.add_child(desk)
	desk.position.z=.56
	# Share the actor's streaming lifetime without inheriting recoil/turns.
	desk.top_level=true
	for side in [-.37,.37]:
		_timber(desk,Vector3(side,.51,0),Vector3(.095,1.02,.13),'69432e')
		_timber(desk,Vector3(side,.05,0),Vector3(.16,.1,.38),'493122')
	_timber(desk,Vector3(0,1.05,0),Vector3(1.12,.1,.44),'875336')
	_timber(desk,Vector3(0,.935,.18),Vector3(1.01,.32,.09),'d6a652')
	_timber(desk,Vector3(0,.935,.23),Vector3(.96,.27,.02),'69233b')
	_timber(desk,Vector3(0,1.128,0),Vector3(.47,.055,.32),'523323')
	_timber(desk,Vector3(0,1.162,0),Vector3(.44,.016,.30),'eedcaa')
	_timber(desk,Vector3(0,1.172,.03),Vector3(.022,.008,.36),'ac3342')
	for i in 3:
		_timber(desk,Vector3(.1,1.172,i*.037-.04),Vector3(.12,.005,.012),'957158')
	_timber(desk,Vector3(-.365,1.15,0),Vector3(.1,.1,.1),'273244')
	_timber(desk,Vector3(-.365,1.21,0),Vector3(.075,.025,.075),'c09b56')
	for i in 5:
		_timber(desk,Vector3(-.365-.024*i,1.245+.044*i,0),Vector3(.032 if i==0 or i==4 else .065,.053,.024),'eadaae')
	var plaque:=Label3D.new()
	plaque.font_size=46
	plaque.pixel_size=.004
	plaque.text='HOUSES'
	plaque.modulate=Color('ffdf9c')
	desk.add_child(plaque)
	plaque.position=Vector3(0,.95,.245)

func facing(live,actor:Dictionary) -> bool:
	var cam:Camera3D=live.world.player.get_node_or_null('Camera3D')
	if not cam: return false
	var to_desk:Vector3=actor.node.global_position-cam.global_position
	return Vector2(to_desk.x,to_desk.z).normalized().dot(Vector2(-cam.global_basis.z.x,-cam.global_basis.z.z).normalized())>.87

func hint(live,actor:Dictionary,use:bool,bind:String) -> String:
	if use: Register.start(live,actor)
	return bind+'   Browse houses  ·  Elian, Crown Steward'

func refusal(live,actor:Dictionary,lot:Dictionary) -> String:
	var world=live.world
	if not world._inv_loaded or world.player_held_by_stream: return 'Still loading. Try again shortly.'
	if not actor.get('steward',false) or not is_same(live.actors.get(actor.key),actor) or not is_instance_valid(actor.node) or not actor.node.is_visible_in_tree() or actor.node.is_queued_for_deletion() or actor.hp<=0:
		return 'The Steward has left court.'
	if live.alarms.get(actor.village,0)>live.clock: return 'Guards alerted. The court is closed.'
	var player:Vector3=world.player.global_position-Vector3.UP*.85
	var point:Vector3=actor.node.global_position
	if live.health<=0 or player.distance_to(point)>=3.3 or not facing(live,actor) or not live.unobstructed(player+Vector3.UP*.55,point+Vector3.UP*1.35):
		return 'Return to the Steward’s desk.'
	if world._inventory.is_creative(): return 'Switch to Survival to sign a deed.'
	# Compare against the displayed snapshot, not just the ID. A survey can
	# lose a parcel or change the available approach following a saved edit.
	if not live.homes.has(actor.village) or not source.call(live,actor.village).has(lot):
		return 'This listing changed. Reopen the register.'
	if spawn(live,lot.bed,false)==null: return 'No safe space beside the bed. Check the house first.'
	return ''

func buy(live,actor:Dictionary,lot:Dictionary) -> String:
	var error:=refusal(live,actor,lot)
	if not error.is_empty(): return error
	var inv:PlayerInventory=live.world._inventory
	var price:int=PRICES[lot.size]
	var key:String='estate/'+lot.id
	if inv.rewards.has(key): return 'You already own this house.'
	if inv.gold<price: return 'Not enough gold.'
	inv.gold-=price
	inv.rewards[key]=[lot.bed.x,lot.bed.y,lot.bed.z]
	if not live.world._save_player():
		inv.rewards.erase(key)
		inv.gold+=price
		return 'Deed not saved. No gold taken.'
	inv.take_dirty()
	live.Coin.jingle(live)
	return ''

func feet(live,key:String) -> Vector3:
	var data=live.world._inventory.rewards.get(key)
	if not data is Array or data.size()!=3: return Vector3.INF
	for n in data:
		if not (n is float or n is int) or not is_finite(n) or absf(n)>16777215: return Vector3.INF
	if data[1]<1 or data[1]>=WorldGen.REGION_HEIGHT-1: return Vector3.INF
	return Vector3(data[0],data[1],data[2])

# The ward supplies a standing position, NOT the prop pivot. Don't step to
# another column: it could already contain a bed, wall or a player's chest.
func spawn(live,bed:Vector3,remount:=true) -> Variant:
	var world=live.world
	if not Beds._clear_column(world,Vector3i(bed.floor())): return null
	if remount: live.decor.stream(bed)
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=world.player.get_node('CollisionShape3D').shape
	probe.exclude=[world.player.get_rid()]
	probe.transform.origin=bed+Vector3.UP*(Beds.FOOT+.01)
	var space:PhysicsDirectSpaceState3D=world.player.get_world_3d().direct_space_state
	if not space.intersect_shape(probe,1).is_empty(): return null
	return probe.transform.origin

func bind_home(live,actor:Dictionary,lot:Dictionary) -> String:
	var error:=refusal(live,actor,lot)
	if not error.is_empty(): return error
	return _claim(live,lot)

# A furnished bed belongs to its mounted lot, not the player's pickup list.
# Match the actual collider; nearby doors and beds behind walls don't count.
func bed_hint(live,use:bool) -> String:
	var world:WorldRoot=live.world
	if not world._inv_loaded or world.player_held_by_stream or live.health<=0: return ''
	if live.homes.is_empty() or not is_instance_valid(world.player): return ''
	var camera:Camera3D=world.player.get_node_or_null('Camera3D')
	if not camera: return ''
	var eye:=camera.global_position
	var aim:=-camera.global_basis.z
	for village in live.homes.values():
		if not is_instance_valid(village) or village.is_queued_for_deletion(): continue
		for lot in village.get_meta('crown_wards',[]):
			if eye.distance_squared_to(lot.bed)>49: continue
			var key:String='estate/'+lot.id
			if feet(live,key)!=lot.bed or not live.CrownWards.loaded(live,village): continue
			var bed:MeshInstance3D=village.get_meta('ward_beds',{}).get(lot.id)
			if not is_instance_valid(bed) or not bed.is_visible_in_tree(): continue
			var reach:float=WorldRoot.raycast_voxel(eye,aim,4).get('dist',4.0)
			var ray:=PhysicsRayQueryParameters3D.create(eye,eye+aim*reach)
			ray.exclude=[world.player.get_rid()]
			var hit:=camera.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or not bed.is_ancestor_of(hit.collider): continue
			var claim=live.state.get(Beds.CLAIM)
			if claim is String and claim==key: return 'Your bed   •   Respawn point'
			if use:
				# A visible bed can outlive a terrain edit until the ward streams out.
				# Check the owned structure, not the vacant-for-sale requirement.
				if not live.CrownWards._accessible(live,village,lot,true):
					live.say('Check the house and clear its entrance. Your respawn has not changed.')
					return 'Home unavailable'
				var error:='No safe space beside the bed.' if spawn(live,lot.bed)==null else _claim(live,lot)
				live.say(error if error!='' else 'Home set • Respawn here after death')
			var bind:='Interact' if world.player.touch_mode else OS.get_keycode_string(Bindings.key('interact'))
			return bind+'   Set home (respawn)'
	return ''

func _claim(live,lot:Dictionary) -> String:
	var key:String='estate/'+lot.id
	if feet(live,key)!=lot.bed: return 'No matching deed. Check with the Steward.'
	var previous=live.state.get(Beds.CLAIM)
	var furniture=live.state.get('home_spawn')
	live.state[Beds.CLAIM]=key
	if live.try_save(): return ''
	if previous==null: live.state.erase(Beds.CLAIM)
	else: live.state[Beds.CLAIM]=previous
	if furniture!=null: live.state.home_spawn=furniture
	return 'Could not save. Your respawn has not changed.'
