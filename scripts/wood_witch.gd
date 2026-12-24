extends RefCounted

const Sites = preload("res://scripts/realm_sites.gd")
const B = Blocks.Id

func eligible(gen, cell:Vector2i) -> bool:
	return cell != Vector2i.ZERO and WorldGen._hash2(gen._seed+5112,cell.x,cell.y)%3 == 0

# One seeded clearing per eligible region. Leave the terrain and the save's
# region format untouched. Fit a raised floor to a one-block grade.
func find_site(gen, cell:Vector2i, rd:Dictionary) -> Vector3:
	if not eligible(gen,cell): return Vector3.INF
	var climate = rd.get("biomes",[])
	var town := Sites.plan(gen,cell.x,cell.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldGen._hash2(gen._seed+817,cell.x,cell.y)
	for i in 520:
		var q := Vector2i(rng.randi_range(12,243),rng.randi_range(12,243))
		var idx := q.x+256*q.y
		var biome:int = climate[idx] if climate.size()==65536 else gen.landscape(cell.x*256+q.x,cell.y*256+q.y).y
		if biome not in [WorldGen.Biome.WOODS,WorldGen.Biome.TAIGA]: continue
		if not town.is_empty() and q.distance_to(Vector2i(town.center.x,town.center.z)) < 96: continue
		var h:int = rd.heightmap[idx+4*256]
		if h<WorldGen.SEA_LEVEL+1 or h>WorldGen.REGION_HEIGHT-10: continue
		if _fits(rd,q,h):
			return Vector3(cell.x*256+q.x+.5,h+1,cell.y*256+q.y+.5)
	return Vector3.INF

func _fits(rd:Dictionary,q:Vector2i,h:int) -> bool:
	for z in range(-3,6):
		for x in range(-3,4):
			var y:int = rd.heightmap[q.x+x+256*(q.y+z)]
			if y>h or y<h-1 or (z>=3 and absi(x)<=1 and y!=h): return false
			if WorldGen.block_at(rd,q.x+x,y,q.y+z)!=B.GRASS: return false
			var cover := WorldGen.block_at(rd,q.x+x,y+1,q.y+z)
			if cover!=B.AIR and (cover==B.SAPLING or not Blocks.is_plant(cover)): return false
	return true

const Cottage = preload("res://scripts/wood_witch_cottage.gd")
const Ground = preload("res://scripts/spawn_ground.gd")
var active := {}
var candidates := {}
var scan_at := 0.0

func _loaded(rd) -> bool:
	return rd is Dictionary and rd.get("heightmap",[]).size()==65536 and rd.get("blocks",[]).size()==16777216

func tick(live,p:Vector3):
	for cell in active.keys():
		var site:Dictionary = active[cell]
		if not _loaded(live.world.regions.get(cell)) or p.distance_to(site.base)>94:
			_cleanup(live,site)
			active.erase(cell)
		else:
			# The cottage stays mounted across Peaceful. Retry only its living owner.
			if live.clock>=scan_at and not live.actors.has(site.key) and not live.state.has('dead/'+site.key):
				var door:Vector3=site.base+Vector3.BACK*4
				if live.clear_body(door,.36) and live.ground(floori(door.x),floori(door.z))==door.y:
					_spawn(live,site.key,door)
			_combat(live,site,p)
	if live.clock < scan_at: return
	scan_at = live.clock+.75
	for cell in candidates.keys():
		if not live.world.regions.has(cell): candidates.erase(cell)
	for cell in live.world.regions:
		if active.has(cell) or not eligible(live.gen,cell): continue
		var rd = live.world.regions[cell]
		if not _loaded(rd): continue
		if absf(p.x-cell.x*256-128)>202 or absf(p.z-cell.y*256-128)>202: continue
		var key := "briar/"+str(cell)
		if not candidates.has(cell):
			var stored = live.state.get(key)
			if stored is Array and stored.size()==3 and str(stored[0]).is_valid_float() and str(stored[1]).is_valid_float() and str(stored[2]).is_valid_float():
				candidates[cell] = Vector3(float(stored[0]),float(stored[1]),float(stored[2]))
			else:
				candidates[cell] = find_site(live.gen,cell,rd)
		var base:Vector3 = candidates[cell]
		if not base.is_finite() or p.distance_to(base)>72: continue
		var local:Vector2i = Vector2i(floori(base.x),floori(base.z))-cell*256
		if local.x<12 or local.y<12 or local.x>243 or local.y>243 or base.y<2 or base.y>246: continue
		if not _fits(rd,local,int(base.y)-1): continue
		var spawn := base+Vector3(0,0,4)
		if not Ground.allowed(live,spawn) or _built(live,base): continue
		if live.actors.size()>=80 and not live.state.has("dead/"+key): continue
		var house := Cottage.new()
		house.position = base
		house.build()
		live.add_child(house)
		active[cell] = {"base":base,"house":house,"key":key,"next":live.clock+1.5,"warning":null}
		live.state[key] = [base.x,base.y,base.z]
		_spawn(live,key,spawn)

func _spawn(live,key:String,spawn:Vector3):
	if live.state.has("dead/"+key) or live.actors.has(key): return
	live.add_actor(key,"enemy","witch",spawn,4)
	if not live.actors.has(key): return
	var a:Dictionary = live.actors[key]
	_dress(a.node)
	a.title = "Briar Witch"
	a.max_hp += 42
	a.hp = a.max_hp

# Keep the seeded face and gait; distinguish the coven from town casters.
func _dress(actor):
	var beard = actor.torso.get_node_or_null("Head/Beard")
	if beard: beard.free()
	var colors := {"Dye":Color("53275f"),"Edging":Color("b3df77")}
	for part in actor.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var key:String = part.mesh.surface_get_material(i).resource_name
			if colors.has(key):
				var mat = part.get_active_material(i).duplicate()
				mat.albedo_color = colors[key]
				part.set_surface_override_material(i,mat)

func _built(live,base:Vector3) -> bool:
	var area := AABB(base-Vector3(4,2,4),Vector3(8,10,10))
	for data in live.decor.records.values():
		if area.intersects(live.decor.box_for(data)): return true
	return false

func _cleanup(live,site:Dictionary):
	if live.actors.has(site.key): live.remove_actor(site.key)
	_clear_call(live,site)
	site.house.queue_free()

const Audio = preload("res://scripts/play_audio.gd")
const Fx = preload("res://scripts/spell_duel_fx.gd")
const KINDS := ["skeleton","goblin","ghost","zombie","giant_spider"]
const WINDUP := 1.45
const CAP := 2

func _clear_call(live,site):
	if site.warning: _cancel(site)
	for i in CAP:
		var id:String = site.key+"/bound"+str(i)
		if live.actors.has(id): live.remove_actor(id)

func _cancel(site):
	site.warning.queue_free()
	site.warning = null

func _combat(live,site,p:Vector3):
	var a:Dictionary = live.actors.get(site.key,{})
	if a.is_empty():
		_clear_call(live,site)
		return
	if not site.warning and live.clock < site.next: return
	var origin:Vector3 = a.node.position+Vector3.UP
	if not a.get("engaged",false) or live.world._inventory.is_creative() or a.hit>live.clock or origin.distance_to(p)>14 or not live.unobstructed(origin,p+Vector3.UP):
		if site.warning:
			_cancel(site)
			Audio.emit(live.field,"magic.cancel",origin,.4)
		return
	if site.warning:
		var progress:float = 1-(site.release-live.clock)/WINDUP
		site.warning.rotation.y = progress*TAU
		site.warning.position.y = site.point.y+.15+progress*.45
		if live.clock < site.release: return
		_cancel(site)
		if not _safe(live,site,site.point,p,origin): return
		var choices := KINDS.duplicate()
		for actor in live.actors.values():
			if actor.key.begins_with(site.key+"/bound"): choices.erase(actor.kind)
		live.add_actor(site.slot,"enemy",choices.pick_random(),site.point,2)
		if live.actors.has(site.slot):
			live.actors[site.slot].no_reward = true
			live.actors[site.slot].attack = live.clock+.85
			Audio.emit(live.field,"magic.grove",site.point,.35)
		return
	if live.spells.charges.has(site.key) or live.clock<a.get("stagger_until",0): return
	site.next = live.clock+1
	# Fixed identities bound rewards even across days and unloaded regions.
	for i in CAP:
		var id:String = site.key+"/bound"+str(i)
		if live.actors.has(id) or live.state.has("dead/"+id): continue
		for off in [Vector3(2,0,1),Vector3(-2,0,1),Vector3(2,0,0),Vector3(-2,0,0),Vector3(0,0,2)]:
			var pos:Vector3 = a.node.position.floor()+Vector3(.5,0,.5)+off
			pos.y = live.ground(floori(pos.x),floori(pos.z))
			if not _safe(live,site,pos,p,origin): continue
			site.slot = id
			site.point = pos
			site.next = live.clock+10
			site.release = live.clock+WINDUP
			a.attack = site.release+.35
			a.stagger_until = site.release
			a.node.set_meta("windup",WINDUP)
			a.node.set_meta("swing_start",live.clock)
			site.warning = Fx.charge(live,Color("b3ff30"),"summon",true)
			site.warning.name = "BriarWarning"
			site.warning.rotation.x = PI/2
			site.warning.scale = Vector3.ONE*1.65
			site.warning.position = pos+Vector3.UP*.15
			live.say("Briar Witch calls a familiar!")
			Audio.emit(live.field,"trail.summon",pos,1.0)
			return
		return

func _safe(live,site,pos:Vector3,p:Vector3,origin:Vector3) -> bool:
	if Vector2(pos.x-p.x,pos.z-p.z).length()<2 or absf(pos.y-origin.y+1)>1: return false
	if absf(pos.x-site.base.x)<3.5 and absf(pos.z-site.base.z)<3.9: return false
	if not Ground.allowed(live,pos) or not live.unobstructed(origin,pos+Vector3.UP): return false
	for other in live.actors.values():
		if pos.distance_to(other.node.position)<1.35: return false
	return true
