extends Node3D

const Sites = preload("res://scripts/realm_sites.gd")
const Animals = preload("res://scripts/fauna.gd")
const People = preload("res://scripts/townsfolk.gd")
const Foes = preload("res://scripts/monsters.gd")
const Gear = preload("res://scripts/frontier_assets.gd")
const B = Blocks.Id
const WILDLIFE = [[],["robin"],["robin"],["cow","horse","sheep","pig","rabbit","chicken"],
	["deer","wolf","robin"],["wolf","deer"],["robin","pig"],["rabbit"],["rabbit"],["sheep","deer"],["wolf"]]
const NIGHT = ["ghost","skeleton","slime","zombie","goblin","troll","giant_spider","bandit","orc","dark_knight","necromancer"]
var world
var save_store=preload('res://scripts/living_store.gd').new()
var door_siege = preload("res://scripts/door_siege.gd").new()
var gen := WorldGen.new()
var vaults=preload('res://scripts/vault_run.gd').new()
var belt_lantern=preload('res://scripts/belt_lantern.gd').new()
var wayfinder=preload('res://scripts/wayfinder.gd').new()
var estates=preload('res://scripts/estates.gd').new()
var writs=preload('res://scripts/writs.gd').new()
var old_mines=preload('res://scripts/old_mines.gd').new()
var cave_encounters=preload('res://scripts/cave_encounters.gd').new()
var rowboat=preload('res://scripts/rowboat.gd').new()
var wolf_friend=preload("res://scripts/wolf_friend.gd").new()
var wolf_pack=preload("res://scripts/wolf_pack.gd").new()
var conjure=preload("res://scripts/conjure.gd").new()
var arcana=preload("res://scripts/arcana.gd").new()
var bound_magic=preload("res://scripts/bound_magic.gd").new()
var school_magic=preload("res://scripts/school_magic.gd").new()
var highway_stairs=preload("res://scripts/highway_stairs.gd").new()
var highway_signs=preload("res://scripts/highway_signs.gd").new()
var wayside_huts=preload("res://scripts/wayside_huts.gd").new()
var highway_stops=preload("res://scripts/highway_stops.gd").new()
var road_folk=preload("res://scripts/road_folk.gd").new()
var aggro=road_folk
var mage_hall=preload("res://scripts/mage_hall.gd").new()
var guild_shop=preload("res://scripts/guild_shop.gd").new()
var castle_stable=preload('res://scripts/castle_stable.gd').new()
var predators=preload('res://scripts/predators.gd').new()
var wood_witch=preload('res://scripts/wood_witch.gd').new()
var deep_caves=preload('res://scripts/deep_caves.gd').new()
var horse_ride=preload('res://scripts/horse_ride.gd').new()
var spells=preload('res://scripts/spell_duel.gd').new()
var small_life=preload('res://scripts/small_life.gd').new()
var sea_shark=preload('res://scripts/sea_shark.gd').new()
var sea_reef=preload('res://scripts/sea_reef.gd').new()
var ports=preload('res://scripts/port_towns.gd').new()
var sea_fleet=preload('res://scripts/sea_fleet.gd').new()
var actors := {}
var sites := {}
var state := {}
var path := ""
var clock := 0.0
var street=preload('res://scripts/street_talk.gd').new()
var speech=preload('res://scripts/writ_speech.gd').new()
var next_scan := 0.0
var hurt_until := 0.0
var last_stab := -INF
var message := ""
var until := 0.0
var label: Label
const Homes = preload("res://scripts/village_homes.gd")
var homes := {}
var hamlets := {}
var cities := {}
const City = preload('res://scripts/city55.gd')
const LocalGrade = preload('res://scripts/local_grade.gd')
const Border=preload('res://scripts/borderlands.gd')
var farms := {}
var decor := preload("res://scripts/furnishings.gd").new()
var hud := preload("res://scripts/character_hud.gd").new()
var mana := 100.0
var regen_delay := 0.0
var mana_dirty := false
var health := 20
var level := 1
var xp := 0
var max_health: int:
	get: return 20 + 2 * (level - 1) + 3*Progression.effective(stats.Vitality) + 2*Skills56.rank(self,'hardy')
const Progression = preload("res://scripts/progression.gd")
var threshold: int:
	get: return Progression.threshold(level)

var stats := {"Strength":0,"Vitality":0,"Intelligence":0,"Dexterity":0,"Endurance":0}
const Food = preload('res://scripts/sustenance.gd')
const Hunt = preload('res://scripts/hunt_rewards.gd')
const Packs = preload('res://scripts/trail_packs.gd')
var pack_nodes:={}
var guarding:=false
var impact_direction:=Vector2.ZERO
var impact_until:=0.0
var blocked:=false
var focused_enemy:Dictionary={}
var focus_until:=0.0
var next_watch:=0.0
var watch_leader:=''
var next_advance:=0.0
var stamina := 100.0
var winded := false
var max_stamina:int:
	get: return 100 + 10*Progression.effective(stats.Endurance)

func can_sprint(request:bool,dt:float) -> bool:
	if world._inventory.is_creative(): return request
	if guarding: return false
	if request and not winded:
		stamina = maxf(0,stamina - 12*dt)
		winded = stamina<=0
		return not winded
	var recovery := 16 + 4*Skills56.rank(self,'second_wind')
	stamina = minf(max_stamina,stamina+recovery*dt)
	if stamina>=25: winded = false
	return false

var max_mana:int:
	get: return 100 + 10*Progression.effective(stats.Intelligence) + 15*bonus(635) + 10*bonus(585) + 10*Skills56.rank(self,'reservoir')

func bonus(id:int) -> int:
	return world._inventory.equipped.values().count(id)

func points() -> int:
	var left := (level-1)*3
	for value in stats.values(): left -= int(value)
	return left

func allocate(key:String) -> bool:
	if world._inventory.is_creative() or not stats.has(key) or points()<=0: return false
	if stats[key] >= Progression.ATTRIBUTE_LIMIT: return false
	stats[key] += 1
	save()
	return true

func armor_rating() -> int:
	var rating := 0
	var worn:Dictionary = world._inventory.equipped
	for slot in ["head","chest","legs","feet"]:
		rating += int(Items.prop(int(worn.get(slot,0)),"armor",{}).get("points",0))
	if worn.has("shield"): rating += 3
	return rating + 2*bonus(636)

const Skills56 = preload('res://scripts/skill_paths.gd')
func resist(magic:=false) -> int:
	if magic:
		var ward:=Progression.effective(stats.Intelligence)*2+bonus(585)*12+bonus(583)*15
		for slot in ['head','chest']:
			ward+=int(Items.prop(world._inventory.equipped.get(slot,0),'ward',0))
		return mini(75,ward)
	return mini(75,armor_rating()*3+Progression.effective(stats.Endurance)*3+Skills56.physical_resist(self))

const WeaponStats = preload("res://scripts/weapon_stats.gd")

func attack_power(id:int) -> int:
	if id == 576: return 0 # Mage improves Mend's healing, not damage.
	return _weapon_power(id) + Skills56.damage_bonus(self,id)

func _weapon_power(id:int) -> int:
	var base := WeaponStats.base_damage(id)
	if id in [205,571]: return base + Progression.effective(stats.Dexterity)
	if WeaponStats.Magic.SPELLS.has(id):
		return base + mini(10, int(stats.Intelligence))
	var extra := Progression.effective(stats.Strength) + 2 * bonus(634)
	if id == 566: return WeaponStats.dagger_damage(extra)
	return maxi(3, base) + extra

func gain_xp(amount:int) -> void:
	if amount <= 0 or world._inventory.is_creative(): return
	apply_earned_xp(amount)

# A saved Survival receipt can finish settling after a mode change.
func apply_earned_xp(amount:int) -> void:
	var before := level
	xp += amount
	while xp >= threshold:
		xp -= threshold
		level += 1
	# Vitality raises capacity; healing still comes from the healer or respawn.
	var note := "+%d XP" % amount
	if level > before: note += "   Level %d   +%d max HP" % [level,2*(level-before)]
	say((message+"   " if until > clock and not "XP" in message else "")+note)

var origin := Vector3.ZERO
var initialized := false

func spend_mana(cost:int) -> bool:
	if cost <= 0 or mana < cost: return false
	mana -= cost
	regen_delay = 3.0
	mana_dirty = true
	return true

func recover_mana(dt:float) -> void:
	if mana >= max_mana or dt <= 0: return
	var wait := minf(dt,regen_delay)
	regen_delay -= wait
	mana = minf(max_mana,mana + (dt-wait)*4)
	mana_dirty = true

const Audio=preload('res://scripts/play_audio.gd')
var field:=Audio.new()
var score:=preload('res://scripts/frontier_score.gd').new()
const CONCERT={"bard":Vector3(3,0,2),"merchant":Vector3(1,0,2),"innkeeper":Vector3(5,0,2),"farmer":Vector3(2,0,3)}
func _ready() -> void:
	preload('res://scripts/audio_mixer.gd').setup()
	add_child(field)
	var fire_mix=preload('res://scripts/fire_sound.gd').new()
	fire_mix.name='FireMix'
	field.add_child(fire_mix)
	add_child(score)
	if DisplayServer.get_name()!='headless' and AudioServer.get_driver_name()!='Dummy':score.start(false)
	world = get_parent()
	gen._setup(world._cfg_seed)
	path = world._seed_save_dir().path_join("living.json")
	state = save_store.read(path)
	add_child(decor)
	decor.setup(world,state)
	level = clampi(int(state.get("level",1)),1,1000000)
	xp = Progression.restore_xp(state,level)
	if state.get("stats") is Dictionary:
		for key in stats: stats[key] = clampi(int(state.stats.get(key,0)),0,points())
	health = clampi(int(state.get("health",20)),1,max_health)
	mana = clampf(float(state.get("mana",100)),0,max_mana)
	regen_delay = clampf(float(state.get("regen_delay",0)),0,3)
	var canvas := CanvasLayer.new()
	canvas.name = "Status"
	hud.name = "CharacterHUD"
	canvas.add_child(hud)
	add_child(canvas)
	var hurt := ColorRect.new()
	hurt.name = "Hurt"
	hurt.color = Color(.9,.025,.01,0)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hurt)
	hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.move_child(hurt,0)
	label = Label.new()
	canvas.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_left = 8
	label.offset_right = -8
	label.offset_top = -114
	label.offset_bottom = -88
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",18)
	label.add_theme_constant_override("outline_size",5)
	street.setup(canvas)

