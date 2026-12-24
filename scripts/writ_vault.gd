extends RefCounted
## The writ observes the vault, never owns its runes, loot or reset timer.
const Sites=preload('res://scripts/writ_sites.gd')
const Vault=preload('res://scripts/deep_vault.gd')
const Cycle=preload('res://scripts/vault_cycle.gd')
const ARRIVAL='Assigned vault • Light both seals, then face its warden'

# Read just RegionIO's uncompressed header. A legacy cell with no generated
# vault is NOT equivalent to a new cell with the same seed and coordinates.
static func revision(live,cell:Vector2i) -> int:
	var w=live.world
	var region=w.regions.get(cell)
	if region is Dictionary:
		return region.get('vault_version',1) if region.get('sites53',false) else 0
	var path:=RegionIO.region_path(w._save_base,w._cfg_seed,cell.x,cell.y)
	if not FileAccess.file_exists(path): return Vault.GEOMETRY_VERSION
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file: return 0
	var hdr:=file.get_buffer(RegionIO.HEADER_SIZE)
	if hdr.size()!=RegionIO.HEADER_SIZE or hdr.decode_u32(0)!=RegionIO.MAGIC: return 0
	if hdr[4]<RegionIO.MIN_READABLE_VERSION or hdr[4]>RegionIO.VERSION: return 0
	if hdr.decode_s64(8)!=w._cfg_seed or hdr.decode_s32(16)!=cell.x or hdr.decode_s32(20)!=cell.y: return 0
	return RegionIO.vault_revision(hdr[5])

static func points(cell:Vector2i,plan:Dictionary) -> Array:
	var base:=Vector3(cell.x*256+.5,0,cell.y*256+.5)
	return [Sites.pack(base+Vector3(plan.entry)),Sites.pack(base+Vector3(plan.boss))]

static func usable(live,cell:Vector2i,plan:Dictionary) -> bool:
	if plan.is_empty(): return false
	if not live.world.regions.get(cell) is Dictionary: return true
	var base:=Vector3(cell.x*256+.5,0,cell.y*256+.5)
	for pt in [plan.entry,plan.boss]+plan.switches:
		if not footing(live,base+Vector3(pt)): return false
	# Test the throat of the stair, not only the two ends. An old player
	# wall may cover the middle lane without blocking both sides.
	for i in range(1,Vault.DEPTH+1):
		var step:=base+Vector3(plan.entry)+Vector3(0,-i,i)
		if not footing(live,step) and not footing(live,step+Vector3.LEFT) and not footing(live,step+Vector3.RIGHT): return false
	return true

static func footing(live,p:Vector3) -> bool:
	return live.floor_at(floori(p.x),int(p.y),floori(p.z),false)==int(p.y) and live.clear_body(p,.29)

static func assign(live,q:Dictionary,skip:='') -> Array:
	var origin:=Sites.pos(q.origin)
	var home:=Sites.region(origin)
	var best:=[]
	var score:=INF
	var held:={skip:true}
	for other in live.writs.active(live).values():
		if other.get('field')=='vault' and other.id!=q.id: held[other.vault]=true
	for radius in 6:
		for z in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				if maxi(absi(x),absi(z))!=radius: continue
				var cell:=home+Vector2i(x,z)
				var prefix:=Cycle.prefix(cell)
				if held.has(prefix) or Cycle.death_day(live.state,prefix)>0: continue
				var version:=revision(live,cell)
				if version==0: continue
				var plan:=Vault.plan(live.gen,cell.x,cell.y,version)
				# A nearby frontier can roll T4 even one cell from spawn. The
				# introductory trial must never be as hard as the final one.
				if q.get('kind')=='sealbreak' and plan.get('tier',0)>2: continue
				if q.get('kind')=='assize' and (cell==home or plan.get('tier')!=5): continue
				if not usable(live,cell,plan): continue
				var route:=points(cell,plan)
				var cost:=origin.distance_to(Sites.pos(route[0]))
				if cost>=score: continue
				q.vault=prefix
				q.tier=plan.tier
				best=route
				score=cost
		if not best.is_empty(): break
	return best

