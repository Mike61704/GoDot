extends RefCounted
## Living owns objectives and XP. Inventory owns goods, gold and payment receipts.
const B = Blocks.Id
const Sound=preload('res://scripts/charter_sound.gd')
const Bowl=preload('res://scripts/writ_bowl.gd')
const Letters=preload('res://scripts/writ_letters.gd')
const ROYAL = ['beacons','bowyers','sealbreak','toll','ledger','fires','witness','assize']
const VERDICTS = {
	Exile='Vale leaves without a title. Kit reads the stolen names in the square. The first new order bears two seals: mine and the village’s.',
	Service='Vale lays aside his chain of office. His first watch is at the unlit gate, beside the men he robbed. Kit lights the beacon.'
}
const LOCAL = ['ferry','glass','garden','kiln','cache','brood','lost','winter','pilgrims','collier','wake','tithe','vigil','bowl']
var field=preload('res://scripts/expeditions.gd').new()
const Charters=preload('res://scripts/charters.gd')
const Issuers=preload('res://scripts/charter_issuers.gd')
const CLASSIC = {
	'bowl': {title='The wedding bowl',gold=54,xp=115,needs=[],
		story='Rain washed the names off my delivery list. Rose, Reed or Star? Find out which bowl belongs to the newlyweds. — Bram',
		ending='They turn the bowl over to show Bram two thumbprints in the clay. “We’d have known our own anywhere.”'},
	'vigil': {title='A name for the hill',field='vigil',gold=82,xp=165,needs=[],
		story='We plant a tree for every child. Who plants for those who never came home? Take a sapling and a torch to my white stakes. — Elin',
		clue='Elin can find the tree by the light now. Take the white ribbon to the board.',
		ending='The old roll of the missing ends with an empty line. Elin leaves it that way. “Somebody’s always on the road.”'},
	'assize': {title='The last levy',field='vault',gold=520,xp=1050,needs=[],
		story='A warden sells us peace with one hand and sends raiders with the other. Break its hold on the frontier. Bring its signet to court.',
		clue='Vale bought one winter of peace with stolen wages. Kit begs for mercy. Should Vale live in exile or serve the watch without pay?',
		ending='The watch elects you Keeper of the Beacons. No one rides out under a dead man’s name again.'},
	'witness': {title='The steward’s son',field='hollow',gold=355,xp=725,needs=[],
		story='Vale locked Kit below a second bell. Two latches hold the grate. Take food and a lamp. Bring him home even if he refuses to speak.',
		clue='Kit has agreed to speak. Return to the King. He wants the watch present to hear what his father did.',
		ending='“He stole the pay,” says Kit. “But he paid it out again. The last warden took it in exchange for keeping a gate shut.”'},
	'fires': {title='An answer in the dark',field='signal',gold=290,xp=570,needs=[],
		story='The posts you helped rebuild can still reach the border. Send Kit’s signal. Vale has knights in black on the road. Expect company.',
		clue='The reply spells “KIT ALIVE”. A second set of lights marks a bell passage. Report both to the King.',
		ending='A light for each stroke of his pen. I taught Kit that trick when he was small. Now I’ll have to ask him to testify against his father.'},
	'wake': {title='Three lights for the living',field='wake',gold=74,xp=145,needs=[],
		story='We hung ribbons at the forks, but my pilgrims are still out in the mist. Send the home call from the twin lanterns. — Brother Ash',
		clue='Three lights wink back through the mist. Bring the count to the board.',
		ending='Ash lays out three dry habits. Four people turn up. “One of them found a wife on the road,” he writes, “and she found us.”'},
	'tithe': {title='The lead penny',field='sting',gold=104,xp=195,needs=[],
		story='The tollmen are back. I’ve painted lead to look like silver. Take the box to their drop, then catch them at it. — Ysabel, dyer',
		clue='The warrant has the same date as the first theft. Take it to the notice board as evidence.',
		ending='Ysabel pins the warrant upside down, the old sign for a dishonest trader. This time even the watch have stopped to read it.'},
	'ledger': {title='The price of a name',field='cache',gold=245,xp=485,needs=[[302,6],[303,2]],
		story='Our pay clerk Kit hid his ledger before he vanished. Find the red pennant. Bring iron and gold too. I want the false seal recast.',
		clue='The book lists dead soldiers still drawing pay. Smelt iron and gold ore in a Bloomery. Bring the ingots and ledger to the King.',
		ending='Every coin went to my steward, Vale. And this last column? Not sums. A signal for the beacon crews. Kit wanted us to find it.'},
	'toll': {title='The bell beneath the hill',field='hollow',item=663,gold=210,xp=460,needs=[],
		story='Two bells, one voice. Ring the bronze bell outside town to cross into the Hollow. Bring back the die that stamped those false orders.',
		clue='The counterfeit die is safe. Return it to the King before the forger can strike another seal.',
		ending='See the nick in this crown? It is on every levy sent to the border. Someone inside my own court ordered those men away.'},
	'collier': {title='One lamp still burning',field='hollow',gold=98,xp=220,needs=[],
		story='My father took his last shift below. I hear his hammer tapping through the bell. Ring it and find him before the lamp goes out. — Bess',
		clue='Giles is above ground. Go to the board for your reward.',
		ending='A charcoal sketch of a man and a girl hangs over the notice. He kept the lamp. She kept the bell rope.'},
	'sealbreak': {title='The broken seal',field='vault',item=662,gold=170,xp=390,needs=[],
		story='The arrow orders bear a dead man’s seal. Follow the mark to the vault. Break its warden’s hold and bring me the signet.',
		clue='The signet matches the raiders’ orders. Return to the King. The gold ring in the arena leads back to the entrance.',
		ending='The signet fits the wax. Someone has been giving orders in the name of the dead.'},
	'bowyers': {title='The black fletching',field='kin',item=661,gold=105,xp=240,needs=[],
		story='My bowyer and her brother have vanished. The same black feathers litter their workshop. Meet my scout. Bring them both back alive.',
		clue='Mira recognised a seal on the raiders’ orders. Take her testimony back to the King.',
		ending='A seal from below the earth. I thought that gate was closed for good. Prepare your arms.'},
	'lost': {title='The trapper’s sister',field='lost',gold=56,xp=125,needs=[],
		story='Owen went out to check our snares and never came home. I’ve put up a blue flag where I lost his trail. Please hurry. — Nell',
		clue='Nell and Owen are together again. Collect their thanks at the board.',ending='A note in two hands. Nell writes a whole page of thanks. Owen adds a single word: “Home.”'},
	'brood': {title='A cradle of silk',field='brood',gold=65,xp=145,needs=[],
		story='Five nights of scratching. Now there’s a mound on the floor and the dogs won’t cross the threshold. Bring a blade. — Widow Fern',
		clue='There are no more eggs under the silk. Report to the board keeper before the widow moves home.',
		ending='Fern is back at her loom. This time, she says, the thread will be her own.'},
	'cache': {title='The dyer’s last delivery',field='cache',gold=46,xp=95,needs=[],
		story='The tollmen took my cart. My courier buried the guild’s silver before they caught him. Look for his red pennant. — Ysabel',
		clue='The dyer’s silver is safe. Return the sealed coffer to the board keeper.',
		ending='The guild can pay its apprentices again. A strip of scarlet wool hangs from your notice in thanks.'},
	'beacons': {title='The missing watch',item=660,gold=48,xp=120,needs=[[B.PLANKS,12],[116,4]],
		story='The last patrol came home without its lanterns. Someone has cut the beacon posts down. Find the sealed dispatch at our notice board.',
		clue='The watch found a black arrow in the timber. Saw logs into planks and bring torches for the replacement beacons.',
		ending='The road will burn bright tonight. That arrow, though… no smith in my service made it.'},
	'ferry': {title='The ferryman’s debt',gold=28,xp=65,needs=[[B.LOG,4],[B.PLANKS,8]],
		story='I took the last family across for nothing. Then the ice took my landing. Spare four whole piles and boards for the deck? — Osric',
		clue='Keep four logs whole. Cut the rest into planks in Crafting.',ending='Osric has tied a coil of new rope to the landing. The first crossing is yours.'},
	'glass': {title='A light in the loft',gold=36,xp=80,needs=[[B.GLASS,4],[116,2]],
		story='Our midwife has been stitching by moonlight since the hail. We need new panes and light enough for two beds. — Sister Fen',
		clue='Look for sand by water. Smelt glass or try the merchant.',ending='Two lights appear in the loft. A small voice cries out, strong and clear.'},
	'garden': {title='Under the old roots',gold=24,xp=60,needs=[[B.SAPLING,3],[B.DIRT,12]],
		story='Grandfather planted a tree for every child born here. Three children this spring, and the flood stripped the good soil. — Elin',
		clue='Break leaf blocks for saplings. Dig soil away from the road.',ending='Three names are inked on the back of the notice. Three more than last winter.'},
	'kiln': {title='The potter’s mark',gold=30,xp=70,needs=[[B.STONE,10],[B.SAND,8]],
		story='My apprentice cracked the kiln firing a wedding bowl. Find who stamped the iron hoop; we need the measurements before the banns are read. — Bram',
		clue='The hoop is sound. Bring stone for the firebox and river sand to bed it. Leave both with the board keeper.',ending='Two thumbprints sit side by side in the new bowl.'},
	'winter': {title='A roof for the watch',gold=40,xp=85,needs=[[B.PLANKS,20],[B.GLASS,2]],
		story='The watch sleep in their boots. Not for fear of raiders; the rain freezes on the floor. Can you patch the roof and windows? — Tilda',
		clue='Saw logs for boards. Smelt sand or buy glass at the market.',ending='A row of muddy boots hangs drying by the hearth.'},
	'pilgrims': {title='Pilgrims in the mist',gold=32,xp=70,needs=[[116,6],[B.LOG,3]],
		story='Three forks on the pilgrim road and no one agrees which leads home. We need a double light at each turning. — Brother Ash',
		clue='Bring six torches and three uncut logs for signposts.',ending='A weary pilgrim leaves a ribbon on the last post. Someone found the way.'}
}
var BOOK:Dictionary=CLASSIC.merged(Charters.catalog())
var greeted := ''
var next_hail := 0.0
var recovered := false
const COURT='writ/court'
var gate:Dictionary

