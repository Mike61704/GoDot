extends RefCounted
const Cycle=preload('res://scripts/vault_cycle.gd')
const Vault=preload('res://scripts/deep_vault.gd')
const Audio=preload('res://scripts/play_audio.gd')
const Trial=preload('res://scripts/warden_trial.gd')
const RUNES=['Ash','Sun','Moon','Thorn']
const CLUES=['','rises at dawn','rules the tides','guards the rose']
const GUARDS=['skeleton','witch','zombie','giant_spider','sorcerer','orc','ghost','dark_knight']
const CENTER=Vector3(.5,0,.5)
var plans:={}
var active:={}
var warning:=-1.0
var plate:=Vector3.INF
var ready:=0.0
var next_echo:=0.0

func answer(plan:Dictionary,i:int)->int:
	return 1+posmod(plan.entry.x+plan.entry.z+plan.style+i,3)

func rune(live,key:String)->int:
	var value:Variant=live.state.get(key,0)
	if (value is int or value is float) and value>=0 and value<=3 and int(value)==value: return int(value)
	return 0

func solved(live,v:Dictionary)->bool:
	for i in 2:
		if rune(live,v.key+str(i))!=answer(v.plan,i): return false
	return true

func scan(live,p:Vector3):
	for cell in plans.keys():
		if not live.world.regions.has(cell): plans.erase(cell)
	for cell in active.keys():
		if not plans.has(cell) or p.distance_to(active[cell].middle)>114:
			active[cell].root.queue_free()
			active.erase(cell)
	for cell in live.world.regions:
		if not plans.has(cell):
			var region:Variant=live.world.regions[cell]
			if not region is Dictionary: continue
			var plan:=Vault.plan(live.gen,cell.x,cell.y,region.get('vault_version',1)) if region.get('sites53',false) else {}
			plans[cell]=plan
		var data:Dictionary=plans[cell]
		if data.is_empty(): continue
		if active.has(cell): Cycle.record(live,active[cell])
		if Cycle.reopen(live,cell,data,p) and active.has(cell):
			active[cell].root.queue_free()
			active.erase(cell)
		var base:=Vector3(cell.x*256,0,cell.y*256)
		var middle:=base+Vector3(data.rooms[0])+Vector3.BACK*22
		if p.distance_to(middle)>102: continue
		if not active.has(cell):
			var node:=Node3D.new()
			live.add_child(node)
			node.position=base
			Vault.dress(node,data,live.world.regions[cell])
			var v:={'root':node,'middle':middle,'plan':data,'base':base+CENTER,'key':Cycle.prefix(cell),'labels':[]}
			active[cell]=v
			if data.has('shortcuts') and preload('res://scripts/vault_traversal.gd').intact(live.world.regions[cell],data.shortcuts[0]):
				preload('res://scripts/vault_bridge.gd').mount(live,v)
			v.cleared=Cycle.death_day(live.state,v.key)>0
			for i in 2:
				var label:=Label3D.new()
				label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
				label.modulate=Color('ffd999')
				label.visibility_range_end=10
				label.position=Vector3(data.switches[i])+CENTER+Vector3.UP*1.65
				node.add_child(label)
				v.labels.append(label)
			if not solved(live,v): v.door=gate(node,Vector3(data.gate)+CENTER)
			refresh(live,v)
		spawn(live,active[cell],p)

func spawn(live,v:Dictionary,p:Vector3):
	var data:Dictionary=v.plan
	if absf(p.y-data.boss.y)>9: return
	var boss:Vector3=v.base+Vector3(data.boss)
	var resting := Cycle.death_day(live.state,v.key) > 0
	if solved(live,v) and p.distance_to(boss)<40:
		if resting:
			if not live.state.has(v.key+'loot'): live.add_actor(v.key+'loot','loot','treasure',v.base+Vector3(data.loot))
		else:
			live.add_actor(v.key+'warden','boss',['necromancer','sorcerer','witch','dark_knight'][data.style],boss,data.tier)
	# The broken crossings are optional. A sentinel defends each far landing;
	# circling around the maze instead of jumping is also a valid solution.
	for i in range(2,data.get('shortcuts',[]).size(),2):
		var edge:Array=data.shortcuts[i]
		var mid:Vector3i=(edge[0]+edge[1])/2
		var d:Vector3i=(edge[1]-edge[0]).sign()
		var cache:Vector3=v.base+Vector3(mid+d*3)+Vector3.UP
		var prefix:String=v.key+'cache'+str(i)+'/'
		if p.distance_to(cache)>24 or live.state.has(prefix+'loot'): continue
		if live.state.has('dead/'+prefix+'warden'):
			if live.clear_body(cache,.22): live.add_actor(prefix+'loot','loot','treasure',cache)
		else:
			var guard:Vector3=v.base+Vector3(edge[1])
			if live.clear_body(guard,.32): live.add_actor(prefix+'warden','enemy','dark_knight' if i==2 else 'giant_spider',guard,data.tier+1)
			live.Orders.drill(live,prefix+'warden',data.tier)
	for i in data.spawns.size():
		var guard_key:String=v.key+'guard'+str(i)
		if resting and live.state.has('dead/'+guard_key): continue
		var pos:Vector3=v.base+Vector3(data.spawns[i])
		if pos.distance_to(p)>45 or not live.clear_body(pos,.3): continue
		live.add_actor(guard_key,'enemy',GUARDS[(i+data.style)%GUARDS.size()],pos,data.tier+int(pos.distance_to(boss)<27))
		live.Orders.drill(live,guard_key,data.tier)

