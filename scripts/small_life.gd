extends RefCounted
## Transient scenery only. Never add to the combat roster or write region data.
const Audio = preload("res://scripts/play_audio.gd")
const B = Blocks.Id
var art := preload("res://scripts/small_life_art.gd").new()
var rng := RandomNumberGenerator.new()
var bird: MeshInstance3D
var song: AudioStreamPlayer3D
var wait := 1.2
var elapsed := 0.0
var center := Vector3.ZERO
var across := Vector3.RIGHT
var forward := Vector3.FORWARD
var called := false
var nests:Array[MeshInstance3D] = []
var scan := 0.0
var time := 0.0
var flowers:Array[Vector3] = []
var hives:Array[Vector3] = []
var swarm:Array[MeshInstance3D] = []
var butterflies:Array[MeshInstance3D] = []
var buzz:AudioStreamPlayer3D

func tick(live,p:Vector3,dt:float):
	var world = live.world
	var day:bool = world._time>=.23 and world._time<=.77
	var ground := _height(world,floori(p.x),floori(p.z))
	var above := ground>=0 and ground<=p.y+3
	scan -= dt
	if above and scan<=0:
		scan = .65
		_scan(live,p)
	if not above:
		for nest in nests: nest.hide()
		scan = 0
	if not day or not above:
		if bird: bird.hide()
		for node in swarm: node.hide()
		for node in butterflies: node.hide()
		if buzz and buzz.playing: buzz.stop()
		if is_instance_valid(song):
			song.stop()
			song.queue_free()
			song = null
		return
	_flyby(live,p,dt)
	time += dt
	_dance(live,flowers,butterflies,false)
	_dance(live,hives,swarm,true)
	_hum(live,p,dt)

func _height(world,x:int,z:int) -> int:
	var rd:Variant = world.regions.get(Vector2i(x>>8,z>>8))
	if not rd is Dictionary or not rd.has("heightmap"): return -1
	return rd.heightmap[(x&255)+(z&255)*256]

func _flap(node:Node3D,angle:float):
	node.get_child(0).rotation.z = -angle
	node.get_child(1).rotation.z = angle

func _flyby(live,p:Vector3,dt:float):
	if not bird or not bird.visible:
		wait -= dt
		if wait>0: return
		var camera:Camera3D = live.get_viewport().get_camera_3d()
		if not camera: return
		forward = -camera.global_basis.z.slide(Vector3.UP).normalized()
		if forward.is_zero_approx(): return
		across = forward.cross(Vector3.UP)*(-1 if rng.randf()<.5 else 1)
		center = p + forward*rng.randf_range(9,13) + Vector3.UP*5
		# Choose a clear arc over the loaded canopy before entering view.
		wait = 3
		for i in range(-24,25,2):
			var q := center + across*i + forward*(.012*i*i)
			var h := _height(live.world,floori(q.x),floori(q.z))
			if h<0 or h>p.y+10: return
			center.y = maxf(center.y,h+3)
		if not bird:
			bird = art.make("Songbird")
			live.add_child(bird)
		bird.show()
		elapsed = 0
		called = false
		wait = rng.randf_range(18,39)
	elapsed += dt
	var x := elapsed*6-24
	var q := center + across*x + forward*(.012*x*x)
	q.y += sin(elapsed*1.8)*.48 + sin(elapsed*27)*.04
	var h := _height(live.world,floori(q.x),floori(q.z))
	if x>24 or h<0 or q.y<h+1.9 or q.distance_squared_to(p)>1600:
		bird.hide()
		return
	bird.look_at_from_position(q,q+across+forward*.024*x+Vector3.UP*.14*cos(elapsed*1.8))
	bird.rotate_object_local(Vector3.BACK,.18*across.cross(forward).y)
	var stroke := smoothstep(-.6,.16,sin(elapsed*3.1))
	_flap(bird,.12+.97*stroke*sin(elapsed*27))
	if not called and x>=-5 and q.distance_squared_to(p)<400:
		called = true
		song = Audio.emit(live.field,"robin.dawn_song",q,12)
		if is_instance_valid(song):
			song.unit_size = 9
			song.attenuation_filter_db = 0
			song.pitch_scale = rng.randf_range(.93,1.08)
	if is_instance_valid(song): song.global_position = q

func _scan(live,p:Vector3):
	var previous := flowers.duplicate()
	flowers.clear()
	hives.clear()
	for village in live.homes.values():
		var street = village.get_node_or_null("StreetDetails")
		if not street: continue
		for node in street.get_children():
			var kind:String = node.get_meta("kind","")
			_prop(node,1001 if kind=="flowers" else kind.to_int(),p)
	for key in live.decor.pieces:
		_prop(live.decor.pieces[key],int(live.decor.records[key][0]),p)
	_meadow(live,p)
	flowers.sort_custom(func(a,b): return a.distance_squared_to(p)<b.distance_squared_to(p))
	hives.sort_custom(func(a,b): return a.distance_squared_to(p)<b.distance_squared_to(p))
	if flowers.size()>5: flowers.resize(5)
	# Keep the same butterfly on each retained bloom as the player walks by.
	for i in mini(previous.size(),flowers.size()):
		var j := flowers.find(previous[i])
		if j>=0 and j!=i:
			flowers[j] = flowers[i]
			flowers[i] = previous[i]
	if hives.size()>2: hives.resize(2)