# A direction, not a quest or a discovery. Resolve only the starter plan,
# never load a region, create a pin, or replace an accepted royal order.
func court_marker(live) -> Dictionary:
	if paid(live,'royal/assize'): return {}
	for chapter in ROYAL:
		if active(live).has('royal/'+chapter): return {}
	if gate.is_empty():
		var site:Dictionary=live.Sites.plan(live.gen,0,0)
		if not site.get('prototype',false): return {}
		var c:Vector3i=site.center
		gate={id=COURT,kind='writ',pos=Vector2(c.x+11.5,c.z+4.5),height=c.y+1,label='Castle gate · Royal audience'}
	# Once through RoyalKeep's north wall, follow the King, not the exit.
	var p:Vector3=live.world.player.position
	var offset:=Vector2(p.x,p.z)-Vector2(gate.pos)
	if Rect2(-7.5,.5,31,32).has_point(offset):
		var king:Dictionary=live.actors.get('(0, 0)/court/king',{})
		if is_instance_valid(king.get('node')):
			var at:Vector3=king.node.position
			return {id=COURT,kind='writ',pos=Vector2(at.x,at.z),height=floori(at.y),label='King · Royal audience'}
	return gate

# Smaller castles use an open court rather than the starter hall. Use their
# existing approach and ground, never build a throne over a player's edits.
func courtyard(live,key:String,base:Vector3) -> void:
	for post in [['king',11,10],['knight',9,6]]:
		var id:String='court/'+post[0]
		if live.actors.has(key+id): continue
		var offset:=Vector3(post[1],0,post[2])
		var at:=Vector3i((base+offset).floor())
		if not Blocks.is_solid(live.world.get_block_world(at.x,at.y-1,at.z)): continue
		if not live.clear_body(base+offset,.3): continue
		live.Life.recruit(live,key,base,id,'villager' if post[0]=='king' else 'knight',post[0].capitalize(),[offset],-1 if post[0]=='king' else 6)

