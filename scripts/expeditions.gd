extends RefCounted
## Durable facts live in the writ. Streamed dressing and actors are disposable;
## freeing either must never advance an objective.
const Sites=preload('res://scripts/writ_sites.gd')
const Props=preload('res://scripts/writ_props.gd')
const Foes=preload('res://scripts/writ_foes.gd')
const Family=preload('res://scripts/writ_family.gd')
const Vault=preload('res://scripts/writ_vault.gd')
const Signals=preload('res://scripts/writ_signals.gd')
const Trials=preload('res://scripts/charter_trials.gd')
const Vigil=preload('res://scripts/writ_vigil.gd')
var hollows=preload('res://scripts/hollows.gd').new()
const END={'cache':3,'brood':3,'lost':3,'kin':5,'vault':2,'hollow':4,'signal':4,'wake':2,'sting':4,'vigil':2,'trial':Trials.END}
var retry_at:={}
var scenes:={}
var next_scan:=0.0

func prepare(live,q:Dictionary,type:String) -> bool:
	q.field=type
	match type:
		'trial': q.route=Trials.prepare(live,q)
		'vigil': q.route=Vigil.prepare(live,q)
		'signal','wake','sting': q.route=Signals.prepare(live,q)
		'hollow': q.route=hollows.prepare(live,q)
		'vault': q.route=Vault.assign(live,q)
		'lost','kin': q.route=Family.prepare(live,q)
		'cache': q.route=Sites.cache(live,q)
		'brood':
			q.route=Sites.house(live,q)
			q.slain=[false,false]
	if q.route.is_empty(): return false
	q.target=q.route[0].duplicate()
	return true

func valid(q:Dictionary,type:String) -> bool:
	if type=='': return not q.has('field')
	if type!=q.get('field') or not END.has(type) or q.stage>END[type]: return false
	if not q.get('route') is Array or q.route.size()!=2: return false
	if type in ['brood','kin']:
		if not q.get('slain') is Array or q.slain.size()!=2: return false
		if not (q.slain[0] is bool and q.slain[1] is bool): return false
		if (q.stage>=2)!=q.slain.all(func(dead): return dead): return false
	for at in q.route:
		if not at is Array or at.size()!=3: return false
		for n in at:
			if not (n is float or n is int) or not is_finite(n): return false
	if type=='trial': return Trials.valid(q)
	if type in Signals.TYPES: return Signals.valid(q)
	if type in ['lost','kin']: return Family.valid(q)
	if type=='vault': return Vault.valid(q)
	if type=='hollow': return hollows.valid(q)
	return true

func pending(q:Dictionary) -> bool:
	return q.has('field') and q.stage<END[q.field]

func label(q:Dictionary,live) -> String:
	if q.field=='vigil': return 'Tree' if q.stage==0 else 'Torch'
	if q.field=='trial': return Trials.label(q)
	if q.field in Signals.TYPES: return Signals.label(q)
	if q.field=='hollow': return hollows.label(live,q)
	if q.field=='vault': return ['Vault T%d'%q.tier,'Seal 1','Seal 2','Warden'][Vault.goal(live,q)+1]
	if q.field in ['lost','kin']: return Family.label(q)
	if q.field=='brood': return 'Nest'
	return ['Flag','Dig','Coffer'][int(q.stage)]

func objective(q:Dictionary,live) -> String:
	if q.field=='vigil': return 'Plant a sapling, then Interact' if q.stage==0 else 'Place a torch, then Interact'
	if q.field=='trial': return Trials.objective(q)
	if q.field in Signals.TYPES: return Signals.objective(q)
	if q.field=='hollow': return hollows.objective(live,q)
	if q.field=='vault':
		var goal:=Vault.goal(live,q)
		if goal<0: return 'Enter the marked vault • Tier %d/5'%q.tier
		if goal==2: return 'Defeat the warden beyond the bronze gate'
		return 'Turn seal %d to match its riddle'%(goal+1)
	if q.field in ['lost','kin']: return Family.objective(q)
	if q.field=='brood': return ['Disturb the nest inside the house','Defeat the nest spiders   %d / 2'%q.slain.count(true),'Crush the last egg sac'][int(q.stage)]
	return ['Read the scrap on the torn red pennant','Mine the soil block beneath the red X','Take the sealed coffer from the pit'][int(q.stage)]

