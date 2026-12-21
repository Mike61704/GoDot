extends RefCounted
const Social=preload('res://scripts/social57.gd')
const Border=preload('res://scripts/borderlands.gd')
const Gear=preload('res://scripts/frontier_assets.gd')
const Audio=preload('res://scripts/play_audio.gd')

static func recruit(live,key,base,id,kind,title,points,task:=-1):
	var tag:String=key+id
	if live.actors.has(tag) or points.is_empty(): return
	live.add_actor(tag,'citizen',kind,base+points[0])
	if not live.actors.has(tag): return
	var a:Dictionary=live.actors[tag]
	a.merge({'village':key,'square':base,'routine':'work','sleeping':false,'title':title,'circuit':points,'index':0,'pause':0.0,'job':task,'activity':title,'watch':kind in ['guard','knight','hunter'],'ranged':kind=='hunter'})
	if title=='Traveler':
		a.away=live.clock+(0 if id.ends_with('0') else 7+posmod(tag.hash(),9))
		a.node.visible=live.clock>=a.away
		a.meal=MeshInstance3D.new()
		a.meal.mesh=Gear.model(529)
		a.node.torso.get_node('LeftArm/LeftHand').add_child(a.meal)
		Gear.fit(a.meal,.25,Vector3(0,-.08,.14))
		a.meal.hide()
	if title=='Child':
		a.base_scale=Vector3.ONE*.64
		a.node.scale=a.base_scale
		var head=a.node.torso.get_node('Head')
		head.scale*=1.22
		if head.has_node('Beard'): head.get_node('Beard').hide()
	if title=='King':
		a.node.rotation.y=PI
		var head=a.node.torso.get_node('Head')
		for i in 6:
			var jewel:=MeshInstance3D.new()
			var mesh:=BoxMesh.new()
			mesh.size=Vector3(.62,.105,.61) if i==0 else Vector3(.085,.15,.09)
			jewel.mesh=mesh
			jewel.material_override=StandardMaterial3D.new()
			jewel.material_override.albedo_color=Color('ffc13b')
			head.add_child(jewel)
			jewel.position=Vector3(0,.49,0) if i==0 else Vector3((i-3)*.13,.59,.26)

static func points(row:Array)->Array:
	var route:=[]
	for p in row: route.append(Vector3(p[0],0,p[1]))
	return route

static func populate(live,key,base,hamlet:bool):
	if hamlet:
		recruit(live,key,base,'grower','farmer','Crofter',points([[-6,1],[-3,2],[-3,8],[-3,2]]),3)
		recruit(live,key,base,'miller','villager','Miller',points([[6,2],[0,0],[-7,0],[0,0]]),2)
		recruit(live,key,base,'keeper','guard','Warden',points([[-10,0],[10,0]]),6)
		Social.populate(live,key,base,true)
		return
	var routes:=[[[ -31,0],[-15,0],[-25,0]],[[30,0],[12,0],[22,0]],[[0,-54],[0,-34],[10,-34],[0,-34]],[[0,24],[0,0],[-8,0],[0,0]]]
	for i in 4:
		var post:Vector2i=Border.POSTS[i]
		recruit(live,key,base,'watch'+str(i),'guard','March watch',points(routes[i]),6)
		recruit(live,key,base,'lookout'+str(i),'hunter','Tower archer',[Vector3(post.x,6,post.y+1)],6)
	for i in 3:
		var route:=points([[-18,16],[-13,16],[-12,19],[-19,19]])
		for j in i: route.push_back(route.pop_front())
		recruit(live,key,base,'child'+str(i),'villager','Child',route)
		var child:Dictionary = live.actors.get(key+'child'+str(i),{})
		if not child.is_empty() and not child.has('friend'):
			child.friend = key+'child'+str((i+1)%3)
			child.seat = i
			child.it = i==0
	for i in 2:
		var entry:=(-35 if i==0 else 35)
		var path:=points([[entry,0],[0,0],[0,-34],[-7,-34],[-7,-40],[-7,-43],[-8 if i==0 else -6,-43],[-7,-43],[-7,-40],[-7,-34],[0,-34],[0,0],[-entry,0]])
		recruit(live,key,base,'traveler'+str(i),'villager','Traveler',path)
	for title in live.homes[key].get_meta('stations',{}):
		var name:String=title.to_lower()
		var kind:='villager'
		if 'archer' in name: kind='hunter'
		elif 'knight' in name or 'guard' in name: kind='knight'
		elif 'smith' in name: kind='blacksmith'
		elif 'cook' in name: kind='innkeeper'
		elif name=='bard': kind='bard'
		var posts:Array=live.homes[key].get_meta('stations')[title]
		if name in ['knight','archer']:
			for i in posts.size():
				var id:String='court/'+name+str(i)
				recruit(live,key,base,id,kind,title.capitalize(),[posts[i]],6)
				if live.actors.has(key+id) and live.actors[key+id].index==0 and live.actors[key+id].pause==0:
					live.actors[key+id].node.rotation.y=PI if name=='knight' or i<2 else 0.0
		else:
			recruit(live,key,base,'court/'+title,kind,title.capitalize(),posts,{'blacksmith':0,'knight':6,'innkeeper':1}.get(kind,-1))

	Social.populate(live,key,base,false)