func week(day:int) -> int:
	return floori(maxi(0,day-1)/7.0)

func local_kind(seed_value:int,cell:Vector2i,day:int) -> String:
	# Neighbouring towns are out of phase. Traverse a whole deck before repeating.
	# Keep the original six-way starting phase when extending the calendar.
	return LOCAL[posmod(str(seed_value).hash()%6+cell.x+2*cell.y+week(day),LOCAL.size())]

func active(live) -> Dictionary:
	if not live.state.get('writs') is Dictionary: live.state.writs={}
	return live.state.writs

func valid(q) -> bool:
	if not q is Dictionary or not BOOK.has(q.get('kind')) or not q.get('town') is String: return false
	if not q.get('id') is String or not (q.get('stage') is float or q.get('stage') is int): return false
	if not is_finite(q.stage) or q.stage<0 or q.stage!=floorf(q.stage): return false
	if BOOK[q.kind].has('channel'):
		if not Charters.valid(q,BOOK[q.kind]): return false
	elif q.has('channel') or q.id.begins_with('job/'): return false
	# A royal reward has one canonical receipt across all towns and weeks.
	if q.kind in ROYAL and q.id!='royal/'+q.kind: return false
	if q.has('verdict') and (q.kind!='assize' or q.stage!=2 or not VERDICTS.has(q.verdict)): return false
	if q.kind=='beacons' and q.stage>1: return false
	if q.kind=='bowl' and not Bowl.valid(q): return false
	if q.has('contact') and (not q.contact is String or not q.get('person') is String): return false
	for key in ['origin','target']:
		if not q.get(key) is Array or q[key].size()!=3: return false
		for n in q[key]:
			if not (n is int or n is float) or not is_finite(n): return false
	return field.valid(q,BOOK[q.kind].get('field',''))

