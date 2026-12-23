extends SceneTree
const Decor=preload('res://scripts/furnishings.gd')
const Arena=preload('res://tests/building_kit.gd').Arena
const Gear=preload('res://scripts/frontier_assets.gd')
class Lake extends Arena:
	func get_block_world(_x:int,y:int,_z:int):
		return Blocks.Id.WATER if y<0 else Blocks.Id.AIR
class Wall extends Arena:
	func get_block_world(x:int,y:int,z:int):
		if x==-1 and z==0 and y==-1: return Blocks.Id.AIR
		return Blocks.Id.STONE if y<0 or z==-1 or y==6 else Blocks.Id.AIR
func _initialize(): run.call_deferred()
func run():
	var w:=Arena.new()
	root.add_child(w)
	w.add_child(w._inventory)
	var d:=Decor.new()
	w.add_child(d)
	d.setup(w,{})
	for id in range(500,541)+range(548,552)+range(586,634):
		var mesh:=Gear.model(id)
		if OS.has_environment('KIT_SCAN'): print(id,' ',Items.item_name(id),' ',mesh.get_aabb() if mesh else 'missing')
	assert(d.has_method('preview'),'No placement preview')
	var p:=Vector3.ONE*10
	assert(700 in d.IDS)
	for id in range(800,1190):
		assert(id in d.IDS and Gear.model(id)!=null and Items.icon(id)!=null,'Missing kit '+str(id))
	for id in d.IDS:
		assert(id in d.IDS,Items.item_name(id))
		w._inventory.add(id)
		for turn in 4:
			d.turns=turn
			assert(d.preview(id,Vector3i.ZERO,Vector3.FORWARD,p),str(id))
			assert(w._inventory.count_of(id)==1)
			var transform_before:Transform3D=d.ghost.transform
			assert(d.place(id,Vector3i.ZERO,Vector3.FORWARD,p),str(id))
			assert(d.pieces[str(Vector3i.ZERO)].transform.is_equal_approx(transform_before))
			assert(not d.preview(id,Vector3i.ZERO,Vector3.FORWARD,p))
			assert(d.take(str(Vector3i.ZERO)))
			await physics_frame
		w._inventory.remove(id)
	var wall:=Wall.new()
	var lake:=Lake.new()
	root.add_child(lake)
	lake.add_child(lake._inventory)
	lake._inventory.set_creative(true)
	var dock:=Decor.new()
	lake.add_child(dock)
	dock.setup(lake,{})
	assert(not dock.place(800,Vector3i.ZERO,Vector3.FORWARD,p))
	assert(dock.place(1092,Vector3i.ZERO,Vector3.FORWARD,p))
	assert(dock.place(1180,Vector3i(5,0,0),Vector3.FORWARD,p))
	root.add_child(wall)
	wall.add_child(wall._inventory)
	var mounted:=Decor.new()
	wall.add_child(mounted)
	mounted.setup(wall,{})
	wall._inventory.set_creative(true)
	assert(not mounted.preview(518,Vector3i.ZERO,Vector3.FORWARD,p),'Partial support')
	assert(mounted.has_method('supports'),'Missing wall support')
	assert(mounted.call("place",732,Vector3i(0,2,0),Vector3.FORWARD,p,Vector3i.BACK))
	assert(mounted.supports(Vector3i(0,2,-1)))
	assert(mounted.call("place",735,Vector3i(2,5,0),Vector3.FORWARD,p,Vector3i.DOWN))
	assert(mounted.supports(Vector3i(2,6,0)))
	for id in [515,594]:
		var cell:=Vector3i(10 if id==515 else 14,2,0)
		assert(mounted.place(id,cell,Vector3.FORWARD,p,Vector3i.BACK),'Unsupported span from solid hinge')
		assert(mounted.supports(cell+Vector3i.FORWARD))
	assert(mounted.place(603,Vector3i(5,0,2),Vector3.FORWARD,p))
	assert(mounted.pieces[str(Vector3i(5,0,2))].has_node('Smoke'))
	var inv=w._inventory
	inv.set_creative(true)
	assert(d.place(507,Vector3i.ZERO,Vector3.FORWARD,p))
	inv.storage[str(Vector3i.ZERO)]=[{'id':350,'count':2}]
	assert(not d.take(str(Vector3i.ZERO)))
	assert(d.place(514,Vector3i(3,0,0),Vector3.FORWARD,p))
	var walker:=CharacterBody3D.new()
	w.add_child(walker)
	walker.position=Vector3(3.5,.85,.8)
	preload('res://scripts/build_mechanisms.gd').climb({'world':{'player':walker},'decor':d})
	assert(walker.velocity.y>0)
	inv.storage={'cell':[[350,2]]}
	var restored=JSON.parse_string(JSON.stringify(inv.save_data()))
	inv.load_data({})
	assert(inv.storage.is_empty())
	inv.load_data(restored)
	assert(inv.storage.cell[0][1]==2)
	print('CONSTRUCTOR_OK pieces=',d.IDS.size())
	quit()