func save() -> void:
	if not try_save(): push_error("Living world save failed")

func try_save() -> bool:
	if state.has("home_spawn") and (state.has(Beds.CLAIM) or preload("res://scripts/home_spawn.gd").anchor(self) == Vector3i.ZERO):
		state.erase("home_spawn")
	state.stats = stats.duplicate()
	state.mana = mana
	state.regen_delay = regen_delay
	state.level = level
	state.xp = xp
	state.xp_curve = Progression.XP_CURVE
	state.health = health
	if not save_store.write(path,state): return false
	mana_dirty = false
	if world.has_method("_inventory_save_if_dirty"): world._inventory_save_if_dirty()
	return true

func ground(x:int,z:int) -> int:
	var rd:Variant = world.regions.get(Vector2i(x>>8,z>>8))
	if not rd is Dictionary or not rd.has("heightmap"): return -1
	var h:int = rd.heightmap[(x&255)+(z&255)*256]
	var id:int = world.get_block_world(x,h,z)
	if id in [B.WATER,B.LEAF,B.LOG,B.AIR]: return -1
	return h+1

const Tactics = preload("res://scripts/enemy_tactics.gd")
const Threat=preload("res://scripts/threat.gd")
const Difficulty=preload('res://scripts/difficulty.gd')
var difficulty:=Difficulty.current()

func _sync_difficulty() -> void:
	var selected:=Difficulty.current()
	if difficulty==selected: return
	difficulty=selected
	if difficulty==Difficulty.PEACEFUL:
		# Unload, never kill: keep writ slots, vault seals and bounties intact.
		sea_shark.cancel()
		for a in actors.values():
			if a.group not in ['enemy','boss']: continue
			if is_same(focused_enemy,a): focused_enemy={}
			remove_actor(a.key)
	else:
		for a in actors.values():
			if a.group in ['enemy','boss']: Difficulty.apply(a,difficulty)
		next_scan=0
		vaults.ready=0
		writs.field.next_scan=0

const Orders=preload('res://scripts/warden_orders.gd')
func add_actor(key:String,group:String,kind:String,p:Vector3,minimum:=1) -> void:
	if group in ['enemy','boss'] and Difficulty.current()==Difficulty.PEACEFUL: return
	# A full city must not starve an accepted nest or rescue encounter.
	var cap:=84 if key.begins_with('field/') else 80
	if actors.has(key) or actors.size()>=cap or state.get("dead/"+key,-1)==world._day: return
	if group=="boss" and state.has("dead/"+key): return
	var body:Node3D
	match group:
		"animal": body = Animals.create(kind)
		"town","citizen": body = People.create(kind,gen._seed,key.hash())
		"loot":
			body = MeshInstance3D.new()
			body.set("mesh",Gear.model(615))
		_: body = People.create(kind,gen._seed,key.hash()) if kind in ["witch","sorcerer"] else Foes.create(kind,gen._seed,key.hash())
	add_child(body)
	body.position = p
	actors[key] = {"base_scale":body.scale,"key":key,"node":body,"group":group,"kind":kind,"home":p,
		"goal":p,"phase":float(key.hash()%17),"timer":0.0,"attack":0.0,
		"hp":9,"max_hp":9,"hit":0.0}
	Threat.setup(actors[key],level,gen._seed,minimum,stats.Strength)
	if group in ['enemy','boss']:
		Orders.setup(actors[key])
		Difficulty.apply(actors[key],Difficulty.current())
	# The watch can intercept hostile spells on the way to civilians.
	if group in ['town','citizen'] and kind in ['guard','knight','hunter']:
		var endurance:int = {'guard':36,'knight':48,'hunter':24}[kind]
		actors[key].max_hp=endurance
		actors[key].hp=endurance

func remove_actor(key:String) -> void:
	if speech.owner==key: speech.stop(self)
	Tactics.cancel(actors[key])
	actors[key].node.queue_free()
	actors.erase(key)

const SpawnGround = preload("res://scripts/spawn_ground.gd")

func wilderness(p:Vector3,night:bool) -> void:
	if not night: Threat.patrols(self,p)
	var count := 0
	for dz in range(-2,3):
		for dx in range(-2,3):
			var cell := Vector2i(floori(p.x/28)+dx,floori(p.z/28)+dz)
			var roll := WorldGen._hash2(gen._seed,cell.x,cell.y)
			var x := cell.x*28+5+roll%18
			var z := cell.y*28+5+(roll>>8)%18
			var h := ground(x,z)
			var point := Vector3(x+.5,h,z+.5)
			if h<0 or point.distance_to(p)>62: continue
			var biome := gen.landscape(x,z).y
			var fauna:Array = WILDLIFE[biome]
			var key := str(cell)
			if night and roll%3==0 and point.distance_to(p)>14 and SpawnGround.allowed(self,point):
				add_actor("night"+key,"enemy",NIGHT[biome],point)
			if fauna.is_empty() or roll%3!=1: continue
			var species:String = fauna[(roll>>12)%fauna.size()]
			# Preserve existing herd rolls and save keys; predators now own wolves.
			if species == 'wolf': continue
			for n in range(1+(roll>>6)%3):
				var y := ground(x+2*n,z+n)
				var id := key+"/"+str(n)
				if y<0 or actors.has(id): continue
				var spawn := Vector3(x+2*n+.5,y,z+n+.5)
				if not SpawnGround.allowed(self,spawn): continue
				add_actor(id,"animal",species,spawn)
				count += 1
				if count>=4: return

func nearest(a:Dictionary,groups:Array,limit:float) -> Dictionary:
	var best := {}
	for other in actors.values():
		if other.group not in groups or other.key==a.key: continue
		if other.kind=="wolf" and a.kind=="wolf": continue
		var d:float = a.node.position.distance_to(other.node.position)
		if d<limit:
			best = other
			limit = d
	return best

# Sweep the body, not just the cell under its center. Recheck each step
# against live blocks so a new wall invalidates a cached path immediately.
func floor_at(x:int,y:int,z:int,step:bool) -> int:
	for dy in ([0,-1,1] if step else [0,-1]):
		var h:int = y+dy
		if not Blocks.is_solid(world.get_block_world(x,h-1,z)): continue
		var foot:int = world.get_block_world(x,h,z)
		if foot!=B.WATER and not Blocks.is_solid(foot) and not Blocks.is_solid(world.get_block_world(x,h+1,z)): return h
	return -9999

func clear_body(q:Vector3,r:float) -> bool:
	if vaults.blocks(q,r): return false
	if decor and (not decor.pieces.is_empty() or not wood_witch.active.is_empty() or not wayside_huts.active.is_empty() or not highway_stops.active.is_empty()):
		var probe:=PhysicsShapeQueryParameters3D.new()
		probe.shape=BoxShape3D.new()
		probe.shape.size=Vector3(r*2,1.55,r*2)
		probe.transform.origin=q+Vector3.UP*.84
		probe.collision_mask=1<<18
		if not decor.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty(): return false
	for x in range(floori(q.x-r),floori(q.x+r)+1):
		for z in range(floori(q.z-r),floori(q.z+r)+1):
			for y in range(roundi(q.y),roundi(q.y)+2):
				if Blocks.is_solid(world.get_block_world(x,y,z)): return false
	return true

func detour(p:Vector3,goal:Vector3,step:bool) -> Array:
	var start := Vector3i(p.floor())
	var todo := [start]
	var parent := {start:start}
	var best := start
	var end := Vector3i(goal.floor())
	# Bounded greedy search on four-connected tiles; no diagonal corner cuts.
	for iteration in 160:
		if todo.is_empty(): break
		var index := 0
		for j in range(1,todo.size()):
			if todo[j].distance_squared_to(end)<todo[index].distance_squared_to(end): index=j
		var c:Vector3i = todo.pop_at(index)
		if c.distance_squared_to(end)<best.distance_squared_to(end): best=c
		if c.x==end.x and c.z==end.z: break
		for d in [Vector3i.RIGHT,Vector3i.LEFT,Vector3i.FORWARD,Vector3i.BACK]:
			var n:Vector3i = c+d
			if parent.has(n): continue
			n.y = floor_at(n.x,n.y,n.z,step)
			if n.y == -9999 or parent.has(n): continue
			parent[n]=c
			todo.append(n)
	var path_points := []
	while best!=start:
		path_points.push_front(Vector3(best)+Vector3(.5,0,.5))
		best=parent[best]
	return path_points