func coords(p:Vector3) -> Array: return [p.x,p.y,p.z]
func point(a:Array) -> Vector3: return Vector3(a[0],a[1],a[2])
func where(p:Vector3) -> String: return 'X %d   Y %d   Z %d'%[floori(p.x),floori(p.y),floori(p.z)]

func boards(live,town:String) -> Array:
	var home = live.homes.get(town,live.hamlets.get(town))
	return home.notices if is_instance_valid(home) else []

func nearby(live,p:Vector3) -> Dictionary:
	for town in live.homes.keys()+live.hamlets.keys():
		for node in boards(live,town):
			var at:Vector3=node.global_position
			if p.distance_to(at)>2.85 or not node.is_visible_in_tree(): continue
			var normal:Vector3=node.global_basis.z
			if normal.dot(p-at)<.05: continue
			# Stop before the board's own box collider.
			if live.unobstructed(p+Vector3.UP*1.45,at+normal*.32+Vector3.UP*1.25):
				return {town=town,node=node,royal=false}
	return {}

func in_reach(live,source:Dictionary) -> bool:
	if source.is_empty() or live.world.player_held_by_stream or not live.world._inv_loaded: return false
	if live.alarms.get(source.town,0)>live.clock or not is_instance_valid(source.node): return false
	if source.has('channel'): return not source.royal and Issuers.in_reach(live,source)
	var p:Vector3=live.world.player.global_position-Vector3.UP*.85
	if not source.royal:
		var board:=nearby(live,p)
		return board.get('town')==source.town and board.get('node')==source.node
	var a:Dictionary=live.actors.get(source.key,{})
	return a.get('node')==source.node and a.title=='King' and a.node.is_visible_in_tree() and not a.sleeping and p.distance_to(a.node.position)<3.3 and live.unobstructed(p+Vector3.UP*.55,a.node.position+Vector3.UP*1.35)

