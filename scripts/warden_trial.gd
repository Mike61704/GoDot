extends RefCounted
const Audio = preload('res://scripts/play_audio.gd')
const Safe = preload('res://scripts/royal_beds.gd')

static func sigil(parent:Node3D,at:Vector3,gold:bool,radius:float)->Node3D:
	var ring:=Node3D.new()
	ring.name='WayHome' if gold else 'WardenWarning'
	parent.add_child(ring)
	ring.global_position=at+Vector3.UP*.055
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color('ffda72') if gold else Color('ff431a')
	var tile:=BoxMesh.new()
	tile.material=mat
	tile.size=Vector3(radius*.20,.045,.095)
	for i in 24:
		var mark:=MeshInstance3D.new()
		mark.mesh=tile
		ring.add_child(mark)
		mark.rotation.y=i*TAU/24
		mark.position=mark.basis.z*radius
		if i%3==0:
			mark.scale=Vector3(.45,7 if gold else 3,2)
			mark.position.y=.16 if gold else .07
	if gold:
		var label:=Label3D.new()
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate=mat.albedo_color
		label.text='↑  Return to entrance'
		label.position.y=1.6
		label.visibility_range_end=14
		ring.add_child(label)
	return ring

static func cancel(v:Dictionary):
	if v.has('mark'):
		v.mark.queue_free()
		v.erase('mark')

static func tick(live,v:Dictionary,p:Vector3):
	var center:Vector3=v.base+Vector3(v.plan.boss)
	var key:String=v.key+'warden'
	if live.state.has('dead/'+key):
		cancel(v)
		if not v.get('cleared',false):
			live.score.victory()
			if v.erase('writ_signet'):
				live.say('Signet secured • Loot the reliquary or exit at the gold ring')
				live.until=live.clock+4
			else: live.say('Warden defeated! Claim the reliquary or return at the gold ring.')
			v.cleared=true
		if not v.root.has_node('WayHome'): sigil(v.root,center,true,1.25)
		return
	if not live.actors.has(key) or live.world._inventory.is_creative() or p.distance_to(center)>10 or absf(p.y-center.y)>3:
		cancel(v)
		v.next_mark=live.clock+3.2
		return
	var boss:Dictionary=live.actors[key]
	# The deep trial runs its own locked brands in the attack sequence.
	if boss.has('order_phase'): return
	if not live.unobstructed(boss.node.position+Vector3.UP,p+Vector3.UP):
		cancel(v)
		v.next_mark=live.clock+2.0
		return
	var fierce:bool=boss.hp*2<=boss.max_hp
	if not v.has('next_mark'): v.next_mark=live.clock+3.2
	if v.has('mark'):
		v.mark.rotation.y=live.clock*2
		if live.clock<v.impact: return
		var at:Vector3=v.mark.global_position
		cancel(v)
		Audio.emit(live.field,'magic.ember',at,.25)
		preload('res://scripts/spell_duel_fx.gd').burst(live,at+Vector3.UP*.25,Color('ff682a'))
		if Vector2(at.x-p.x,at.z-p.z).length()<v.radius and absf(p.y-at.y)<.75:
			live.damage(3+v.plan.tier,'Warden seal',Vector3.INF,true)
		v.next_mark=live.clock+(2.8 if fierce else 4.6)
	elif live.clock>=v.next_mark:
		v.radius=2.25 if fierce else 1.65
		v.mark=sigil(v.root,Vector3(p.x,center.y,p.z),false,v.radius)
		v.impact=live.clock+(1.05 if fierce else 1.4)
		live.say('Jump or leave the red circle!')
		Audio.emit(live.field,'magic.cast_start',p,.3)

static func hint(live,v:Dictionary,p:Vector3,use:bool)->String:
	var center:Vector3=v.base+Vector3(v.plan.boss)
	if p.distance_to(center)>1.5 or not live.unobstructed(p+Vector3.UP,center+Vector3.UP): return ''
	var text:=OS.get_keycode_string(Bindings.key('interact'))+'   Return to entrance?   •   Walk away to stay'
	if use:
		var goal:Variant=Safe._beside(live.world,v.base+Vector3(v.plan.entry)+Vector3.FORWARD*2)
		if goal==null:
			live.say('Entrance obstructed. Clear the landing first.')
			return text
		live.world.player.velocity=Vector3.ZERO
		live.world.player.global_position=goal
		live.next_scan=live.clock
		Audio.emit(live.field,'magic.grove',goal,.25)
		live.say('Returned to the vault entrance')
	return text