func advance(a:Dictionary,travel:float) -> Vector3:
	var p:Vector3 = a.node.position
	var r := .36 if a.group=="animal" else .28
	var step:bool = a.group in ["town","citizen","animal","enemy","boss"]
	var points:Array = a.get("waypoints",[])
	if not points.is_empty() and a.destination.distance_to(a.goal)>1.5: points.clear()
	while not points.is_empty() and p.distance_to(points[0])<.06: points.pop_front()
	var target:Vector3 = a.goal if points.is_empty() else points[0]
	target.y=p.y
	var q := p.move_toward(target,minf(.18,travel))
	for village in homes.values():
		var door:Dictionary=village.nearby(q)
		if door.is_empty(): continue
		if a.group in ['town','citizen']:
			door.timer=1.3
		elif not door.open:
			var gap:Vector3=q-village.position-door.point
			if absf(gap.x)<.5+r and absf(gap.z-signf(door.point.z)*-.32)<.06+r: return p
	var h := floor_at(floori(q.x),roundi(p.y),floori(q.z),step)
	if h!=-9999:
		q.y=h
		if clear_body(q,r): return q
		if h<p.y and clear_body(q+Vector3.UP,r): return q+Vector3.UP
		# The leading corner can reach a curb before a centerline probe on diagonals.
		if step and h==p.y and clear_body(p+Vector3.UP,r) and clear_body(q+Vector3.UP,r):
			for x in range(floori(q.x-r),floori(q.x+r)+1):
				for z in range(floori(q.z-r),floori(q.z+r)+1):
					if Blocks.is_solid(world.get_block_world(x,h,z)): return q+Vector3.UP
	if clock>=a.get("replan",0.0):
		a.replan=clock+.55
		a.destination=a.goal
		a.waypoints=detour(p,a.goal,step)
	return p

func walk(a:Dictionary,dt:float,speed:float) -> void:
	if a.get('frost_until',0) > clock: speed *= .5
	var node:Node3D = a.node
	var p := node.position
	var delta:Vector3 = a.goal-p
	delta.y=0
	if delta.length()>.45:
		node.position=advance(a,speed*dt)
	var moving := node.position!=p
	if moving:
		var dir := node.position-p
		var yaw := atan2(dir.x,dir.z) - (PI/2 if a.group=="animal" else 0.0)
		node.rotation.y = lerp_angle(node.rotation.y,yaw,minf(1,dt*8))
	a.phase += dt*(speed*3 if moving else 1.5)
	if a.group=="animal":
		Animals.pose(node,a.phase,1.0 if moving else 0.0,0.0 if moving else .45+.4*sin(a.phase))

	node.scale = a.base_scale*(1.12 if a.hit>clock else 1.0)

func wildlife(a:Dictionary,p:Vector3,dt:float) -> void:
	if Agendas.animal(self,a,p,dt): return
	var here:Vector3 = a.node.position
	var speed := 1.3
	if a.get("flee_until",0)>clock:
		a.goal=here+(here-p).normalized()*6
		walk(a,dt,4)
		return
	if a.kind=="wolf":
		var prey := nearest(a,["animal"],13)
		if not prey.is_empty():
			hunt(a,prey)
			walk(a,dt,3.8)
			return
	elif here.distance_to(p)<4 and a.kind in ["deer","rabbit","robin"]:
		a.goal = here+(here-p).normalized()*6
		a.timer = clock+1
		speed = 4
	if clock>=a.timer:
		a.timer = clock+randf_range(3,8)
		a.goal = a.home+Vector3(randf_range(-5,5),0,randf_range(-5,5))
	walk(a,dt,speed)


const JOBS = ["farmer","merchant","blacksmith","healer","guard","bard","hunter","innkeeper"]
const POSTS = [Vector2i(-7,3),Vector2i(-4,-2),Vector2i(6,-3),Vector2i(16,-3),
	Vector2i(11,3),Vector2i(0,0),Vector2i(-20,0),Vector2i(-16,4)]
const Coin = preload("res://scripts/gold_coin.gd")
const Market = preload("res://scripts/trade_panel.gd")
var economy := preload("res://scripts/economy.gd").new()
var piles := {}

func scatter(a:Dictionary) -> void:
	var inv:PlayerInventory = world._inventory
	var kind:String = "boss" if a.group=="boss" else a.kind
	var p:Vector3 = a.node.position
	var goods:Dictionary=Hunt.drops(a.kind).duplicate()
	var n:=maxi(int(goods.get('gold',0)),0 if a.group=='animal' else economy.roll(kind))
	goods.erase('gold')
	Packs.leave(inv,p,goods)
	if n>0:
		inv.coins[a.key+"/"+str(world._day)] = [p.x,p.y,p.z,n]
		inv.mark_dirty()

func collect(p:Vector3) -> void:
	var inv:PlayerInventory = world._inventory
	for id in inv.coins.keys():
		var data:Array = inv.coins[id]
		var at := Vector3(data[0],data[1],data[2])
		var d := at.distance_to(p)
		if d>48:
			if piles.has(id):
				piles[id].queue_free()
				piles.erase(id)
			continue
		if not piles.has(id):
			var anchor := Node3D.new()
			add_child(anchor)
			anchor.position = at
			var disc := Coin.new()
			anchor.add_child(disc)
			disc.setup(int(data[3]))
			piles[id] = anchor
		if d<=2.4 and piles[id].get_child(0).age>.42:
			inv.gold += int(data[3])
			inv.coins.erase(id)
			piles[id].queue_free()
			piles.erase(id)
			inv.mark_dirty()
			Audio.pickup(self)
			# The HUD always shows the new balance. Don't interrupt a warning
			# or the route out of a vault when a nearby pile becomes collectible.
			if until<=clock: say("+%d gold" % data[3])
			save()

const HeadGlance = preload("res://scripts/head_glance.gd")
const StreetDetails = preload("res://scripts/street_details.gd")
const Life=preload('res://scripts/town_life.gd')
const CityMarket = preload('res://scripts/city_market518.gd')
const CrownWards = preload('res://scripts/crown_wards.gd')

const Royal=preload('res://scripts/royal_keep.gd')
const Beds=preload('res://scripts/royal_beds.gd')
func dress_square(key:String,base:Vector3,prototype:=false,layout:Dictionary={}) -> void:
	if farms.has(key): return
	var group := Node3D.new()
	add_child(group)
	group.position = base
	farms[key] = group
	var village := Homes.new()
	add_child(village)
	village.position = base
	for post in Border.POSTS:
		if prototype and world.get_block_world(floori(base.x)+post.x,floori(base.y)+5,floori(base.z)+post.y)==B.PLANKS:
			village.modern=true
			break
	village.build_square(layout)
	Border.dress_town(village,layout)
	if layout.get('keep',false):
		var cell:=Vector2i(floori(base.x)>>8,floori(base.z)>>8)
		preload('res://scripts/charter_keep.gd').standards(village,gen._hash2(gen._seed+517,cell.x,cell.y)%3,prototype)
		village.refresh(world)
	LocalGrade.dress(village,world,layout)
	if village.modern:
		if layout.has('district_seed'): Border.Crofts.fringe(null,village,layout)
		else: Border.furnish(village,Border.COTTAGES)
		Border.dress_towers(village)
		preload('res://scripts/town_grade.gd').dress(village,world)
		Royal.dress(village)
		village.set_meta('stations',Royal.stations())
	homes[key] = village
	CrownWards.mount(self,key,village,layout)
	StreetDetails.sync(village,world)
	for spec in ([] if village.district else [[506,7,-3],[538,-8,-2],[521,-18,4]]):
		var prop := MeshInstance3D.new()
		prop.mesh = Gear.model(spec[0])
		group.add_child(prop)
		prop.position = Vector3(spec[1],0,spec[2])
	for x in range(-10,-2):
		if x%4==0: continue
		var kind:String = ["wheat","flax","carrot"][posmod(x,3)]
		for z in range(4,14):
			var scene := load("res://assets/models/crop_%s_%d.glb" % [kind,2+posmod(z+x,2)]) as PackedScene
			var crop := scene.instantiate() as Node3D
			group.add_child(crop)
			crop.position = Vector3(x,0,z)
			crop.rotation.y = z*1.7

func _city(key:String,base:Vector3,site:Dictionary,p:Vector3) -> void:
	if not cities.has(key):
		var district:=Homes.new()
		add_child(district)
		district.position=base
		City.dress(district,world,site)
		district.set_meta('posts',City.stations(site))
		cities[key]=district
		homes[key]=district
		CrownWards.mount(self,key,district,site)
	cities[key].refresh(world)
	if base.distance_to(p)<82: CityMarket.populate(self,key,base,site)
	var posts:Dictionary=cities[key].get_meta('posts')
	estates.staff(self,key,base,p,'city')
	for role:String in posts:
		var kind:String={'archer':'hunter','smith':'blacksmith','king':'villager','squire':'villager','servant':'villager'}.get(role,role)
		for i in posts[role].size():
			var pos:Vector3=posts[role][i]
			if (base+pos).distance_to(p)>90: continue
			var route:=[pos]
			if role=='guard' and absf(pos.x)>20: route.append(pos+Vector3.FORWARD*18)
			if role=='villager': route.append(Vector3(pos.x,0,0))
			Life.recruit(self,key,base,'city/'+role+str(i),kind,role.capitalize(),route,
				{'blacksmith':0,'knight':6,'guard':6,'hunter':6,'farmer':3,'merchant':2}.get(kind,-1))

	Life.Social.populate(self,key,base,false)
	if site.has('district_seed'):
		for trade in cities[key].get_meta('city_trades',[]):
			if actors.has(key+trade.id) or actors.size()>=64: continue
			var post:Vector3=base+trade.route[0]
			if post.distance_to(p)>=90 or not clear_body(post,.3): continue
			if floor_at(floori(post.x),roundi(post.y),floori(post.z),false)==roundi(post.y):
				Life.recruit(self,key,base,trade.id,'villager',trade.title,trade.route,2)