func hail(live,p:Vector3) -> void:
	if live.clock<next_hail: return
	next_hail=live.clock+.35
	if not live.speech.can_hail(live): return
	for a in live.actors.values():
		# The home gate's patrolling knight has the court title Guard.
		if a.kind!='knight' or a.get('title') not in ['Knight','Guard'] or not a.node.visible or a.node.position.distance_to(p)>6: continue
		if live.alarms.get(a.village,0)>live.clock or not live.unobstructed(p+Vector3.UP*1.45,a.node.position+Vector3.UP*1.4): continue
		if greeted==a.village: return
		for king in live.actors.values():
			if king.get('title')=='King' and king.village==a.village:
				# Loading at the dais is not arriving at the gate.
				if king.node.position.distance_to(p)<4: return
				# JSON restores the day as float; typed array equality rejects 1.0 vs 1.
				var visit=live.state.get('gate_visit')
				if visit is Array and visit.size()==2 and visit[0]==a.village and visit[1]==live.world._day: return
				var welcome:=preload('res://scripts/writ_voices.gd').gate(live,a.village,king.home.y>a.square.y)
				live.speech.interrupt(live)
				live.say('Knight: %s\nKing  X %d  Z %d'%[welcome,floori(king.home.x),floori(king.home.z)])
				live.state.gate_visit=[a.village,live.world._day]
				live.until=live.clock+5.0
				live.speech.deliver(live,a,'gate','Knight',welcome)
				a.talk_after=live.until
				live.mana_dirty=true
				greeted=a.village
				next_hail=live.clock+90.0
				return
	greeted=''

func paid(live,id:String) -> bool:
	return live.world._inventory.rewards.has('writ/'+id) or (live.state.get('writ_done') is Dictionary and live.state.writ_done.has(id))

# If an old site is blocked or a player carries a posting around the whole
# deck, pick a supply appeal outside the adjacent weeks. Never move a paid
# receipt or a job already on the books to a different week.
func substitute(live,id:String,kind:String,town:String,at:Vector3) -> Dictionary:
	var index:=LOCAL.find(kind)
	# Keep the same parity as the scheduled slot in this even-length deck.
	# Even two consecutive blocked sites cannot repeat a notice. A packed
	# journal can still take another week's supply order under a fresh ID.
	var held:=[]
	for job in active(live).values():
		if valid(job) and job.town==town: held.append(job.kind)
	var spares:=['glass','winter'] if index%2 else ['garden','pilgrims','ferry']
	for allow_repeat in [false,true]:
		for i in spares.size():
			var pick:String=spares[(i+index)%spares.size()]
			if pick==kind or (not allow_repeat and pick in held): continue
			var spare:Dictionary={id=id,kind=pick,town=town,origin=coords(at),target=coords(at),stage=0}
			Letters.address(live,spare)
			return spare
	return {}

func offers(live,source:Dictionary,tier:int=-1) -> Array:
	if source.is_empty() or not is_instance_valid(source.get('node')) or tier < -1 or tier>3: return []
	if source.has('channel') and not in_reach(live,source): return []
	# An active job keeps its issuer reachable, not a new deck on a quiet week.
	if source.get('channel')=='resident' and not Issuers.has_posting(live,source.key): return []
	var out:=[]
	if not source.has('channel'):
		var classic:=offer(live,source)
		if not classic.is_empty() and (tier==-1 or source.royal): out.append(classic)
	if not source.royal: out.append_array(Charters.postings(live,source,tier))
	return out