static func defend(live,a,dt)->bool:
	var pos:Vector3=a.node.position
	if live.alarms.get(a.village,0)>live.clock and pos.distance_to(live.world.player.global_position)<20 and not a.ranged:
		live.respond(a,dt)
		return true
	var foe:Dictionary=live.nearest(a,['enemy'],21 if a.ranged else 10)
	if foe.is_empty() and live.clock<a.get('assist_end',0): foe=live.actors.get(a.support,{})
	if foe.is_empty() or pos.distance_to(foe.node.position)>23: return false
	if live.clock>=a.get('call',0):
		a.call=live.clock+2
		for helper in live.actors.values():
			if helper.get('watch',false) and a.village==helper.village and pos.distance_to(helper.node.position)<17:
				helper.support=foe.key
				helper.assist_end=live.clock+4
	a.activity='Defending'
	a.node.task=-1
	if not a.ranged:
		live.hunt(a,foe)
		if pos.distance_to(a.goal)>1.5: live.walk(a,dt,4)
		return true
	var dir:Vector3=foe.node.position-pos
	a.node.rotation.y=atan2(dir.x,dir.z)
	var start:=pos+Vector3.UP*1.4
	var end:Vector3=foe.node.position+Vector3.UP
	if live.clock>=a.attack and live.unobstructed(start,end) and live.contact(a,foe.key):
		Audio.emit(live.field,'combat.bow',start,.45)
		var shaft:=MeshInstance3D.new()
		var mesh:=BoxMesh.new()
		mesh.size=Vector3(.045,.045,.72)
		shaft.mesh=mesh
		live.add_child(shaft)
		shaft.position=start
		shaft.look_at(end,Vector3.RIGHT if absf(dir.normalized().y)>.99 else Vector3.UP)
		var tween=shaft.create_tween()
		tween.tween_property(shaft,'position',end,.21)
		tween.tween_callback(shaft.queue_free)
		live.hit(foe,3)
		a.attack=live.clock+2.5
	return true

static func tick(live,a,dt):
	if a.watch and defend(live,a,dt): return
	var traveler:bool=a.title=='Traveler'
	var child:bool=a.title=='Child'
	if child: a.node.visible=live.world._time>.24 and live.world._time<.77
	if traveler: a.node.visible=live.clock>=a.get('away',0)
	if not a.node.visible: return
	if live.clock<a.pause: return
	if traveler: a.meal.hide()
	a.node.task=-1
	a.activity='Playing tag' if child else ('On patrol' if a.watch else 'Walking')
	a.goal=a.square+a.circuit[a.index]
	if a.node.position.distance_to(a.goal)>.46:
		live.walk(a,dt,3.7 if child else (3.1 if traveler else 2.25))
		return
	if traveler and a.index==6:
		a.meal.show()
		a.node.task=1
		a.activity='Supper'
		a.pause=live.clock+9
		a.node.rotation.y=-PI/2 if a.key.ends_with('0') else PI/2
	elif traveler and a.index==a.circuit.size()-1:
		a.node.visible=false
		a.away=live.clock+12+posmod(a.key.hash()+int(live.clock),23)
		a.circuit.reverse()
	elif not traveler:
		a.node.task=a.job
		a.activity='Playing tag' if child else ('Standing watch' if a.watch else 'Working')
		a.pause=live.clock+(.35 if child else 2.5+posmod(a.key.hash()+a.index,4))
	a.index=(a.index+1)%a.circuit.size()

static func tend(live,a,dt,i):
	if not a.has('next_round'): a.next_round=live.clock+4+posmod(a.key.hash(),6)
	if live.clock<a.next_round or i==6: return
	var offsets:=[Vector3(0,0,-1.45),Vector3(0,0,2.5),Vector3(1.6,0,0),Vector3(0,0,1.7),Vector3(0,0,-2),Vector3(-1.5,0,0),Vector3.ZERO,Vector3(0,0,-1.65)]
	a.goal+=offsets[i]
	a.tending=true
	if a.node.position.distance_to(a.goal)>.46:
		a.node.task=-1
		live.walk(a,dt,1.45)
	else: a.node.task=i
	if live.clock>a.next_round+4:
		a.tending=false
		a.next_round=live.clock+8