func populate(p:Vector3) -> void:
	for key in cities.keys():
		if cities[key].position.distance_to(p)>138 or not CrownWards.loaded(self,cities[key]):
			CrownWards.unload(self,key)
			cities[key].queue_free()
			homes.erase(key)
			cities.erase(key)
	vaults.scan(self,p)
	for key in hamlets.keys():
		if hamlets[key].position.distance_to(p)>84:
			hamlets[key].queue_free()
			hamlets.erase(key)
	decor.stream(p)
	for key in farms.keys():
		var farm:Node3D = farms[key]
		if farm.position.distance_to(p)>96 or not CrownWards.loaded(self,homes[key]):
			CrownWards.unload(self,key)
			Life.Stag.unload(self,key)
			homes[key].queue_free()
			homes.erase(key)
			farm.queue_free()
			farms.erase(key)
			continue
		homes[key].refresh(world)
		StreetDetails.sync(homes[key],world)
		for part in farm.get_children():
			var at := Vector3i(part.global_position.floor())
			part.visible = Blocks.is_solid(world.get_block_world(at.x,at.y-1,at.z)) and world.get_block_world(at.x,at.y,at.z)==B.AIR
	for cell:Vector2i in world.regions:
		if not sites.has(cell):
			var loaded:Variant=world.regions[cell]
			if not loaded is Dictionary: continue
			var revision:int=Sites.revision(loaded)
			var layout:=Sites.plan(gen,cell.x,cell.y,revision)
			if layout.has('variety') and not world.regions[cell].get('sites53',false):
				layout.erase('variety')
			sites[cell]=layout
		var site:Dictionary = sites[cell]
		if site.is_empty(): continue
		var base := Vector3(site.center)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
		var key := str(cell)+"/"
		if site.get('city',false):
			if base.distance_to(p)<125:
				_city(key,base,site,p)
				CrownWards.populate(self,key,p)
			continue
		if site.get('hamlet',false):
			if base.distance_to(p)<60 and world.get_block_world(floori(base.x),floori(base.y)-1,floori(base.z))==B.GRAVEL:
				if not hamlets.has(key):
					hamlets[key]=Homes.new()
					add_child(hamlets[key])
					hamlets[key].position=base
					Border.dress_hamlet(hamlets[key],site)
					hamlets[key].prop(619,Vector3(2,0,-2),0,true)
					LocalGrade.dress(hamlets[key],world,site)
				Life.populate(self,key,base,true)
			continue
		if site.town and base.distance_to(p)<82:
			dress_square(key,base,site.get('prototype',false) and site.keep,site)
			if site.keep:
				CityMarket.populate(self,key,base,site)
				estates.staff(self,key,base,p,'hall' if homes[key].modern else 'keep')
			for i in JOBS.size():
				var id:String = key+JOBS[i]
				if actors.has(id): continue
				var post := base+Vector3(POSTS[i].x,0,POSTS[i].y)
				add_actor(id,"town",JOBS[i],post)
				if actors.has(id):
					actors[id].square = base
					actors[id].village = key
					actors[id].routine = "work"
					actors[id].sleeping = false
			add_actor(key+"dog","animal","dog",base+Vector3(-11,0,2))
			add_actor(key+"chicken","animal","chicken",base+Vector3(-12,0,4))
			Life.inn(self,key,base)
			if homes[key].modern: Life.populate(self,key,base,false)
			else:
				if site.keep: writs.courtyard(self,key,base)
				Life.Social.populate(self,key,base,false)
			CrownWards.populate(self,key,p)
		var chest := base+Vector3(54,-9,0)
		if chest.distance_to(p)<60:
			if not state.has(key+"loot"): add_actor(key+"loot","loot","treasure",chest)
			add_actor(key+"warden","boss","dark_knight" if site.keep else "necromancer",chest+Vector3(-2,0,1))
			var plate := chest+Vector3(-3,0,0)
			var block := Vector3i(plate.floor())+Vector3i.DOWN
			if not state.has(key+"trap") and Vector3i(p.floor())==Vector3i(plate.floor()) and world.get_block_world(block.x,block.y,block.z)==B.GRAVEL:
				state[key+"trap"] = true
				damage(5,"Spike trap")
				save()

const ShopShift = preload("res://scripts/shop_shift.gd")
const Street = preload("res://scripts/guild_street.gd")
const TASKS = ["Hammering","Serving","Weighing goods","Baking","Leading prayers","Feeding animals","Standing watch","Brewing"]
const STATIONS = [Vector3(-.55,0,.2),Vector3(0,0,-.75),Vector3(0,0,-.85),Vector3(-.77,0,.4),
	Vector3(0,0,-1.65),Vector3(1,0,1.5),Vector3(0,0,5.65),Vector3(-.72,0,-.45)]

func shift(a:Dictionary,dt:float,t:float) -> bool:
	var i := Street.JOBS.find(a.kind)
	if i<0: return false
	var duty := (t>.50 and t<.74) if i==6 else (t>.30 and t<.57)
	if ShopShift.keeper(a): duty = ShopShift.duty(t)
	if not a.has("route"):
		if not duty or a.routine!="work": return false
		var lot := Street.center(i)
		var station:Vector3 = lot+STATIONS[i]*(1 if i<4 else -1)
		a.route = [Vector3(a.node.position.x-a.square.x,0,0),Vector3.ZERO,
			Vector3(0,0,Street.ROAD),Vector3(lot.x,0,Street.ROAD),
			Vector3(lot.x,0,station.z),station]
		a.step = 0
		a.back = false
	if not duty and not a.back:
		if ShopShift.keeper(a): ShopShift.stop(a)
		a.tending=false
		a.erase('next_round')
		a.back = true
		a.step = maxi(0,a.step-1)
		a.node.task = -1
		a.node.rotation.z = 0
	a.goal = a.square+a.route[a.step]
	if not a.back and a.step==a.route.size()-1 and ShopShift.keeper(a):
		ShopShift.work(self,a,dt)
		return true
	if not a.back and a.get('tending',false):
		Life.tend(self,a,dt,i)
		return true
	if a.node.position.distance_to(a.goal)<.46:
		if a.back and a.step==1:
			a.erase("route")
			return false
		if not a.back and a.step==a.route.size()-1:
			a.node.task = i
			a.node.rotation.y = [ -PI/2,PI,PI,-PI/2,0.0,PI,PI,PI/2 ][i]
			a.node.rotation.z = 0
			Life.tend(self,a,dt,i)
			return true
		if a.back and a.step==0:
			a.erase("route")
			return false
		a.step += -1 if a.back else 1
	else: walk(a,dt,3.6)
	return true

var alarms := {}

func unobstructed(start:Vector3,end:Vector3) -> bool:
	var steps := ceili(start.distance_to(end)*10)
	for i in range(1,steps+1):
		var c := Vector3i(start.lerp(end,float(i)/steps).floor())
		if Blocks.is_solid(world.get_block_world(c.x,c.y,c.z)): return false
	if not homes.is_empty() or not ports.active.is_empty() or not decor.pieces.is_empty() or not vaults.active.is_empty() or not wood_witch.active.is_empty() or not wayside_huts.active.is_empty() or not highway_stops.active.is_empty():
		var ray := PhysicsRayQueryParameters3D.create(start,end)
		ray.exclude=[world.player.get_rid()]
		return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	return true

func respond(a:Dictionary,dt:float) -> void:
	var node:Node3D=a.node
	if a.get("sleeping",false):
		node.position=a.aisle
		node.rotation=Vector3.ZERO
		node.set_process(true)
		a.sleeping=false
	node.task=-1
	a.erase("route")
	a.routine="work"
	a.goal=world.player.global_position-Vector3.UP*.84
	var distance:=node.position.distance_to(a.goal)
	if distance>1.5 or not unobstructed(node.position+Vector3.UP,a.goal+Vector3.UP):
		walk(a,dt,4.3)
		return
	var dir:Vector3=a.goal-node.position
	node.rotation.y=atan2(dir.x,dir.z)
	if clock>=a.attack:
		node.set_meta("swing_start",clock-.21)
		Audio.emit(field,"combat.blade",node.position+Vector3.UP,.45)
		damage(3,"Town guard",a.node.position)
		a.attack=clock+1.5

const Agendas = preload('res://scripts/agendas.gd')