func offer(live,source:Dictionary) -> Dictionary:
	if source.has('channel'): return {}
	var town:String=source.town
	var at:Vector3=source.node.global_position
	var kind:String
	var id:String
	var target:=at
	if source.royal:
		for chapter in ROYAL:
			if not paid(live,'royal/'+chapter):
				kind=chapter
				break
		if kind=='': return {}
		id='royal/'+kind
		at=live.actors[source.key].home
		if kind=='beacons':
			var posts:=boards(live,town)
			if posts.is_empty(): return {}
			target=posts[0].global_position
	else:
		var day:int=live.world._day
		id='local/'+town+str(week(day))
		var cell:=Vector2i(floori(at.x/256),floori(at.z/256))
		kind=local_kind(live.world._cfg_seed,cell,day)
	if active(live).has(id) or paid(live,id): return {}
	if not source.royal:
		for job in active(live).values():
			if valid(job) and job.town==town and job.kind==kind: return substitute(live,id,kind,town,at)
	var q:Dictionary={id=id,kind=kind,town=town,origin=coords(at),target=coords(target),stage=0}
	if not source.royal: Letters.address(live,q)
	if kind=='bowl' and not Bowl.prepare(live,q): return substitute(live,id,kind,town,at)
	if BOOK[kind].has('field') and not field.prepare(live,q,BOOK[kind].field):
		return {} if source.royal else substitute(live,id,kind,town,at)
	if kind=='kiln':
		var contact:='blacksmith'
		if live.hamlets.has(town): contact='miller'
		elif live.cities.has(town): contact='city/smith0'
		elif live.homes[town].modern: contact='court/smith'
		q.contact=town+contact
		q.person={'miller':'Miller','court/smith':'castle Smith','city/smith0':'Smith'}.get(contact,'Blacksmith')
		if not live.actors.has(q.contact): return substitute(live,id,kind,town,at)
		q.target=coords(live.actors[q.contact].home)
	return q

func awaiting_seal(q:Dictionary) -> bool: return q.kind=='beacons' and q.stage==0

func needs_contact(q:Dictionary) -> bool: return q.has('contact') and q.stage<(2 if q.kind=='bowl' else 1)

func consult(live,a:Dictionary,use:bool,bind:String) -> String:
	for q in active(live).values():
		if not valid(q) or not needs_contact(q) or q.contact!=a.key: continue
		if q.kind=='bowl':
			var prompt:String=bind+'   Ask '+q.person+' about the wedding'
			if use: Bowl.step(live,q,Bowl.testimony(q,q.stage))
			return prompt
		if use:
			q.stage=1
			if not live.try_save():
				q.stage=0
				live.say('Could not save the mark. Ask again.')
			else:
				live.Audio.emit(live.field,'ui.select',Vector3.INF,.5)
				live.say(q.person.capitalize()+': The hoop fits. For the kiln, take 10 stone and 8 sand to the board.')
				live.until=live.clock+5
		return bind+'   Ask '+q.person+' about the firing mark'
	return ''

func ward_request(q:Dictionary) -> bool:
	return q.get('channel')=='resident' and q.get('issuer_key','').begins_with(q.town+'ward/')

func destination(q:Dictionary,live) -> Vector3:
	if q.get('field')=='hollow' and field.pending(q): return field.hollows.destination(live,q)
	if q.get('field')=='vault' and field.pending(q): return field.Vault.destination(live,q)
	if q.get('field') in ['lost','kin'] and field.pending(q): return field.Family.destination(live,q)
	if field.pending(q): return point(q.target)
	if needs_contact(q):
		var actor:Dictionary=live.actors.get(q.contact,{})
		return actor.node.position if not actor.is_empty() else point(q.target)
	if q.get('issuer_key','')!='':
		var giver=live.actors.get(q.issuer_key,{}).get('node')
		if is_instance_valid(giver) and giver.is_visible_in_tree(): return giver.global_position
		if ward_request(q):
			for post in boards(live,q.town):
				if is_instance_valid(post) and post.is_visible_in_tree(): return post.global_position
	return point(q.target if awaiting_seal(q) else q.origin)