static func valid(q:Dictionary) -> bool:
	if q.get('kind')=='assize' and q.get('tier')!=5: return false
	if not (q.get('tier') is int or q.get('tier') is float): return false
	if not is_finite(q.tier) or q.tier<1 or q.tier>5 or q.tier!=floorf(q.tier): return false
	var cell:=Sites.region(Sites.pos(q.route[0]))
	return q.get('vault')==Cycle.prefix(cell) and Sites.region(Sites.pos(q.route[1]))==cell

static func chamber(live,q:Dictionary) -> Dictionary:
	return live.vaults.active.get(Sites.region(Sites.pos(q.route[0])),{})

# The vault owns the runes. Derive the next destination from their real
# state, including a player who turned the far seal first or left to rest.
static func goal(live,q:Dictionary) -> int:
	var v:=chamber(live,q)
	if v.is_empty(): return -1
	var local:Vector3=live.world.player.global_position-v.root.global_position
	if local.y>v.plan.entry.y-6 or not Cycle.occupied(v.plan,local): return -1
	for i in 2:
		if live.vaults.rune(live,v.key+str(i))!=live.vaults.answer(v.plan,i): return i
	return 2

static func destination(live,q:Dictionary) -> Vector3:
	var index:=goal(live,q)
	if index<0: return Sites.pos(q.route[0])
	if index==2: return Sites.pos(q.route[1])
	var v:=chamber(live,q)
	return v.base+Vector3(v.plan.switches[index])

static func redirect(live,q:Dictionary) -> String:
	var replacement:=q.duplicate(true)
	var route:=assign(live,replacement,q.vault)
	if route.is_empty(): return 'No alternate vault found. Check back after the seven-day reset.'
	var before:=q.duplicate(true)
	q.merge({route=route,vault=replacement.vault,tier=replacement.tier,stage=0,target=route[0].duplicate()},true)
	if not live.try_save():
		q.merge(before,true)
		return 'Could not save. Original vault retained.'
	return 'Reassigned • New vault at '+live.writs.where(Sites.pos(q.target))

static func scan(live,q:Dictionary,p:Vector3) -> void:
	var entry:=Sites.pos(q.route[0])
	var cell:=Sites.region(entry)
	if not live.vaults.plans.has(cell): return
	var plan:Dictionary=live.vaults.plans[cell]
	if plan.is_empty() or Cycle.death_day(live.state,q.vault)>0 or points(cell,plan)!=q.route:
		live.say(redirect(live,q))
		return
	if q.stage>0 or chamber(live,q).is_empty(): return
	# Far regions were assigned by header only. Check actual terrain on arrival.
	if p.distance_to(entry)<20 and not usable(live,cell,plan):
		live.say(redirect(live,q))
		return
	if p.distance_to(entry)>5 and not Cycle.occupied(plan,p-Vector3(cell.x*256,0,cell.y*256)): return
	q.stage=1
	live.say(ARRIVAL)
	live.save()

static func killed(live,a:Dictionary,by_player:bool) -> bool:
	if not by_player or live.world._inventory.is_creative() or not is_same(live.actors.get(a.key),a): return false
	for q in live.writs.active(live).values():
		if q.get('field')!='vault' or q.stage>=2 or a.key!=q.vault+'warden': continue
		var v:=chamber(live,q)
		if v.is_empty() or v.key!=q.vault or not live.vaults.solved(live,v): continue
		if a.home!=Sites.pos(q.route[1]) or live.world.player.global_position.distance_to(a.node.position)>64: continue
		# Same LivingWorld death checkpoint as the ordinary warden receipt.
		q.stage=2
		q.target=q.origin.duplicate()
		# The trial posts its own victory caption on the next physics tick.
		v.writ_signet=true
		return true
	return false