func resident(a:Dictionary,dt:float) -> void:
	if a.has("stag"):
		Life.Stag.tick(self,a,dt)
		return
	if Agendas.resident(self,a,dt): return
	if a.group=='citizen':
		Life.tick(self,a,dt)
		return
	if a.kind=="guard" and Life.defend(self,a,dt): return
	if not homes.has(a.village): return
	var village:Homes = homes[a.village]
	var t:float = world._time
	if shift(a,dt,t): return
	var guard:bool = a.kind=="guard"
	var bedtime:bool = (t>.26 and t<.49) if guard else (t<.24 or t>.78)
	var door:Dictionary = village.doors[Homes.ROOMS[a.kind]]
	var entry:Vector3 = a.square+door.point
	var bed:Vector3 = a.square+village.beds[a.kind]
	var front := 1 if door.point.z<0 else -1
	var node:Node3D = a.node
	var pos := node.position
	var aisle := Vector3(entry.x,entry.y,bed.z+.8*front)
	if a.sleeping:
		if bedtime: return
		node.rotation = Vector3.ZERO
		node.position = aisle
		node.set_process(true)
		a.sleeping = false
		a.routine = "leave"
		pos = aisle
	if pos.distance_to(entry)<1.9: door.timer = 1.3
	if bedtime and a.routine=="work": a.routine = "street"
	if not bedtime and a.routine in ["street","porch","inside","bed"]:
		a.routine = "leave" if (pos.z-entry.z)*front<0 else "return"
	var target:Vector3 = a.home
	match a.routine:
		"street": target = Vector3(pos.x,pos.y,a.square.z)
		"porch": target = Vector3(entry.x,entry.y,a.square.z)
		"inside": target = entry-Vector3(0,0,1.3*front)
		"bed": target = aisle
		"leave": target = entry+Vector3(0,0,1.5*front)
		"return": target = Vector3(pos.x,pos.y,a.square.z)
		"work":
			if guard:
				target = a.square+Vector3(18*sin(t*TAU*5),0,0)
			elif t>.59 and t<.76 and a.kind in CONCERT:
				target=a.square+CONCERT[a.kind]
				if pos.distance_to(target)<.46:
					var facing:Vector3=a.square+CONCERT.bard-pos
					node.rotation.y=PI if a.kind=="bard" else atan2(facing.x,facing.z)
					node.rotation.z=0
					return
			elif t>.56:
				target = a.square+Vector3(JOBS.find(a.kind)-4,0,1)
			elif a.kind=="farmer":
				target.z += 4+3*sin(t*TAU*10)
			# Between shifts, visit the street and return to the stall. Offset
			# departures by identity so the square never moves in lockstep.
			if not guard and a.kind!="farmer" and clock>0 and not (t>.59 and t<.76 and a.kind in CONCERT):
				var beat := fposmod(clock+posmod(a.key.hash(),14),14.0)
				if beat<7:
					target.x += 2.5 if target.x<=a.square.x else -2.5
					target.z = a.square.z
			if absf(pos.x-target.x)>.45:
				target = Vector3(pos.x,pos.y,a.square.z) if absf(pos.z-a.square.z)>.45 else Vector3(target.x,pos.y,a.square.z)
	if a.routine!="work" and pos.distance_to(target)<.47:
		if a.routine=="bed":
			node.set_process(false)
			node.rotation = Vector3(-PI*.5,0,0)
			if front<0: node.rotate_y(PI)
			node.position = bed+Vector3(0,.72,.82*front)
			a.aisle = aisle
			a.sleeping = true
			return
		if a.routine=="porch": node.position.x = entry.x
		a.routine = {"street":"porch","porch":"inside","inside":"bed","leave":"return","return":"work"}[a.routine]
		return
	a.goal = target
	walk(a,dt,1.75)

func say(s:String) -> void:
	message = s
	until = clock+2.5

func sync_packs(p:Vector3) -> void:
	var packs:Array=world._inventory.packs
	for i in pack_nodes.keys():
		if i>=packs.size() or pack_nodes[i].position!=Packs.at(packs[i]) or p.distance_to(pack_nodes[i].position)>36:
			pack_nodes[i].queue_free()
			pack_nodes.erase(i)
	for i in packs.size():
		if not pack_nodes.has(i) and p.distance_to(Packs.at(packs[i]))<=36:
			pack_nodes[i]=Packs.marker(packs[i])
			add_child(pack_nodes[i])

func gear_action(p:Vector3, use:bool) -> String:
	if guarding or horse_ride.mounted or rowboat.mounted: return ''
	if world._inventory.selected_id() == rowboat.ITEM:
		rowboat.tick(self,p)
		if not rowboat.hull: return rowboat.hint(self,p,use,true)
	var hint:String = horse_ride.gear_hint(self,p,use)
	if hint.is_empty(): hint = wolf_friend.gear_hint(self,p,use)
	return hint

func interact(p:Vector3,use:bool) -> String:
	# A dismount attempt must never fall through into trading or taking loot.
	if rowboat.mounted: return rowboat.hint(self,p,use)
	if horse_ride.mounted: return horse_ride.hint(self,p,use)
	var travel:String=wolf_pack.hint(self,p,use)
	if travel.is_empty(): travel=mage_hall.hint(self,p,use)
	if travel.is_empty(): travel=horse_ride.hint(self,p,use)
	if travel.is_empty(): travel=castle_stable.hint(self,p,use)
	if travel.is_empty(): travel=rowboat.hint(self,p,use)
	if not travel.is_empty(): return travel
	var cart:String=old_mines.hint(self,p,use)
	if cart!="": return cart
	var rune:String=vaults.hint(self,p,use)
	if rune!="": return rune
	var packs:Array=world._inventory.packs
	var pack_distance:=2.4
	var index:=-1
	for i in packs.size():
		var pos:=Packs.at(packs[i])
		if p.distance_to(pos)<pack_distance and unobstructed(p+Vector3.UP,pos+Vector3.UP*.35):
			pack_distance=p.distance_to(pos)
			index=i
	# A fallen warden's loot must not steal the interaction at the reliquary.
	if index>=0:
		for actor in actors.values():
			if actor.group=='loot' and p.distance_to(actor.node.position)<=pack_distance:
				index=-1
				break
	if index>=0:
		var hint:=OS.get_keycode_string(Bindings.key('interact'))+('   Recover belongings' if packs[index].recovery else '   Take spoils')
		if use:
			var goods:=Packs.take(world._inventory,index)
			say('Bag full' if goods.is_empty() else goods)
			if not goods.is_empty():
				Audio.pickup(self)
				sync_packs(p)
				save()
		return hint
	if world is WorldRoot:
		var objective:String=writs.field.hint(self,p,use)
		if objective!='': return objective
	if not decor.pieces.is_empty():
		if world is WorldRoot:
			var job := preload("res://scripts/prop_use.gd").hint(self,p,use)
			if not job.is_empty(): return job
		var picked := decor.target(world.player.get_node_or_null("Camera3D"))
		if picked!="":
			var bind:=OS.get_keycode_string(Bindings.key('interact'))
			if not Input.is_key_pressed(KEY_SHIFT):
				var needed := preload('res://scripts/kiln.gd').replacement(world._inventory,picked,decor.records[picked])
				if needed != '': return 'Shift+%s   Pick up, then place a %s here to recover batch' % [bind,needed]
				var action:=preload('res://scripts/build_mechanisms.gd').hint(self,picked,use)
				if action!='': return action
				action=preload('res://scripts/homestead.gd').hint(self,picked,use)
				if action!='': return bind+'   '+action+'   Shift+'+bind+'   Pick up'
			if preload('res://scripts/homestead.gd').has_contents(self,picked):
				return 'Collect furnace output before pickup' if world._inventory.kilns.has(picked) else 'Empty storage before pickup'
			var title := Items.item_name(int(decor.records[picked][0]))
			if use:
				if decor.take(picked):
					save()
					say("Picked up "+title)
				else: say("Inventory full")
			return OS.get_keycode_string(Bindings.key("interact"))+"   Pick up "+title
	if world is WorldRoot:
		var house_bed:String=estates.bed_hint(self,use)
		if house_bed!='': return house_bed
	for village in homes.values():
		var door:Dictionary = village.nearby(p)
		if not door.is_empty():
			if use:
				door.manual = not door.manual
				Audio.emit(field,'village.door' if door.manual else 'village.door_close',door.node.global_position,.5)
			return OS.get_keycode_string(Bindings.key("interact"))+"   "+("Close" if door.manual else "Open")+" oak door"
	var bed_hint:=Beds.hint(self,use)
	if bed_hint!='': return bed_hint
	if world is WorldRoot:
		var post:Dictionary=writs.nearby(self,p)
		if not post.is_empty():
			if alarms.get(post.town,0)>clock: return 'Guards alerted — board closed'
			if world.player_held_by_stream or not world._inv_loaded: return 'Notice board • Loading…'
			if use: open_character(post)
			return ('Interact' if world.player.touch_mode else OS.get_keycode_string(Bindings.key('interact')))+'   Read notice board'
	var offer:=ports.hint(self,use)
	if offer=='': offer=_road_offer(use)
	if offer!='': return offer
	var best := 3.3
	var chosen := {}
	for a in actors.values():
		if a.group not in ["town","loot","citizen"] or a.get("sleeping",false) or not a.node.visible: continue
		var d:float = p.distance_to(a.node.position)
		if a.get('steward',false) and (d>=best or not estates.facing(self,a)): continue
		if d<3.3 and a.get('stag')=='tap' and Life.Stag.at_bar(a,p) and unobstructed(p+Vector3.UP*1.55,a.node.position+Vector3.UP*1.5):
			chosen = a
			break
		if d<best and a.group in ['citizen','town'] and not unobstructed(p+Vector3.UP*.55,a.node.position+Vector3.UP*1.35): continue
		if d<best:
			best = d
			chosen = a
	if chosen.is_empty(): return ""
	var key:String = chosen.key
	var touch:bool=world is WorldRoot and world.player.touch_mode
	var bind := "Interact" if touch else OS.get_keycode_string(Bindings.key("interact"))
	var inv:PlayerInventory = world._inventory
	if chosen.group=="loot":
		var warden:=String(key).trim_suffix('loot')+'warden'
		if actors.has(warden) or not state.has('dead/'+warden): return "Defeat the crypt warden"
		if use:
			if inv.add(B.DIAMOND_ORE)==1:
				state[key] = true
				remove_actor(key)
				var treasure := economy.roll("chest")
				inv.gold += treasure
				Coin.jingle(self)
				say("Diamond ore and %d gold" % treasure)
				save()
			else: say("Inventory full")
		return bind+"   Open the reliquary"
	if alarms.get(chosen.village,0)>clock: return "Guards alerted — trading suspended"
	if use and speech.owner!=chosen.key: speech.interrupt(self)
	if chosen.get('steward',false): return estates.hint(self,chosen,use,bind)
	var question:String=writs.consult(self,chosen,use,bind)
	if not question.is_empty(): return question
	var staff:bool = chosen.has('stag') and chosen.kind=='innkeeper'
	var keeper := ShopShift.keeper(chosen)
	if keeper and not ShopShift.available(self,chosen):
		if use and not speech.ask(self,chosen): preload('res://scripts/court_dialogue.gd').talk(self,chosen)
		var speaker := preload('res://scripts/court_dialogue.gd').display_role(chosen)
		return bind+'   Talk to '+speaker+(' · Open all hours' if chosen.has('quartermaster_yaw') else ' · Shop hours 8 am–4 pm')
	if chosen.group=='citizen' and not staff and not keeper:
		if chosen.title=='King' and world is WorldRoot:
			if use:
				open_character({royal=true,town=chosen.village,node=chosen.node,key=key})
			return bind+'   Talk to King   ·   Royal writ'
		var role := preload('res://scripts/court_dialogue.gd').display_role(chosen)
		var activity:String = '' if chosen.activity==chosen.title else ' · '+chosen.activity
		const Issuers = preload('res://scripts/charter_issuers.gd')
		if Issuers.available(self,chosen):
			var follow := Issuers.follow_up(self,chosen,bind,role,use)
			if follow!='': return follow
			activity = ' · Has work'
		if use and not speech.ask(self,chosen) and not Agendas.talk(self,chosen):
			preload('res://scripts/court_dialogue.gd').talk(self,chosen)
		return bind+'   Talk to '+role+activity
	var title:String = chosen.title if staff else chosen.kind.capitalize()
	if chosen.has('shop_label'): title += ' · '+chosen.shop_label
	elif chosen.has('agenda'): title += ' · '+chosen.activity
	elif chosen.node.task>=0: title += " · "+TASKS[chosen.node.task]
	if use and Input.is_key_pressed(KEY_SHIFT):
		if not speech.ask(self,chosen): preload('res://scripts/court_dialogue.gd').talk(self,chosen)
	elif chosen.kind=='hunter' and chosen.group=='town':
		return castle_stable.livestock(self,chosen,use)
	elif use:
		var panel := Market.new()
		add_child(panel)
		# The Red Stag trades from one stock ledger, even across shifts.
		panel.show_shop(self,{"kind":"innkeeper","key":chosen.village+"innkeeper","issuer":chosen} if staff else chosen)
		_shop_voice(panel,chosen.kind,chosen.key,chosen.node)
	return bind+"   Trade with "+title+("" if touch else "    Shift+"+bind+"   Talk")