func clue(q:Dictionary) -> String:
	if q.field=='vigil':
		return 'Break leaves for a sapling. Use it on the ground between the white stakes, then Interact to name the tree.' if q.stage==0 else 'Equip a torch and Use the soil between the next stakes. Interact to dedicate the light. Both gifts stay in your world.'
	if q.field=='trial': return Trials.clue(q)
	if q.field in Signals.TYPES: return Signals.clue(q)
	if q.kind=='ledger':
		return ['Kit hid the ledger where the watch would see his red pennant. Look for a scrap pinned low on the staff.',
			'“Count the names, not the money. One spade deep.” Mine the soil under the red X. Leave the stakes.',
			'The box bears the privy seal. Lift it from the lip of the pit. The King will need fresh metal for a new seal.'][int(q.stage)]
	if q.field=='hollow': return hollows.clue(q)
	if q.field=='vault':
		var p:=Sites.pos(q.route[0])
		return 'Enter from the north at X %d, Z %d. Follow the compass below for the seals. Wound the warden yourself. Blocked? Choose another vault.'%[floori(p.x),floori(p.z)]
	if q.field in ['lost','kin']: return Family.clue(q)
	if q.field=='brood':
		var entry:=Sites.pos(q.route[1])
		return ['Enter at X %d, Z %d. Look for silk on the floor. Be ready to fight before you disturb it.'%[floori(entry.x),floori(entry.z)],
			'Two spiders guard the silk. Strike each one yourself; then the watch can help. If you lose them, return to the nest.',
			'The floor is still moving. Crush what remains of the nest before the next clutch hatches.'][int(q.stage)]
	return ['Look beyond the houses for a torn red pennant on a leaning staff. Read the courier’s last message.',
		'“One spade deep between two stakes. Whatever you do, don’t break the seal.” Mine the marked block, not the stakes.',
		'The wax is intact. Reach down from the lip and lift out the coffer. If the pit has filled in, clear the covering again.'][int(q.stage)]

func clear(live,id:String) -> void:
	hollows.clear(id)
	retry_at.erase(id)
	Foes.clear(live,id)
	if scenes.has(id):
		scenes[id].queue_free()
		scenes.erase(id)

# The field roster resolves the spider slot by trial tier.
func spawn_trial_foe(live,q:Dictionary,at:Vector3,i:int) -> void:
	Foes.spawn(live,q,at,'giant_spider',i)

func sync(live,q:Dictionary,p:Vector3) -> void:
	if q.field=='hollow':
		hollows.sync(live,q,p)
		return
	if q.field=='vault':
		if pending(q) and live.clock>=retry_at.get(q.id,0):
			retry_at[q.id]=live.clock+1
			Vault.scan(live,q,p)
		return
	var at:=Sites.pos(q.target)
	if not pending(q) or p.distance_to(at)>65 or not live.world.regions.get(Sites.region(at)) is Dictionary:
		if scenes.has(q.id): clear(live,q.id)
		return
	if p.distance_to(at)<18 and live.clock>=retry_at.get(q.id,0):
		retry_at[q.id]=live.clock+1
		var replacement:Array
		match q.field:
			'trial': replacement=Trials.repair(live,q)
			'vigil': replacement=Vigil.repair(live,q)
			_: replacement=Sites.repair(live,q)
		if not replacement.is_empty() and q.route!=replacement:
			clear(live,q.id)
			q.route=replacement
			var index:=0 if q.stage==0 or q.field=='brood' else 1
			if q.field=='trial': index=Trials.station(q,q.stage)
			q.target=q.route[index].duplicate()
			at=Sites.pos(q.target)
			if not live.try_save(): live.mana_dirty=true
			live.say('Site blocked • New lead at '+live.writs.where(at))
	if q.field=='trial' and Trials.action(q)=='fight': Trials.ambush(self,live,q,p)
	if q.field=='brood' and q.stage==1: Foes.brood(live,q,p)
	if q.field=='kin' and q.stage==1: Foes.captors(live,q,p)
	if q.field in Signals.TYPES and q.stage==2: Signals.ambush(live,q,p)
	if scenes.has(q.id): return
	var root:=Node3D.new()
	live.add_child(root)
	root.position=at
	scenes[q.id]=root
	match q.field:
		'trial': Trials.dress(root,q)
		'vigil': Vigil.dress(root,q.stage==0)
		'signal','wake','sting': Signals.dress(root,q)
		'lost','kin': Family.dress(live,root,q)
		'brood': Props.nest(root)
		'cache':
			match int(q.stage):
				0: Props.pennant(root)
				1: Props.cross_mark(root)
				2: Props.coffer(root)

func tick(live,p:Vector3,dt:float) -> void:
	if not live.world._inv_loaded: return
	var jobs:Dictionary=live.writs.active(live)
	if live.clock>=next_scan:
		next_scan=live.clock+.32
		for q in jobs.values():
			if q.has('field'): sync(live,q,p)
		hollows.links(live,jobs,p)
	hollows.tick(live,jobs,p,dt)
	# Finishing a trial here can replace or retire its scene.
	for id in scenes.keys():
		if not jobs.has(id): continue
		if jobs[id].field=='trial': Trials.tick(self,live,jobs[id],p)
		elif jobs[id].field in ['lost','kin']: Family.guide(live,jobs[id],scenes[id],p,dt)

