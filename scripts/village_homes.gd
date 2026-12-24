extends Node3D

const Gear = preload("res://scripts/frontier_assets.gd")
const Flame = preload("res://scripts/torch_model.gd")
const LOTS = [Vector3(-16,0,-7),Vector3(-6,0,-7),Vector3(6,0,-7),Vector3(16,0,-7),Vector3(-16,0,8)]
const ROOMS = {"farmer":0,"hunter":0,"merchant":1,"bard":1,"blacksmith":2,"healer":3,"guard":4,"innkeeper":4}
const SECOND = ["hunter","bard","guard"]
const Kit = preload("res://scripts/house_kit.gd")
var modern := false
var doors := []
var notices := []
var beds := {}
var windows := []
var standards := []
var torches := []
var lamps := []
var time := 0.0
var guild := preload("res://scripts/guild_fittings.gd").new()

func prop(id:int,p:Vector3,yaw:=0.0,solid:=false) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = Gear.model(id)
	add_child(item)
	item.position = p
	item.rotation.y = yaw
	if id==619: notices.append(item)
	preload('res://scripts/open_flames.gd').mount(item,id)
	preload('res://scripts/candle_fx.gd').mount(item,id)
	if solid:
		var box := item.mesh.get_aabb()
		collider(item,box.get_center(),box.size*.96)
	return item