func _shop_voice(panel:Market,kind:String,key:String,node:Node3D) -> void:
	if not panel.active: return
	var line:String=speech.greet(self,kind,node)
	# First draw only: selecting an item or trading replaces the caption.
	if line!='': panel.title(line,514,568,17,panel.GOLD)
	panel.tree_exiting.connect(func():
		if not panel.viewing_orders: speech.farewell(self,kind,key,node))

# Revalidate the actual traveler, not just the common caravan ledger.
func _road_reachable(node) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree() or not node.is_visible_in_tree(): return false
	if not road_folk.merchants().any(func(t): return t.node==node and t.get('target','')==''): return false
	var cam:Camera3D=world.player.get_node_or_null('Camera3D')
	if not cam or (world.player.global_position-Vector3.UP*.85).distance_to(node.global_position)>3.3: return false
	return unobstructed(cam.global_position,node.global_position+Vector3.UP*1.18)

func _road_offer(use:bool) -> String:
	if not world is WorldRoot or get_tree().paused: return ''
	var cam:Camera3D=world.player.get_node_or_null('Camera3D')
	if not cam: return ''
	var choice:Node3D
	var best:=.87
	for t in road_folk.merchants():
		var torso:Vector3=t.node.global_position+Vector3.UP*1.18
		var facing:float=-cam.global_basis.z.dot(cam.global_position.direction_to(torso))
		if facing>best and _road_reachable(t.node):
			best=facing
			choice=t.node
	if not choice: return ''
	if use:
		var panel:=Market.new()
		add_child(panel)
		panel.show_shop(self,{kind='merchant',key='road_market',road_check=_road_reachable.bind(choice)})
		_shop_voice(panel,'merchant','road_market',choice)
	var action:='Interact' if world.player.touch_mode else OS.get_keycode_string(Bindings.key('interact'))
	return action+'   Trade with travelling merchant'

func open_character(source:Dictionary={}) -> void:
	if has_node("CharacterSheet") or get_tree().paused: return
	if not source.is_empty(): speech.interrupt(self)
	var panel = preload("res://scripts/character_sheet.gd").new()
	panel.name = "CharacterSheet"
	add_child(panel)
	# Party is rebuilt on each visit. Keep its last explicit choice per world.
	var preferred:String=horse_ride.selection(self)
	panel.selected_horse=preferred
	panel.tree_exiting.connect(func():
		var key:String=panel.selected_horse
		if not key.is_empty() and key!=preferred and is_inside_tree():
			state.selected_horse=key
			save()
	)
	panel.open(self,source)

func open_grimoire() -> void:
	if get_tree().paused or world.player_held_by_stream: return
	preload('res://scripts/grimoire.gd').open(self)

func _unhandled_key_input(event:InputEvent) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player): return
	if event is InputEventKey and event.pressed and not event.echo and world.player.captured() and not world.player.inventory_open:
		if event.keycode==Bindings.key('call_horse') and Bindings.conflict('call_horse',event.keycode).is_empty():
			get_viewport().set_input_as_handled()
			if health>0 and not world.player_held_by_stream: horse_ride.call_horse(self)
			return
		var action:String = arcana.shortcut(event.keycode)
		if not action.is_empty():
			get_viewport().set_input_as_handled()
			if action=='grimoire': open_grimoire()
			else: arcana.cast(self,action)
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==Bindings.key('eat') and world.player.captured():
		get_viewport().set_input_as_handled()
		var serving:int=world._inventory.selected_id()
		if serving in Food.POTIONS and world is WorldRoot:
			world._drink.begin(self)
			return
		if world is WorldRoot and (world._drink.bottle or (is_instance_valid(world._arm_view) and world._arm_view._eat_left > 0)): return
		if Food.eat(self) and world is WorldRoot and is_instance_valid(world._arm_view):
			world._arm_view.play_eat(serving)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==Bindings.key("character") and world.player.captured():
		get_viewport().set_input_as_handled()
		open_character()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==Bindings.key("interact") and world.player.captured():
		interact(world.player.global_position-Vector3.UP*.85,true)