func _prop(node:Node3D,id:int,p:Vector3):
	if id!=1084 and (id<1000 or id>1008): return
	if not node.is_visible_in_tree() or node.global_position.distance_squared_to(p)>144: return
	var top := .55
	if node is MeshInstance3D: top = node.get_aabb().end.y*node.scale.y
	if id==1084: hives.append(node.global_position+Vector3.UP*top)
	else: flowers.append(node.global_position+Vector3.UP*top)

func _dance(live,spots:Array[Vector3],pool:Array[MeshInstance3D],bees:bool):
	var per_spot := 3 if bees else 1
	var total := spots.size()*per_spot
	while pool.size()<total:
		var model := "Bee" if bees else ("ButterflyBlue" if pool.size()%2==0 else "ButterflyAmber")
		var node := art.make(model)
		node.name += str(pool.size())
		live.add_child(node)
		pool.append(node)
	for i in pool.size():
		var node := pool[i]
		if i>=total:
			node.hide()
			continue
		var anchor := spots[floori(float(i)/per_spot)]
		var t := time*((2.8 if bees else 1.42)+.09*i)+i*2.24
		var radius := .43+.23*sin(t*1.45)
		var q := anchor + Vector3(cos(t)*radius,.32+.19*sin(t*2.3),sin(t)*radius)
		var y := _height(live.world,floori(q.x),floori(q.z))
		node.visible = y>=0 and q.y>y+1.12
		if not node.visible: continue
		node.position = q
		node.rotation = Vector3(.23*cos(t*2.3),PI-t,.21*sin(t))
		_flap(node,.67+.62*sin(time*(74 if bees else 31)+i))

func _hum(live,p:Vector3,dt:float):
	if AudioServer.get_driver_name()=="Dummy" and not live.get_tree().has_meta("audio_probe"): return
	var near := not hives.is_empty() and p.distance_squared_to(hives[0])<64
	if near and not buzz:
		buzz = AudioStreamPlayer3D.new()
		buzz.name = "HiveBuzz"
		var insects:AudioStreamOggVorbis = preload("res://assets/field_audio/wilds.insects.ogg").duplicate()
		insects.loop = true
		buzz.stream = insects
		buzz.bus = "Ambience"
		buzz.unit_size = 2.6
		buzz.max_distance = 9
		buzz.volume_linear = 0
		live.add_child(buzz)
	if not buzz: return
	if near:
		buzz.global_position = hives[0]
		# Shift the existing insect chorus (~6.8 kHz) into wing harmonics.
		buzz.pitch_scale = .064+.004*sin(time*5)+.002*sin(time*13)
		if not buzz.playing: buzz.play()
	buzz.volume_linear = move_toward(buzz.volume_linear,.32 if near else 0.0,dt)
	if not near and buzz.volume_linear<.001: buzz.stop()

# Scan a fixed window, never generate a chunk or write a hive into a save.
func _meadow(live,p:Vector3):
	var world = live.world
	var wild := true
	for villages in [live.homes,live.hamlets]:
		for village in villages.values():
			if village.global_position.distance_squared_to(p)<64*64: wild = false
	var pair := Vector3i.ZERO
	var best := INF
	for x in range(floori(p.x)-10,floori(p.x)+11):
		for z in range(floori(p.z)-10,floori(p.z)+11):
			var y := _height(world,x,z)
			if y<0 or absf(y-p.y)>5: continue
			# Generation leaves height at grass; edits can raise it to the bloom.
			if world.get_block_world(x,y,z)==B.GRASS: y += 1
			var id:int = world.get_block_world(x,y,z)
			if id<B.FLOWER_RED or id>B.FLOWER_ORANGE: continue
			var flower := Vector3(x+.5,y+.82,z+.5)
			flowers.append(flower)
			if not wild or hash(Vector3i(x,live.gen._seed,z))%17!=0: continue
			var dist := flower.distance_squared_to(p)
			if not nests.is_empty() and nests[0].visible and nests[0].position==Vector3(x+1.5,y,z+.5): dist = -1
			if dist>=best or not _free(world,x+1,y,z) or not _free(world,x+2,y,z): continue
			var occupied := false
			for item in live.decor.pieces.values():
				if item.global_position.distance_squared_to(flower+Vector3(1.5,-.82,0))<4:
					occupied = true
					break
			if occupied: continue
			pair = Vector3i(x+1,y,z)
			best = dist
	if best==INF:
		for nest in nests: nest.hide()
		return
	for i in 2:
		if nests.size()<=i:
			var model := MeshInstance3D.new()
			model.mesh = art.nest()
			model.name = "WildHive"+str(i)
			model.scale = Vector3.ONE*(1.0 if i==0 else .8)
			model.rotation.y = -.22 if i==0 else .35
			live.add_child(model)
			nests.append(model)
		var nest := nests[i]
		nest.position = Vector3(pair)+Vector3(.5+i,0,.5)
		nest.show()
		_prop(nest,1084,p)

func _free(world,x:int,y:int,z:int) -> bool:
	return world.get_block_world(x,y-1,z)==B.GRASS and world.get_block_world(x,y,z)==B.AIR and world.get_block_world(x,y+1,z)==B.AIR
