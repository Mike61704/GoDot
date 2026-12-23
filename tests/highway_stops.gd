extends SceneTree
const Fixture = preload('res://tests/realms_test.gd').Fixture
const Living = preload('res://scripts/living_world.gd')
const B = Blocks.Id
func _initialize(): run.call_deferred()

func run():
	var w := Fixture.new()
	root.add_child(w)
	w.setup()
	var live = Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var p := Vector3(244.5,99,124.5)
	live.populate(p)
	if not 'highway_stops' in live:
		print('No destination at a legacy road end')
		quit(1)
		return
	var rd:Dictionary=w.regions[Vector2i.ZERO]
	var road:=PackedVector3Array()
	for x in range(231,256):
		road.append(Vector3(x+.5,99,124.5))
		for z in range(113,136):
			var i:=x+256*z
			rd.heightmap[i]=98
			rd.blocks[(i<<8)+98]=B.GRAVEL if abs(z-124)<2 else B.GRASS
			for y in range(99,107): rd.blocks[(i<<8)+y]=B.AIR
	rd.king_roads=[road]
	var stops=live.highway_stops
	stops.tick(live,p)
	assert(stops.active.is_empty())
	var neighbor:Dictionary=rd.duplicate()
	neighbor.king_roads=[PackedVector3Array([Vector3(257.5,99,124.5),Vector3(256.5,99,124.5)])]
	w.regions[Vector2i.RIGHT]=neighbor
	live.clock+=1
	stops.tick(live,p)
	assert(stops.active.is_empty())
	neighbor.erase('king_roads')
	live.clock+=1
	stops.tick(live,p)
	assert(stops.active.size()==1)
	var body=stops.active.values()[0]
	assert(absf(body.position.z-124.5)>=3 and body.get_child_count()>6)
	var point:Vector3=body.position
	# A sloping thatch corner rotates into the second voxel beyond the post.
	var corner:Vector3=body.to_global(Vector3(-1.24,2.63,-1.055))
	var wall:=((floori(corner.x)+256*floori(corner.z))<<8)+floori(corner.y)
	assert(absf(corner.x-point.x)>1.5 or absf(corner.z-point.z)>1.5)
	rd.blocks[wall]=B.BRICK
	live.clock+=1
	stops.tick(live,p)
	assert(not stops.active.has(point) and rd.blocks[wall]==B.BRICK,'roof clips player wall')
	rd.blocks[wall]=B.AIR
	live.clock+=1
	stops.tick(live,p)
	assert(stops.active.has(point))
	body=stops.active[point]
	var i:=((floori(point.x)+256*floori(point.z))<<8)+99
	rd.blocks[i]=B.BRICK
	live.clock+=1
	stops.tick(live,p)
	assert(body.is_queued_for_deletion() and rd.blocks[i]==B.BRICK)
	w.regions.erase(Vector2i.RIGHT)
	live.clock+=1
	stops.tick(live,p)
	assert(stops.active.is_empty())
	live.wayside_huts.active[Vector2i.ZERO]={base=p,title='Ash Lodge'}
	live.wayfinder.tick(live,p+Vector3.UP*26)
	assert(not live.wayfinder.book.places.has('wayhouse/(0, 0)'))
	live.clock+=1
	live.wayfinder.tick(live,p)
	assert(live.wayfinder.book.places.has('wayhouse/(0, 0)'))
	live.wayside_huts.active.clear()
	assert(live.try_save())
	live.free()
	live=Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	assert(live.wayfinder.markers(live).any(func(m): return m.kind=='wayhouse'))
	w.free()
	await process_frame
	print('HIGHWAY_STOPS_OK ',point)
	quit()