func objective(q:Dictionary,live) -> String:
	if field.pending(q): return field.objective(q,live)
	if ward_request(q): return 'Turn in to '+q.issuer+' or the local board'
	if q.has('issuer'): return 'Return to '+q.issuer if q.has('field') else 'Deliver to '+q.issuer
	if awaiting_seal(q): return '1 / 2    Read this castle town’s notice board'
	if q.kind=='bowl':
		if q.stage<2: return '%d / 3    Ask the %s about the wedding'%[q.stage+1,q.person]
		if q.stage==2: return '3 / 3    Choose the wedding bowl at the board'
		return 'Turn in at the notice board'
	if needs_contact(q): return '1 / 2    Ask the '+q.person+' about the firing mark'
	if q.kind=='assize': return 'Advise the King, then Turn in to seal the verdict'
	return ('2 / 2    ' if q.kind=='beacons' or q.has('contact') else '')+'Deliver to '+('the King' if q.kind in ROYAL else 'this town’s board')

func markers(live,result:Array) -> void:
	if live.state.get('wayfinder',{}).get('track')==COURT:
		var court:=court_marker(live)
		if not court.is_empty(): result.append(court)
	field.hollows.markers(live,result)
	for q in active(live).values():
		if not valid(q): continue
		var p:=destination(q,live)
		# Narrow compasses ellipsize after a few letters. Lead with the destination.
		var place:='King' if q.kind in ROYAL and not awaiting_seal(q) else 'Board'
		if q.get('issuer_key','')!='': place=q.issuer
		if ward_request(q): place+=' / Board'
		if needs_contact(q): place=q.person.get_slice(' ',q.person.count(' '))
		if field.pending(q): place=field.label(q,live)
		result.append({id='writ/'+q.id,kind='writ',pos=Vector2(p.x,p.z),height=floori(p.y),label=place+' · '+BOOK[q.kind].title})

func read_post(live,source:Dictionary) -> String:
	if source.has('channel') or source.get('royal',false): return ''
	if not in_reach(live,source): return 'Come closer to the board.'
	var q:Dictionary=active(live).get('royal/beacons',{})
	if q.is_empty() or not awaiting_seal(q) or q.town!=source.town: return ''
	q.stage=1
	if not live.try_save():
		q.stage=0
		return 'Could not record the dispatch. Try again.'
	live.Audio.emit(live.field,'ui.select',Vector3.INF,.5)
	return 'Dispatch: black arrow found. Bring 12 planks and 4 torches to the King.'

func accept(live,source:Dictionary,q:Dictionary) -> String:
	if not in_reach(live,source) or not valid(q): return 'This offer is no longer available.'
	if q.has('channel'):
		if q not in offers(live,source,q.tier): return 'This offer is no longer available.'
	elif offer(live,source)!=q: return 'This offer is no longer available.'
	active(live)[q.id]=q.duplicate(true)
	if not live.try_save():
		active(live).erase(q.id)
		return 'Could not save. No oath taken.'
	# An accepted site can already be in range when the menu closes.
	if q.has('field'): field.next_scan=0
	if q.get('channel')=='guild': Sound.play(live,'guild')
	live.Audio.emit(live.field,'ui.select',Vector3.INF,.5)
	if not live.wayfinder.track(live,'writ/'+q.id): return 'Accepted. Tracking not saved; retry in Journal.'
	return 'Accepted   •   Now tracking on compass and map.'

func matches(source:Dictionary,q:Dictionary) -> bool:
	if source.is_empty() or source.royal!=(q.kind in ROYAL) or source.town!=q.town: return false
	# Older ward requests survive the loss of the tenant's home. Only the
	# original town's notice board may stand in; keep the original receipt.
	if not source.has('channel') and ward_request(q): return true
	if source.get('channel','board')!=q.get('channel','board'): return false
	return not source.has('channel') or source.get('key')==q.get('issuer_key')