func gate(parent:Node3D,pos:Vector3)->StaticBody3D:
	var body:=StaticBody3D.new()
	body.position=pos+Vector3.UP*1.5
	parent.add_child(body)
	var shape:=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(3,3,.35)
	body.add_child(shape)
	for i in range(-4,7):
		var bar:=MeshInstance3D.new()
		bar.mesh=BoxMesh.new()
		bar.mesh.size=Vector3(.15,3,.21) if i<5 else Vector3(3,.18,.31)
		bar.position=Vector3(i*.34,0,0) if i<5 else Vector3(0,-.9+(i-5)*1.8,0)
		var metal:=StandardMaterial3D.new()
		metal.albedo_color=Color('392d36' if i<5 else 'ab723b')
		bar.material_override=metal
		body.add_child(bar)
	return body

func blocks(q:Vector3,r:float)->bool:
	for v in active.values():
		if not v.has('door'): continue
		var d:Vector3=q-v.door.global_position
		if absf(d.z)<r+.18 and absf(d.x)<1.5+r and d.y<1.5 and d.y> -3.1: return true
	return false

func refresh(live,v:Dictionary):
	for i in 2:
		var value:=rune(live,v.key+str(i))
		v.labels[i].text=RUNES[clampi(value,0,3)]
		if value==answer(v.plan,i): v.labels[i].modulate=Color('80ffda')
	if solved(live,v) and v.has('door'):
		v.door.queue_free()
		v.erase('door')
		live.say('The warden awakens. The bronze gate opens.')

func hint(live,p:Vector3,use:bool)->String:
	for v in active.values():
		var lever:=preload('res://scripts/vault_bridge.gd').hint(live,v,p,use)
		if lever!='': return lever
		if v.get('cleared',false):
			var exit_hint:=Trial.hint(live,v,p,use)
			if exit_hint!='': return exit_hint
		if solved(live,v): continue
		for i in 2:
			var at:Vector3=v.base+Vector3(v.plan.switches[i])
			if p.distance_to(at)>2.6 or not live.unobstructed(p+Vector3.UP,at+Vector3.UP): continue
			var key:String=v.key+str(i)
			var solution:=answer(v.plan,i)
			if rune(live,key)==solution: return RUNES[solution]+' seal lit. Seek the other seal.'
			if use:
				live.state[key]=posmod(rune(live,key)+1,4)
				Audio.emit(live.field,'magic.grove' if live.state[key]==solution else 'magic.fizzle',at,.15)
				refresh(live,v)
				live.save()
			return OS.get_keycode_string(Bindings.key('interact'))+'   Turn seal • What '+CLUES[solution]+'?'
		if p.distance_to(v.door.global_position)<4: return 'Find and light both rune seals in the maze'
	return ''

func tick(live,p:Vector3):
	for chamber in active.values():
		Cycle.record(live,chamber)
		Trial.tick(live,chamber,p)
	if active.is_empty():
		plate=Vector3.INF
		return
	for v in active.values():
		if absf(p.y-v.plan.boss.y)>1.1: continue
		if live.clock>=next_echo and p.distance_to(v.middle)<48:
			next_echo=live.clock+29
			Audio.emit(live.field,'wilds.bat',p+Vector3(3,2,2),20)
		if live.clock<ready: return
		for trap in v.plan.traps:
			var at:Vector3=v.base+Vector3(trap)
			if p.distance_to(at)>.76: continue
			if live.world.get_block_world(floori(at.x),floori(at.y)-1,floori(at.z))!=Blocks.Id.BRICK: continue
			if plate!=at:
				plate=at
				warning=live.clock+.48
				live.say('Pressure plate! Move!')
				Audio.emit(live.field,'combat.plate',at,.4)
			elif live.clock>=warning:
				ready=live.clock+4
				plate=Vector3.INF
				Audio.emit(live.field,'magic.ember',at,.5)
				live.damage(4+v.plan.tier,'Fire rune',Vector3.INF,true)
			return
	plate=Vector3.INF