func damage(amount:int,source:String,attacker_pos:=Vector3.INF,magic:=false) -> void:
	if clock<hurt_until or world._inventory.is_creative(): return
	impact_direction=Vector2.ZERO
	if attacker_pos.is_finite():
		var relative:Vector3=world.player.global_basis.inverse()*(attacker_pos-world.player.global_position)
		impact_direction=Vector2(relative.x,relative.z).normalized()
	impact_until=clock+.65
	blocked=guarding and impact_direction.y<-.35 and stamina>=18 and world._inventory.equipped.has('shield')
	if blocked:
		stamina-=18
		hurt_until=clock+.45
		Audio.emit(field,'combat.plate',Vector3.INF,.5)
		say('Blocked   −18 stamina')
		return
	hurt_until = clock+1.3

	amount = maxi(1,roundi(amount*(100-resist(magic))/100.0))
	amount = bound_magic.mitigate(amount)
	health -= amount
	var hurt := $Status/Hurt as ColorRect
	hurt.color.a = .24
	var pulse := create_tween()
	pulse.tween_property(hurt,"color:a",0.0,.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var cam := world.player.get_node_or_null("Camera3D") as Camera3D
	if cam:
		pulse.parallel().tween_property(cam,"rotation:z",deg_to_rad(-2.4),.065)
		pulse.parallel().tween_property(cam,"rotation:z",0.0,.25).set_delay(.065).set_trans(Tween.TRANS_SINE)
	Audio.emit(field,'combat.down' if health<=0 else 'combat.hurt')
	say("%s   −%d HP" % [source,amount])
	if health<=0:
		bound_magic.clear()
		school_magic.clear()
		conjure.dismiss()
		if world is WorldRoot and world.hud is GameHUD and world.hud._station!=null:
			world.hud._close_station()
		if world is WorldRoot: world._drink.cancel()
		if horse_ride.mounted: horse_ride._leave(world.player)
		if rowboat.mounted: rowboat._leave(world.player)
		var lost_at:Vector3=world.player.global_position-Vector3.UP*.84
		Packs.defeat(world._inventory,lost_at)
		state.hunger=75.0
		stamina=max_stamina
		var bed_spawn:Variant = preload("res://scripts/home_spawn.gd").spawn(self)
		world.player.global_position = bed_spawn if bed_spawn!=null else origin
		world.player.velocity = Vector3.ZERO
		health = max_health
		alarms.clear()
		hurt_until = clock+6
		say("Respawned   •   Fell at %d, %d, %d" % [lost_at.x,lost_at.y,lost_at.z])
		if world is WorldRoot and writs.field.hollows.fallen(self): message+='   •   Die returned to press'
		Audio.emit(field,'combat.respawn')
	save()

func player_hit(a:Dictionary,power:int,weapon:=0) -> void:
	if not is_same(actors.get(a.key),a): return
	# Held jabs still land, but only a deliberate opening can break a cast.
	var rapid := weapon == 566 and clock - last_stab < .5
	if weapon == 566: last_stab = clock
	if a.group not in ['enemy','boss']:
		hit(a,power,true)
		return
	focused_enemy=a
	focus_until=clock+4
	Tactics.pressure(self,a,weapon)
	if clock<a.get('open_until',0) and not a.get('punished',false) \
			and weapon not in [205,571] and not WeaponStats.Magic.SPELLS.has(weapon) and WeaponStats.base_damage(weapon)>0:
		a.punished=true
		say('Opening   •   Critical ×2')
		hit(a,power*2,true,false)
		return
	# Committed specials hold their ground; hits still deal full damage.
	if a.has("tell") or rapid or clock < a.get("braced_until",0):
		hit(a,power,true,false)
		return
	var critical:bool=a.get('aim','')=='player'
	if critical:
		power*=2
		a.erase('aim')
		if a.node.has_meta('swing_start'): a.node.remove_meta('swing_start')
		a.attack=clock+.75
		if a.get('heavy',false):
			a.braced_until=clock+2.6
		say('Counterstrike   •   Critical ×2')
	hit(a,power,true)
	if a.hp<=0: return
	# A hit must not shorten a warning, or release a sentry before the camp cue.
	a.stagger_until=maxf(a.get('stagger_until',0.0),clock+(.42 if critical else .12))
	if a.group=='boss': return
	var away:Vector3=a.node.position-world.player.global_position
	away.y=0
	var shove:={'node':a.node,'group':a.group,'goal':a.node.position+away.normalized(),'replan':INF}
	for i in (4 if critical else 1):
		var next:=advance(shove,.14)
		if next.y!=a.node.position.y: break
		a.node.position=next

func hit(a:Dictionary,amount:int,by_player:=false,flinch:=true) -> void:
	if a.hp <= 0 or amount <= 0: return
	# A late hit must not claim a replacement actor with the same site key.
	if not is_same(actors.get(a.key),a): return
	if a.has('writ'):
		if world._inventory.is_creative(): return
		if not by_player and not a.get('guard_assist',false):
			amount=mini(amount,a.hp-1)
			if amount<=0: return
	if by_player and a.group in ['town','citizen']:
		alarms[a.village]=clock+30.0
		speech.alarm(self,a)
		# Keep quest and trade roles available; assaults still trigger pursuit.
		amount=mini(amount,a.hp-1)
	if by_player and a.group=="animal":
		a.flee_until=clock+3.0
	var at:Vector3=a.node.position+Vector3.UP*.7
	if a.group=='animal':
		var fall:='animal.small_fall' if a.kind in ['rabbit','chicken','robin'] else 'animal.fall'
		Audio.emit(field,fall if amount>=a.hp else a.kind+'.injury',at,.75)
	elif a.group in ['enemy','boss']:
		if by_player: a.guard_assist=true
		if amount>=a.hp:Audio.emit(field,a.sound+'.death',at)
		elif not (by_player and Audio.random.randf()<.35 and speech.hurt(self,a,at)):
			Audio.emit(field,a.sound+'.hurt',at,.55)
	a.hp -= amount
	if flinch: a.hit = clock+.17
	if a.hp>0 and not a.get("sleeping",false):
		var recoil:Tween = a.node.create_tween()
		recoil.tween_property(a.node,"rotation:x",-.24 if flinch else -.06,.055)
		recoil.tween_property(a.node,"rotation:x",0.0,.18)
		if a.group in ["enemy","boss"]:
			var number:=Label3D.new()
			number.text="−%d" % amount
			number.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			number.modulate=Color("ffb680")
			number.font_size=54
			number.outline_size=12
			add_child(number)
			number.position=at+Vector3.UP*.85
			var float_up:=number.create_tween()
			float_up.tween_property(number,"position:y",number.position.y+.55,.62)
			float_up.parallel().tween_property(number,"modulate:a",0.0,.32).set_delay(.30)
			float_up.tween_callback(number.queue_free)
	if a.hp<=0:
		Tactics.cancel(a)
		if a.get('no_reward',false): by_player=false
		var signet:bool=a.group=='boss' and world is WorldRoot and writs.field.Vault.killed(self,a,by_player)
		if by_player and a.group in ['enemy','boss','animal']: scatter(a)
		if by_player and a.group in ["enemy","boss"]:
			var bonus := economy.reward(world._inventory,"first_hunt","world")
			if bonus: say("First hunt   +%d gold" % bonus)
		if a.has('writ'): writs.field.defeated(self,a)
		else: state["dead/"+a.key] = world._day
		actors.erase(a.key)
		var body:Node3D = a.node
		body.set_process(false)
		body.scale = a.base_scale
		var fall := body.create_tween()
		var lift := .12 if a.kind in ["robin","chicken","rabbit"] else .32*body.scale.y
		# Quadrupeds face +X. Roll around the spine, not the hip-to-sky axis.
		var axis:="rotation:z"
		if a.group=="animal":
			axis="rotation:x"
			var local_box:=body_bounds(a,true)
			lift=local_box.end.z
		fall.tween_property(body,axis,PI*.5,.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.parallel().tween_property(body,"position:y",body.position.y+lift,.46)
		fall.tween_interval(3.4)
		fall.tween_property(body,"position:y",body.position.y-1.8,.6)
		fall.tween_callback(body.queue_free)
		if a.group=="boss":
			if a.key.begins_with('vault/') and a.key.ends_with('/warden'):
				state[a.key.trim_suffix('warden')+'hour'] = world._time
			var bounty := economy.reward(world._inventory,"crypt_bounty",a.key) if by_player else 0
			say(("King’s signet secured" if signet else "Reliquary unlocked")+"    Bounty +%d gold" % bounty)
		if by_player and a.group in ["enemy","boss","animal"] and not world._inventory.is_creative():
			var reward := Progression.reward(a)
			gain_xp(reward)
			preload('res://scripts/reward_fx.gd').burst(self,world.player,body.position,2 if reward < 25 else 4)
		save()

func foe_turn(a:Dictionary, player_feet:Vector3, dt:float) -> void:
	var boss:bool = a.group=="boss"
	var radius := 15.0 if boss else 24.0
	var defender:Node3D = aggro.pick(self,a,player_feet,radius)
	var p := defender.position if defender else player_feet
	var d:float = a.node.position.distance_to(p)
	var active:bool = d<radius and absf(p.y-a.node.position.y)<4
	if active and not a.get('engaged',false) and unobstructed(a.node.position+Vector3.UP,p+Vector3.UP):
		a.engaged=true
		if a.has('writ') and not world._inventory.is_creative():
			var job:Dictionary=writs.active(self).get(a.writ,{})
			if job.has('channel') and job.get('tier')==3:
				writs.Sound.play(self,'legendary')
		if clock>=focus_until:
			focused_enemy=a
			focus_until=clock+3
		speech.challenge(self,a,player_feet)
	elif not active and a.get('engaged',false):
		a.engaged=false
		if d<25 and a.sound in Audio.NONVERBAL: Audio.emit(field,a.sound+'.retreat',a.node.position+Vector3.UP,35)
	if active and a.get('drilled',false) and not a.has('tell') and not world._inventory.is_creative() and Orders.rally(self,a,player_feet): return
	var enraged:bool=boss and a.hp*2<=a.max_hp
	a.goal = p if active else a.home
	if not active and a.has("patrol") and int(clock/9)%2==0: a.goal=a.patrol
	var can_reach:bool=d<(1.95 if a.heavy else 1.65) and p.y-a.node.position.y<.85 and unobstructed(a.node.position+Vector3.UP,p+Vector3.UP)
	if a.has('order_phase'):
		if Orders.tick(self,a,player_feet,p,active,dt): return
	elif Tactics.tick(self,a,p,active,enraged): return
	if active and spells.cast(self,a,defender if defender else "player",dt): return
	if active and not defender and not can_reach and door_siege.press(self,a,p): return
	if active and Tactics.maneuver(self,a,p,dt): return
	if not can_reach:
		a.erase("aim")
		walk(a,dt,a.pursuit * (1.25 if enraged else 1.0) if active else 2.25)
	elif clock>=a.attack and contact(a,"@ally:"+str(defender.get_instance_id()) if defender else "player"):
		if a.kind=='silex_mite':
			preload('res://scripts/writ_audio.gd').effect(self,'snap',a.kind,a.node.position+Vector3.UP,a.sound+'.attack',.85)
		else: Audio.emit(field,a.sound+'.attack',a.node.position+Vector3.UP,.85)
		if defender: aggro.harm(self,defender,a.power+int(enraged))
		else: damage(a.power+int(enraged),a.title,a.node.position,a.kind in ['ghost','necromancer','witch','sorcerer','dragon'])
		a.attack = clock + (maxf(1.1,a.recovery*.72) if enraged else a.recovery)

func contact(a:Dictionary,target:String) -> bool:
	var dir:Vector3=a.goal-a.node.position
	a.node.rotation.y=atan2(dir.x,dir.z)
	var windup:=.24
	if a.get('heavy',false): windup=.43
	elif a.kind in ['goblin','giant_spider']: windup=.18
	if a.get("aim","")!=target or clock-a.get("started",-1.0)>windup+.21:
		a.node.set_meta('windup',windup)
		a.aim=target
		a.started=clock
		a.node.set_meta("swing_start",clock)
		return false
	if clock-a.started<windup: return false
	a.erase("aim")
	return true

func hunt(a:Dictionary,target:Dictionary,force:=4) -> void:
	if a.group in ['town','citizen'] and target.group not in ['enemy','boss']: return
	a.goal = target.node.position
	if a.node.position.distance_to(a.goal)<1.6 and clock>=a.attack and unobstructed(a.node.position+Vector3.UP,a.goal+Vector3.UP):
		if a.group in ['town','citizen']:
			if not contact(a,target.key): return
			Audio.emit(field,"combat.blade",a.node.position+Vector3.UP,.45)
			Life.guard_hit(self,target,force)
			a.attack = clock+.8
		else:
			hit(target,4)
			a.attack = clock+1

# Cache the mesh references, not the pose: limbs, turning and sleeping change the bounds.
func body_bounds(a:Dictionary,local:=false) -> AABB:
	if not a.has("parts"):
		a.parts=[]
		for mesh in a.node.find_children("*","MeshInstance3D",true,false):
			if not mesh.has_meta(&"exclude_from_body_bounds"):
				a.parts.append(mesh)
	var bounds:=AABB()
	for part:MeshInstance3D in a.parts:
		if not part.is_visible_in_tree() or not part.mesh: continue
		var pose:Transform3D=part.global_transform
		if local: pose=a.node.global_transform.affine_inverse()*pose
		var box: AABB=pose*part.get_aabb()
		bounds=box if not bounds.has_volume() else bounds.merge(box)
	return bounds if local else bounds.grow(.18)

func strike(cam:Camera3D,reach:float,struck:bool,placement_probe:bool=false) -> bool:
	var id:int = world._inventory.active_item()
	var best := reach if placement_probe and not struck else minf(16 if id in [205,571] else 4,reach)
	var picked := {}
	var eye := cam.global_position
	var dir := -cam.global_basis.z
	for a in actors.values():
		if a.group not in ["enemy","boss","animal","town","citizen"] or not a.node.visible or a.get('title','')=='Child': continue
		if eye.distance_squared_to(a.node.global_position)>pow(best+6,2): continue
		var box := body_bounds(a)
		var point = eye if box.has_point(eye) else box.intersects_ray(eye,dir)
		if point!=null and eye.distance_to(point)<best and unobstructed(eye,point) and unobstructed(point,box.get_center()):
			best = eye.distance_to(point)
			picked = a
	if not placement_probe and id not in [205,571] and not WeaponStats.Magic.SPELLS.has(id):
		if sea_shark.strike(self,cam,best,struck): return true
	if picked.is_empty(): return false
	if struck:
		var power := attack_power(id)
		if id in [205,571] and not world._inventory.is_creative() and not world._inventory.remove(206):
			say("Need an arrow")
			return true
		if id in [574,575,576,584]:
			var cost := Skills56.mana_cost(self,25)
			if not world._inventory.is_creative() and not spend_mana(cost):
				Audio.emit(field,'magic.fizzle')
				say("Need %d mana" % cost)
				return true
		var cue:String={574:'magic.ember',575:'magic.frost',576:'magic.grove',584:'magic.cast_start',205:'combat.bow',571:'combat.bow'}.get(id,'combat.blade')
		Audio.emit(field,cue)
		player_hit(picked,power,id)
	return true

func tick_furnaces(dt:float) -> void:
	if world._inventory.kilns.is_empty(): return
	preload('res://scripts/kiln.gd').tick(self,dt)
	# Streamed meshes can be replaced while the job keeps running.
	for key in world._inventory.kilns:
		var piece=decor.pieces.get(key)
		if not is_instance_valid(piece): continue
		var burning:bool=world._inventory.kilns[key].remaining>0
		if piece.get_meta('lit_kiln',false)==burning: continue
		preload('res://scripts/furnace_fx.gd').set_burning(piece,burning)
		piece.set_meta('lit_kiln',burning)

func _physics_process(dt:float) -> void:
	_sync_difficulty()
	if not world.player or world.player_held_by_stream or world.regions.is_empty():
		sea_shark.cancel()
		return
	var p:Vector3 = world.player.global_position-Vector3.UP*.84
	if not initialized:
		origin = world.player.global_position
		initialized = true
	clock += dt
	if world is WorldRoot: writs.resume(self)
	guarding=world.player.captured() and not world._inventory.is_creative() and world._inventory.equipped.has('shield') and Input.is_key_pressed(Bindings.key('guard')) and stamina>=18
	recover_mana(dt)
	tick_furnaces(dt)
	Food.tick(self,dt)
	if world.player.captured() and not world.player.inventory_open and Input.is_key_pressed(Bindings.key('jump')):
		preload('res://scripts/build_mechanisms.gd').climb(self)
	collect(p)
	var night:bool = world._time<.23 or world._time>.77
	if clock>=next_scan:
		next_scan = clock+.65
		sync_packs(p)
		for a in actors.values():
			if a.node.position.distance_to(p)>100 or (a.key.begins_with("night") and not night): remove_actor(a.key)
		for cell in sites.keys():
			if not world.regions.has(cell): sites.erase(cell)
		populate(p)
		wilderness(p,night)

	vaults.tick(self,p)
	if world is WorldRoot: writs.field.tick(self,p,dt)
	old_mines.tick(self,p)
	belt_lantern.tick(self,p,dt)
	horse_ride.tick(self,p)
	deep_caves.tick(self,p)
	wood_witch.tick(self,p)
	if world is WorldRoot: highway_stairs.tick(self,p)
	highway_signs.tick(self,p)
	wayside_huts.tick(self,p)
	highway_stops.tick(self,p)
	road_folk.tick(self,p)
	predators.tick(self,p)
	castle_stable.tick(self,p)
	mage_hall.tick(self,p)
	wolf_friend.tick(self,p)
	wolf_pack.tick(self,p)
	arcana.tick(self,dt)
	bound_magic.tick(self,p)
	school_magic.tick(self,p)
	conjure.tick(self,p)
	wayfinder.tick(self,p)
	rowboat.tick(self,p)
	if difficulty!=Difficulty.PEACEFUL: cave_encounters.tick(self,p)
	spells.tick(self,dt)
	small_life.tick(self,p,dt)
	if world is WorldRoot:
		sea_shark.tick(self,p,dt)
		sea_reef.tick(self,p,dt)
		ports.tick(self,p,dt)
		sea_fleet.tick(self,p,dt)
	var musician:Node3D=null
	var threat:=false
	for a in actors.values():
		if not actors.has(a.key): continue
		var d:float = a.node.position.distance_to(p)
		if a.kind=="bard" and d<24 and not a.sleeping and a.node.task<0 and a.routine=="work" and a.node.position.distance_to(a.goal)<.55:
			var concert:bool=a.group=='town' and world._time>.59 and world._time<.76 and a.node.position.distance_to(a.square+CONCERT.bard)<.55
			var court:bool=a.group=='citizen' and a.node.position.distance_to(a.square+a.circuit[0])<.55
			if (concert or court) and (not musician or d<musician.position.distance_to(p)):
				musician=a.node
		if a.kind=="guard" and d<20 and alarms.get(a.village,0)>clock:threat=true
		if a.group in ["enemy","boss"] and d<(9 if a.group=="boss" else 16) and absf(a.node.position.y-p.y)<4:
			if unobstructed(a.node.position+Vector3.UP,p+Vector3.UP):threat=true
		if a.group in ['town','citizen','enemy','boss']: preload('res://scripts/stride.gd').track(a.node,dt)
		if d>60 and a.group!="town":
			if a.has("tell"): Tactics.cancel(a)
			continue
		if clock<a.get('stagger_until',0): continue
		if a.group in ["animal","town"]:
			var linger:bool = d<=HeadGlance.RANGE and Vector2(world.player.velocity.x,world.player.velocity.z).length()<1.2
			var eye_height := 1.55 if a.group=="town" else .65
			HeadGlance.update(a,p,dt,linger and unobstructed(a.node.position+Vector3.UP*eye_height,p+Vector3.UP*1.5))
		match a.group:
			"loot":
				if d<4 and not a.key.begins_with("vault/") and not state.has(a.key.trim_suffix("loot")+"trap") and Vector3i(p.floor())==Vector3i((a.home+Vector3(-3,0,0)).floor()): populate(p)
			"animal": wildlife(a,p,dt)
			"town","citizen":
				if a.kind in ['witch','sorcerer'] and not a.get('sleeping',false) and spells.cast(self,a,nearest(a,['enemy','boss'],12),dt): continue
				resident(a,dt)
			"enemy","boss": foe_turn(a,p,dt)

	door_siege.finish_tick(self)
	# A distant foe can already own the central bar without starting battle music.
	var occupied:bool=threat or (clock<focus_until and not focused_enemy.is_empty() and focused_enemy.hp>0 and actors.has(focused_enemy.key))
	speech.tick(self,p,occupied)
	if world is WorldRoot and not occupied and world.player.captured():
		writs.hail(self,p)
		speech.nearby(self,p)
	street.tick(self,p,occupied or not world.player.captured() or speech.owner!='')
	if score.road:
		score.mix(dt,threat,night,musician)
		if world is WorldRoot:field.listen(self,p,night)
	for village in homes.values(): village.tick(dt,world._time,p)
	label.visible = world.player.captured()
	var prompt := gear_action(p,false)
	if prompt.is_empty(): prompt = interact(p,false)
	else:
		var pack_prompt:String = wolf_pack.hint(self,p,false)
		if not pack_prompt.is_empty(): prompt = pack_prompt+'   ·   '+prompt
	if prompt.is_empty() and world._inventory.selected_id() in Food.POTIONS:
		prompt = Food.prompt(self, world._inventory.selected_id())
	if decor.ghost and decor.ghost.visible:
		prompt=('RMB   Place' if decor.valid else 'Blocked')+'    '+OS.get_keycode_string(Bindings.key('rotate'))+'   Rotate'
	var controller := get_node_or_null("/root/GraphicsBoot/PadInput")
	if controller: prompt = controller.prompt(prompt)
	hud.refresh(self)
	var speaking:bool=speech.owner!='' and not speech.danger and message==speech.words
	label.text = "    %d gold    " % world._inventory.gold+(message if until>clock and not speaking else prompt)