static func collider(parent:Node3D,p:Vector3,size:Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	parent.add_child(body)
	body.add_child(shape)
	shape.position = p

func lamp(p:Vector3,energy:float,radius:float) -> void:
	var light := OmniLight3D.new()
	add_child(light)
	light.light_color = Color("ffb665")
	light.omni_range = radius
	light.position = p
	light.light_energy = energy
	lamps.append([light,energy])

const Shire = preload('res://scripts/shire_streets.gd')
var district:Shire

func build_square(layout:Dictionary) -> void:
	if Shire.applies(layout): district=Shire.new(layout)
	build()

func build() -> void:
	guild.build(self)
	if modern: Kit.guild(self)
	Kit.guild_stairs(self)
	if district:
		district.dress(self)
		return
	for i in LOTS.size(): cottage(i)
	prop(616,Vector3(3.5,0,2.5),PI,true)
	prop(521,Vector3(5,0,2.85),0,true)
	prop(528,Vector3(2.08,0,2.94))
	prop(519,Vector3(-2.5,0,3),PI,true)
	# Street-facing smithy beside the blacksmith's front door.
	prop(628,Vector3(4,0,-2.65),0,true)
	prop(532,Vector3(2.8,0,-2.45),PI*.5)
	prop(630,Vector3(8,1,-3.3))
	lamp(Vector3(4,1.35,-1.9),3.4,5)
	light_street([Vector3(-20,0,-2),Vector3(-11,0,2),Vector3(-2,0,-2),Vector3(9,0,2),Vector3(19,0,-2),Vector3(25,0,2)])

func light_street(points:Array) -> void:
	for point in points:
		var post := MeshInstance3D.new()
		post.mesh = BoxMesh.new()
		post.mesh.size = Vector3(.16,1.75,.16)
		post.material_override = StandardMaterial3D.new()
		post.material_override.albedo_color = Color("613824")
		add_child(post)
		post.position = point+Vector3.UP*.875
		collider(post,Vector3.ZERO,post.mesh.size)
		var flame := Flame.new(false,float(torches.size()))
		add_child(flame)
		flame.position = point+Vector3.UP*1.72
		flame.light.omni_range = 8
		torches.append(flame)

func cottage(i:int) -> void:
	add_cottage(LOTS[i],i,i)

# Extra lots share fittings but never change the five resident room indices.
func add_cottage(c:Vector3,variant:int,room:=-1,w:=3,d:=3) -> void:
	if modern: Kit.cottage(self,c,variant)
	var front := 1 if c.z<=0 else -1
	var entry := c+Vector3(0,0,d*front)
	var door := prop(500,entry+Vector3(-.5*front,0,.32*front),0 if front>0 else PI)
	collider(door,Vector3(.5,1,0),Vector3(.98,2,.12))
	doors.append({"node":door,"point":entry,"yaw":door.rotation.y,"manual":false,"timer":0.0,"open":false})
	for side in [-1,1]:
		for x in [1-w,w-1]:
			window(c+Vector3(x,1,side*d),0 if side>0 else PI)
		window(c+Vector3(side*w,1,0),side*PI*.5)
	var yaw := 0.0 if front>0 else PI
	var rear:=c-Vector3.BACK*(d-3)*front
	var porch:=c+Vector3.BACK*(d-3)*front
	if room<0: bed(c+Vector3(-1.8,0,-1.3*front),yaw)
	for role in ROOMS:
		if ROOMS[role]!=room: continue
		var pos := rear+Vector3(w-1.2 if role in SECOND else 1.2-w,0,-1.3*front)
		bed(pos,yaw)
		beds[role] = pos
	prop(507,rear+Vector3(0,0,-2.12*front),yaw,true)
	prop(523,rear+Vector3(0,1.1,-2.29*front),yaw)
	prop(524,rear+Vector3(-.22,1.485,-2.26*front),yaw)
	prop(577 if variant==3 else 528,rear+Vector3(.2,1.485,-2.26*front),yaw).scale = Vector3.ONE*.75
	prop(526 if variant%2 else 568,rear+Vector3(.94,1.55,-2.31*front),yaw)
	lamp(rear+Vector3(0,1.83,-1.84*front),1.4,3.2)
	prop(527,c+Vector3(0,.015,.55*front))
	var table := porch+Vector3(1.36,0,1.88*front)
	if modern:
		var feast := prop(934,table,yaw)
		collider(feast,Vector3(0,.4,0),Vector3(1.88,.8,.8))
		prop(932,table-Vector3(0,0,.84*front),yaw,true)
		prop(900 if variant%2 else 942,porch+Vector3(-1.78,0,2.12*front),yaw+PI,true)
	else:
		prop(518,table,0,true)
		prop(517,table-Vector3(0,0,.84*front),0 if front>0 else PI,true)
		prop(528,table+Vector3(-.42,.84,0)).scale = Vector3.ONE*.68
		prop(525,table+Vector3(.45,.84,0))
		prop(520,porch+Vector3(-1.78,0,2.18*front),PI if front>0 else 0,true)
	prop(524,porch+Vector3(-.93,2.05,3.68*front))
	lamp(porch+Vector3(.46,1.86,.75*front),3.6,5.2)
	lamp(porch+Vector3(-.93,2.3,3.91*front),1.7,3.6)

func bed(pos:Vector3,yaw:float) -> void:
	if modern:
		var frame := prop(940,pos,yaw)
		collider(frame,Vector3(0,.31,0),Vector3(1.35,.62,1.9))
	else:
		prop(516,pos,yaw,true)

func window(at:Vector3,yaw:float) -> void:
	var offset := Vector3(0,0,.4) if modern else Vector3(-.5,0,.39)
	var item := prop(872 if modern else 502,at+offset.rotated(Vector3.UP,yaw),yaw)
	windows.append([item,at])

func refresh(world) -> void:
	# Cloth may also hang on an old keep. Hide it on a mined or built-over
	# facade; the crest is never a solid prop and never writes back terrain.
	for flag in standards:
		var at:=Vector3i((global_position+flag.position).floor())
		flag.visible=true
		for y in range(at.y-2,at.y+2):
			if world.get_block_world(at.x,y,at.z)!=Blocks.Id.AIR or world.get_block_world(at.x,y,at.z+1) not in [Blocks.Id.ASHLAR,Blocks.Id.STONE_BRICKS]:
				flag.visible=false
				break
	for pair in windows:
		var p := Vector3i((global_position+pair[1]).floor())
		pair[0].visible = world.get_block_world(p.x,p.y,p.z)==Blocks.Id.GLASS

func nearby(p:Vector3) -> Dictionary:
	for door in doors:
		if (p-global_position).distance_to(door.point)<1.9: return door
	return {}

func tick(dt:float,day:float,p:Vector3) -> void:
	time += dt
	if guild.brazier: guild.animate(time)
	var dusk := 1.0-smoothstep(.19,.27,minf(day,1-day))
	for flame in torches:
		flame.animate(time,Basis.IDENTITY)
		flame.light.light_energy *= .18+.82*dusk
	for pair in lamps:
		pair[0].light_energy = pair[1]*(.7+.3*dusk)*(.98+.02*sin(time*7))
	for door in doors:
		door.timer = maxf(0,door.timer-dt)
		door.open = door.manual or door.timer>0 or (door.open and (p-global_position).distance_to(door.point)<.83)
		door.node.rotation.y = move_toward(door.node.rotation.y,door.yaw+(PI*.5 if door.open else 0),dt*5.8)