func advance(live,q:Dictionary,at:Vector3,message:String,force_progress:=false) -> void:
	var prev:Array=q.target
	q.stage+=1
	q.target=Trials.destination(q,q.stage).duplicate() if q.field=='trial' else Sites.pack(at)
	if not live.try_save():
		if not force_progress:
			q.stage-=1
			q.target=prev
			live.say('Could not record progress. Try again.')
			return
		live.mana_dirty=true
		message+=' • Save pending'
	elif q.field=='cache' and q.stage==3:
		live.Audio.pickup(live)
	elif q.field=='brood' and q.stage==3:
		preload('res://scripts/writ_audio.gd').effect(live,'crush','brood',Sites.pos(prev)+Vector3.UP*.54,'ui.select',.5)
	elif not force_progress:
		# Mining already has the real material break. No second transient.
		live.Audio.emit(live.field,'ui.select',Vector3.INF,.5)
	clear(live,q.id)
	sync(live,q,live.world.player.global_position)
	live.say(message)
	live.until=live.clock+4

func mined(live,cell:Vector3i,previous:int) -> void:
	if previous not in Sites.SOIL or not live.world._inv_loaded or live.world._inventory.is_creative(): return
	if live.world.get_block_world(cell.x,cell.y,cell.z)!=Blocks.Id.AIR: return
	for q in live.writs.active(live).values():
		if q.get('field')!='cache' or q.stage!=1: continue
		var at:=Sites.pos(q.target)+Vector3.DOWN
		if Vector3i(at.floor())==cell and live.world.player.global_position.distance_to(at)<7:
			advance(live,q,at,'A sealed coffer! Lift it from the pit.',true)
			return

# Called only by LivingWorld.hit, before the enclosing death checkpoint.
func defeated(live,a:Dictionary) -> void:
	if not Foes.credit(live,a): return
	var q:Dictionary=live.writs.active(live)[a.writ]
	if q.field=='trial':
		Trials.defeated(self,live,q)
		return
	if q.field in Signals.TYPES:
		if q.slain.has(false): live.say('One attacker remains!')
		elif Signals.legendary(q) and q.wave==1:
			# Do not spawn here: LivingWorld still owns the last dying actor.
			q.wave=2
			q.slain=[false,false]
			live.say('Wave 2/2 • A second patrol is coming!')
		else:
			q.stage=3
			live.say('Check the false bottom' if q.field=='sting' else 'A light on the ridge! Read the reply.')
		return
	if q.field=='kin':
		if q.slain.has(false):
			live.say('One captor remains!')
			return
		q.stage=2
		q.target=Sites.pack(Family.member(q,0))
		live.say('Camp secured • Cut Mira free')
		return
	if q.slain.has(false):
		live.say('One more spider guarding the nest!')
		return
	q.stage=2
	live.say('The nest is exposed • Crush the eggs')

func hint(live,p:Vector3,use:bool) -> String:
	if live.world.player_held_by_stream or not live.world._inv_loaded: return ''
	if scenes.is_empty() and hollows.empty(): return ''
	if use: p=live.world.player.global_position-Vector3.UP*.85
	var bind:String='Interact' if live.world.player.touch_mode else OS.get_keycode_string(Bindings.key('interact'))
	var hollow:String=hollows.hint(live,p,use,bind)
	if hollow!='': return hollow
	for id in scenes:
		var q:Dictionary=live.writs.active(live).get(id,{})
		if q.is_empty() or not pending(q): continue
		var at:=Sites.pos(q.target)
		if p.distance_to(at)>2.75 or not live.world.regions.get(Sites.region(at)) is Dictionary: continue
		if q.field=='kin' and (q.stage==2 or q.stage==3) and p.distance_to(at)>1.65: continue
		var aim:=at+Vector3.UP*(.8 if q.stage==0 else .54)
		if q.field=='vigil' and q.stage==0: aim=Vigil.face(p,at)
		if q.field=='trial': aim=at+Vector3.UP*1.2
		if not live.unobstructed(p+Vector3.UP*1.5,aim): continue
		if live.world._inventory.is_creative(): return 'Switch to Survival for fieldwork'
		match q.field:
			'trial': return Trials.hint(self,live,q,p,use,bind)
			'vigil': return Vigil.hint(self,live,q,use,bind)
			'signal','wake','sting': return Signals.hint(self,live,q,p,use,bind)
			'lost','kin': return Family.hint(self,live,q,use,bind)
			'brood':
				if q.stage==1: continue
				if q.stage==0:
					if use: advance(live,q,at,'The silk tears • Two spiders!')
					return bind+'   Disturb the nest • Expect spiders'
				if use: advance(live,q,Sites.pos(q.origin),'Nest destroyed • Return to the notice board')
				return bind+'   Crush the egg sac'
			'cache':
				if q.stage==0:
					var pit:=Sites.pos(q.route[1])
					if use: advance(live,q,pit,'“One spade deep.” Dig at the red X • '+live.writs.where(pit))
					return bind+'   Read the courier’s scrap'
				if q.stage==1: return 'Mine the block under the red X'
				if use: advance(live,q,Sites.pos(q.origin),'Coffer recovered • Return to the issuer')
				return bind+'   Lift the sealed coffer'
	return ''