func judge(live,source:Dictionary,q:Dictionary,choice:String) -> String:
	if not is_same(active(live).get(q.id),q) or paid(live,q.id) or not valid(q) or q.kind!='assize' or q.stage!=2 or not VERDICTS.has(choice): return 'Not ready for judgment.'
	if not matches(source,q) or not in_reach(live,source): return 'Return to the King.'
	var old:String=q.get('verdict','')
	q.verdict=choice
	if not live.try_save():
		if old=='': q.erase('verdict')
		else: q.verdict=old
		return 'Could not record your advice. Try again.'
	live.Audio.emit(live.field,'ui.select',Vector3.INF,.5)
	return 'Proposed: '+choice+'. Turn in to seal this verdict.'

func abandon(live,q:Dictionary) -> String:
	var jobs:=active(live)
	if not is_same(jobs.get(q.id),q) or paid(live,q.id) or not (field.pending(q) or needs_contact(q)): return 'Cannot withdraw this writ.'
	jobs.erase(q.id)
	if not live.try_save():
		jobs[q.id]=q
		return 'Could not save. Your writ is still active.'
	field.clear(live,q.id)
	live.wayfinder.tracked(live)
	return 'Writ withdrawn. No payment made.'

# If power failed after the inventory payment, only the XP side remains.
func settle(live,id:String) -> bool:
	if not live.state.get('writ_done') is Dictionary: live.state.writ_done={}
	if live.state.writ_done.has(id): return true
	var job:Dictionary=active(live)[id]
	if job.kind=='assize' and job.has('verdict'): live.state.verdict=job.verdict
	Letters.archive(live,job)
	live.state.writ_done[id]=job.kind
	active(live).erase(id)
	live.apply_earned_xp(BOOK[job.kind].xp)
	if live.try_save(): return true
	live.mana_dirty=true
	return false

func resume(live) -> void:
	if recovered or not live.world._inv_loaded: return
	recovered=true
	for id in active(live).keys():
		var q=active(live)[id]
		if not valid(q) or q.id!=id: active(live).erase(id)
		elif live.world._inventory.rewards.has('writ/'+id): settle(live,id)

func deliver(live,source:Dictionary,q:Dictionary) -> String:
	if not live.world._inv_loaded or live.world.player_held_by_stream: return 'Still loading. Nothing taken.'
	if not matches(source,q) or not in_reach(live,source): return 'Return to the issuer to deliver.'
	if not is_same(active(live).get(q.id),q) or paid(live,q.id): return 'Already settled.'
	if not valid(q): return 'Invalid writ. Nothing taken.'
	if awaiting_seal(q): return 'Find the dispatch first.'
	if q.kind=='bowl' and q.stage!=3: return 'Identify the bowl first.'
	if needs_contact(q): return 'Ask about the firing mark first.'
	if field.pending(q): return 'Finish the fieldwork first.'
	if q.kind=='assize' and not q.has('verdict'): return 'Choose a verdict first.'
	var inv:PlayerInventory=live.world._inventory
	if inv.is_creative(): return 'Switch to Survival to deliver.'
	var entry:Dictionary=BOOK[q.kind]
	for need in entry.needs:
		if not inv.has(need[0],need[1]): return 'Still needed: '+Items.item_name(need[0])+'. Nothing taken.'
	var before:=inv.snapshot_slots()
	for need in entry.needs: inv.remove(need[0],need[1])
	if entry.has('item') and inv.add(entry.item)!=1:
		inv.restore_slots(before)
		return 'Make room for the reward. Nothing taken.'
	inv.gold+=entry.gold
	inv.rewards['writ/'+q.id]=true
	inv.mark_dirty()
	if not live.world._save_player():
		inv.rewards.erase('writ/'+q.id)
		inv.gold-=entry.gold
		inv.restore_slots(before)
		return 'Payment could not be saved. Nothing taken.'
	inv.take_dirty()
	var saved:=settle(live,q.id)
	live.Coin.jingle(live)
	if q.has('channel'): Sound.play(live,'complete')
	return ('Received %d gold   •   %d XP'%[entry.gold,entry.xp]) if saved else 'Paid. XP save pending; retry on reload.'
