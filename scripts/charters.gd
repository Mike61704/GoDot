extends RefCounted
## Two independent decks per board tier: the second posting never crowds out
## the first. Jobs and terrain use separate random streams. No rolling on load.
const B=Blocks.Id
const DECKS=[
	['sluice','school','tins'], ['orchard','firstpost','landmark'],
	['redline','reeds','fog'], ['title','coins','letters'],
	['counter','lock','decoy'], ['thaw','moths','lure'],
	['names','escort','coronation'], ['ferrule','pardon','armor']
]
const PEOPLE=[['dry','bunk','fireside'],['seal','keys','photograph'],['watchfire','dream']]
const STOCK={
	smith=['hoes','buckles','grates','clock'],
	apothecary=['jars','cinders','dose','venom'],
	grocer=['windfall','baskets','loaves','larder'],
	innkeeper=['breakfast','orchardpie','cheeseboard','banquet'],
	merchant=['crates','nightcart','hides','links'],
	stable=['rails','mangers','halter','shoes'],
	mage=['scry','lamps','ink','quill']
}
const BOOK={
	hoes={tier=0,title='Bent handles',needs=[[100,10]],gold=25,xp=51,story='Not a straight hoe left in the parish. I have blades enough. I need handles.',ending='The apprentice is out in the yard testing every last one.'},
	buckles={tier=0,title='The cold forge',needs=[[300,4]],gold=42,xp=82,story='The fire died with a wedding order on the anvil. Bring coal and I can finish the buckles.',ending='Two buckles from one bar. Nearly as good as rings.'},
	grates={tier=1,title='Iron for the drains',needs=[[302,5]],gold=126,xp=172,story='A horse went through the market drain. The council finally wants grates. Have you spare iron?',ending='Even the smallest hoof will be safe. I measured the pony twice.'},
	clock={tier=1,title='The bell works',needs=[[302,3],[300,6]],gold=118,xp=157,story='The tower clock strikes thirteen. They like it in the tavern. Nobody else does. I need metal and fuel.',ending='Listen. Twelve sharp. Now hear the groan from the tavern.'},
	jars={tier=0,title='Clear jars',needs=[[B.GLASS,5]],gold=49,xp=85,story='Blue jars hide the colour of the physic. Bring clear glass before someone gets a surprise.',ending='One jar was ink. You’ve saved a man a very blue smile.'},
	cinders={tier=0,title='The filter bed',needs=[[B.SAND,8],[301,2]],gold=42,xp=73,story='The well tastes of pennies. I need sand and charcoal to filter a sample.',ending='Nothing wrong with the well. The children use it for wishes.'},
	dose={tier=1,title='Restock the red shelf',needs=[[577,2]],gold=140,xp=169,story='Both patrols came back hurt. I sent the last draught out this morning. Can you replace two?',ending='I’ve put your bottles in the watch kits. Better there than here.'},
	venom={tier=1,title='The beekeeper’s kit',needs=[[579,2]],gold=147,xp=175,story='A nest turned up under the hives. I want antidotes ready before anyone lifts the lids.',ending='Both jars are in the cart. The beekeeper’s going back at dawn.'},
	windfall={tier=0,title='Bobbing day',needs=[[350,4]],gold=40,xp=71,story='The fair starts at noon. I have a tub full of water and nothing to float in it.',ending='One little lad carried the tub home to practise.'},
	baskets={tier=0,title='The purple batch',needs=[[357,5]],gold=44,xp=80,story='Someone ate the berries for market day. The boy swears the purple on his chin is paint.',ending='Caught him again. This time he paid.'},
	loaves={tier=1,title='Bread on account',needs=[[351,6]],gold=116,xp=146,story='Ferry folk pay at the end of the month. My baker can’t wait. Bring bread and I’ll cover it.',ending='The ferryman sent a whole barrel of fish. We’re even.'},
	larder={tier=1,title='The last fruit cart',needs=[[350,5],[357,6]],gold=120,xp=157,story='Our cart shed a wheel. Replace the fruit for preserving and I can still make the winter market.',ending='Every shelf is red. I put a pot aside for the wheelwright.'},
	breakfast={tier=0,title='Breakfast for two',needs=[[351,2],[350,2]],gold=42,xp=68,story='The couple upstairs missed supper. Help me leave breakfast outside their door.',ending='The tray came back with an invitation to their wedding.'},
	orchardpie={tier=0,title='The cider press',needs=[[350,5]],gold=50,xp=82,story='I promised the first pressing to the old folk. I’m five apples short.',ending='They insist on testing next year’s batch as well.'},
	cheeseboard={tier=1,title='A travelling lunch',needs=[[557,1],[351,3]],gold=119,xp=162,story='The players leave at sunrise. Pack them bread and cheese; they paid with a song.',ending='They’re singing it again as they go down the hill.'},
	banquet={tier=1,title='The peace table',needs=[[353,3],[351,3]],gold=128,xp=164,story='Two feuding families have booked one table. Hot beef and bread might keep their mouths busy.',ending='They agreed on one thing. More gravy.'},
	crates={tier=0,title='Flat pack',needs=[[B.PLANKS,16]],gold=34,xp=63,story='My shipment of pots arrived without crates. I refuse to count the pieces. Bring timber.',ending='One whole pot left. I’m sending it back in a very fine crate.'},
	nightcart={tier=0,title='Night trading',needs=[[116,6]],gold=39,xp=70,story='I’m staying open for the night shift. I’d rather see the colour of their money.',ending='You were right about the light. Half of these coins are buttons.'},
	hides={tier=1,title='Wet book covers',needs=[[311,5]],gold=140,xp=165,story='Rain got into the book cart. Bring leather to bind what we can save.',ending='The only book still dry was a guide to fishing.'},
	links={tier=1,title='A proper padlock',needs=[[302,4],[B.PLANKS,12]],gold=132,xp=151,story='Three locks cut this month. I’m rebuilding the strongbox around the lock this time.',ending='The lock holds. Now to bolt the box to the floor.'},
	rails={tier=0,title='A loose rail',needs=[[B.LOG,6]],gold=36,xp=66,story='My youngest colt thinks he’s a deer. I need a taller fence.',ending='He’s taken to watching the gate instead.'},
	mangers={tier=0,title='Separate troughs',needs=[[B.PLANKS,12],[350,2]],gold=46,xp=79,story='Two mares refuse to share a manger. Bring boards and a peace offering for each.',ending='Now they eat side by side, from the same trough.'},
	halter={tier=1,title='Courier tack',needs=[[311,4],[302,2]],gold=140,xp=183,story='The relay horses are here. The tack is not. I can stitch if you can supply.',ending='The first courier has already changed horses.'},
	shoes={tier=1,title='Shoes for the pass',needs=[[302,5],[300,3]],gold=149,xp=182,story='Ice on the pass. We’ll shoe every pack horse with studs if you bring iron and coal.',ending='Four sure feet on a bad road. That’s a good trade.'},
	scry={tier=0,title='Practice mirrors',needs=[[B.GLASS,4]],gold=40,xp=80,story='My novices have discovered how to see around corners. Their mirrors haven’t survived the lesson.',ending='One of them can now see the back of his own head.'},
	lamps={tier=0,title='Reading lights',needs=[[116,4],[B.SAND,5]],gold=46,xp=76,story='The new lamps hover beautifully. Unfortunately they also drip. Bring sand and fresh torches.',ending='The librarian has stopped shouting.'},
	ink={tier=1,title='Smoke ink',needs=[[301,8],[B.GLASS,3]],gold=118,xp=160,story='A second edition of the primer! I need soot for the ink and glass for the wells.',ending='The errata have a whole volume of their own.'},
	quill={tier=1,title='An honest nib',needs=[[303,1],[302,3]],gold=146,xp=174,story='The examiner’s quill writes only compliments. Bring metal for a more honest one.',ending='It marked my handwriting first. Fair enough.'},
	sluice={title='The eel gate',tier=0,gold=34,xp=65,needs=[[B.PLANKS,10],[B.STONE,6]],
		story='My boy pulled the sluice free to save a drowning dog. Now half the river is in our kitchen. — Ro, lock keeper',
		clue='Cut planks for the gate and bring stone to weigh down its foot.',ending='Ro fixes the gate. The dog takes up a permanent watch on the dry side.'},
	school={title='Room for a left hand',tier=0,gold=29,xp=65,needs=[[B.LOG,3],[B.PLANKS,6]],
		story='Two of my pupils spend every lesson fighting over elbow room. I’ve finally worked out why. A separate desk, please. — Sal',
		clue='Keep three logs for legs and saw the rest into boards.',ending='The two children move their new desks together. This time the ink stays in the pot.'},
	tins={title='A window for the deaf',tier=0,gold=42,xp=75,needs=[[B.GLASS,3],[116,2]],
		story='I cannot hear the oven bell from the yard. With a lit window I could see my brother wave the pans. — Linn',
		clue='Bring panes and two torches to the board.',ending='No smoke today. Linn is in the yard, teaching her brother the sign for bread.'},
	orchard={title='Graft of the last pear',tier=0,field='vigil',gold=50,xp=90,needs=[],
		story='We lost our oldest tree to lightning. Plant a young one at the stakes and light the path so I can take a graft there. — Tal',
		clue='Tell the keeper where the young tree stands.',ending='Three villages send cuttings. Next spring that tree will have three kinds of blossom.'},
	firstpost={title='A light for the rookery',tier=0,field='wake',gold=50,xp=90,needs=[],
		story='The bird keeper has a hatchling in each hand and no way to wave us off. Send the all-clear from the lamps. — Nel',
		clue='Three lights mean both birds made it. Report at the board.',ending='Two small black feathers are pinned to the notice. Beneath them: “Both noisy.”'},
	landmark={title='The old parish line',tier=0,field='cache',gold=52,xp=98,needs=[],
		story='They moved the boundary stones in the night. Our old survey lies buried beyond the red flag. Find it before the hearing. — May',
		clue='The keeper needs the seal intact. Bring back the coffer.',ending='The survey gives the village its pasture back. It also puts the judge’s privy in the next county.'},
	redline={title='Quarantine at dawn',tier=1,field='wake',gold=102,xp=160,needs=[[350,4],[351,2]],
		story='The far bank has raised a red flag. Send the supply code, then leave provisions here. Nobody crosses today. — Fen',
		clue='Bring apples and bread to the keeper for the rope ferry.',ending='A note travels back in the empty basket. “No new cases in six days.”'},
	reeds={title='Where the choir stood',tier=1,field='vigil',gold=92,xp=158,needs=[[B.PLANKS,14]],
		story='Our chapel went downstream with the ice. Mark the spot with a tree and a light. We can make benches ourselves. — Ada',
		clue='Deliver the timber for the benches at the board.',ending='The choir sings in the open. A fisherman downriver writes to ask for the second verse.'},
	fog={title='Two crews in the fog',tier=1,field='wake',gold=110,xp=182,needs=[[116,8],[B.LOG,6]],
		story='Both ferries are making for the same narrow cut. Signal one to wait. We’ll need a second set of lamps. — Noll',
		clue='Leave torches and logs at the board for the second landing.',ending='A red lamp for one crew, a blue lamp for the other. Two captains each claim they were first.'},
	title={title='The tenant’s half',tier=1,field='cache',gold=98,xp=175,needs=[[302,2]],
		story='A torn lease is no use to us. The other half is in a buried box. Recover it, and bring iron for a better lock. — Kit’s clerk',
		clue='Bring iron ingots and the coffer to the keeper.',ending='The halves match. The rent was paid for a hundred years, not ten.'},
	coins={title='The tin soldier',tier=1,field='cache',gold=118,xp=180,needs=[[B.GLASS,5]],
		story='My daughter buried her toy with the company payroll. She wants it displayed with their medals. Look beyond the pennant. — Hal',
		clue='The coffer rattles. Bring glass for the display cabinet.',ending='The toy is set at the head of the column, one painted arm raised.'},
	letters={title='The unopened mail',tier=1,field='cache',gold=114,xp=165,needs=[[B.PLANKS,18],[116,4]],
		story='We buried the post when the riders came. Find the letters and help us reopen the night counter. — Alis',
		clue='Leave the mail, boards and lighting at the notice board.',ending='The first letter opened is a proposal. The answer goes out on the very same horse.'},
	counter={title='Debt of the dead',tier=2,field='sting',gold=188,xp=310,needs=[],
		story='Collectors are calling for debts in the names of the dead. Ysabel has made a false payment. Set it out and fight what comes.',
		clue='Bring the warrant back before the ink fades.',ending='There are no names on the warrant in daylight. Under a candle the whole graveyard signs.'},
	lock={title='A thief with no shadow',tier=2,field='sting',gold=192,xp=325,needs=[[302,3]],
		story='The collector walked through a locked gate. Bait it with the decoy and bring cold iron for the hinges. — The watch',
		clue='Deliver the iron and the stolen warrant.',ending='The new hinges creak a warning even when the gate is still.'},
	decoy={title='The empty coach',tier=2,field='sting',gold=184,xp=305,needs=[[116,6]],
		story='Every market night a coach rolls in without a driver. Trap the things that come for the fare. We will light the road behind you.',
		clue='Take the warrant and torches to the keeper.',ending='The wheels are silent. The stable boy finds a pair of very ordinary horses grazing outside.'},
	thaw={title='Fire beneath the ice',tier=2,field='signal',gold=197,xp=330,needs=[],
		story='Something is repeating our winter distress call from under the ice. Answer it from the ridge. Take a weapon.',
		clue='Report what answered at the board.',ending='A trapped crew saw your reply through the ice. All six walked ashore before the thaw.'},
	moths={title='The lamplighter’s swarm',tier=2,field='signal',gold=202,xp=340,needs=[[B.GLASS,6]],
		story='The things circling our lamps have learned to open doors. Draw them to the outer beacon. Bring panes for the broken lanterns.',
		clue='The lamps are safe. Deliver replacement glass.',ending='A moth lands on the keeper’s sleeve. She braces herself. It is only a moth.'},
	lure={title='A tune in the well',tier=2,field='signal',gold=208,xp=352,needs=[[B.STONE,16]],
		story='My well sings in my late husband’s voice. Play the answer from the hill and destroy the mimics. — Ise',
		clue='Take stone to the board to cap the well.',ending='Ise hums the tune on her way home. For the first time in months she gets the last note.'},
	names={title='Muster of the drowned',tier=3,field='signal',gold=395,xp=720,item=666,needs=[[303,2]],
		story='Call the drowned regiment to its last muster. Survive two waves and give us gold to strike their names. Their blade is yours.',
		clue='Deliver gold ingots for the roll of honour.',ending='Salt blooms along the blade. A hundred voices answer the roll and fall silent.'},
	escort={title='The ninth bell',tier=3,field='signal',gold=410,xp=755,item=666,needs=[[302,8]],
		story='Eight bells mark the curfew. A ninth calls the dead to our gate. Send the countercall. Expect two waves. — Captain Venn',
		clue='Bring iron to replace the bell’s tongue.',ending='Venn hangs the old clapper over his door. It never rings again.'},
	coronation={title='Crown of ash',tier=3,field='signal',gold=405,xp=740,item=666,needs=[[301,10]],
		story='A dead prince demands a beacon for his coronation. Light it and break both ranks of his guard. Bring charcoal for his pyre.',
		clue='Bring charcoal to the board. The guard cannot follow you now.',ending='At dawn the crown is a circle of warm nails. The sword alone survived the fire.'},
	ferrule={title='The black road',tier=3,field='sting',gold=409,xp=750,item=667,needs=[[302,6]],
		story='A ghost toll has closed the old road. Place the false tribute, stand against two waves and bring iron to bar the crossing.',
		clue='Return the warrant and six ingots.',ending='The road opens. On its first milepost someone has nailed a strip of black iron: paid in full.'},
	pardon={title='Ransom for a shadow',tier=3,field='sting',gold=425,xp=770,item=667,needs=[[303,3]],
		story='My shadow is held for ransom. Leave the bait at the flag. The first pair collect, the second kill witnesses. — The gaoler',
		clue='Return the warrant and gold for the gaoler’s bond.',ending='In the morning the gaoler casts two shadows. One waves and walks away.'},
	armor={title='The hollow company',tier=3,field='sting',gold=411,xp=760,item=667,needs=[[311,4]],
		story='Empty suits of armour are collecting pay. Bait their chest. There are two patrols. Bring leather for the straps of the one we keep.',
		clue='Take leather and the false warrant to the keeper.',ending='The armour is still warm. A folded discharge rests against its heart.'},
	dry={title='Dry feet',tier=0,gold=35,xp=70,needs=[[B.PLANKS,8]],story='Water rises through the floor by my mother’s bed. Could you spare some boards?',clue='Bring the planks back to me.',ending='She says the floor creaks. I think she likes hearing us come home.'},
	bunk={title='The third bunk',tier=0,gold=36,xp=68,needs=[[B.LOG,4],[B.PLANKS,4]],story='My brother is coming home. I gave his bed away last spring. Don’t tell him.',clue='Bring logs and planks for the bed.',ending='He knew. He was the one who asked me to give it away.'},
	fireside={title='Kitchen at the gate',tier=0,gold=32,xp=70,needs=[[116,3],[B.STONE,8]],story='We cook outside the gate for people who arrive after dark. I need a new hearth and a little light.',clue='Bring stone and torches back to me.',ending='Stay for a bowl. You’re the first person who’s helped without asking who we feed.'},
	seal={title='The wax seal',tier=1,field='cache',gold=93,xp=155,needs=[],story='My father’s last letter was hidden from the bailiff. Will you bring it back unopened?',clue='Bring me the sealed coffer.',ending='It’s a drawing of us fishing. Not a word. He knew how much I missed that day.'},
	keys={title='Keys under the hill',tier=1,field='cache',gold=89,xp=170,needs=[],story='The old keeper hid a box of keys on his last round. Find it and we can open the almshouse again.',clue='Bring the box back to me.',ending='There’s a tiny key for the dolls’ house too. Someone remembered every door.'},
	photograph={title='A face in charcoal',tier=1,field='cache',gold=91,xp=162,needs=[],story='Someone buried the only portrait of my sister. There’s a red flag where the artist used to sit.',clue='Please bring the coffer to me.',ending='She drew a moustache on herself. I’d forgotten that laugh.'},
	watchfire={title='The false shepherd',tier=2,field='signal',gold=180,xp=315,needs=[],story='A shepherd calls the flock away at dusk. We buried him last year. Signal the ridge and stop his riders.',clue='Tell me who answered.',ending='The sheep came down at sunrise. One had his bell tied to its neck.'},
	dream={title='Light through shutters',tier=2,field='signal',gold=199,xp=336,needs=[],story='Something spells my name in light on the ceiling. Answer the signal from the hill. Do it armed.',clue='Please tell me it’s over.',ending='Last night was dark and quiet. I slept till noon.'}
}
# Immutable definitions stay shared. Complete stock-order clues and tag each
# channel once, rather than rebuilding the book each time a page is drawn.
static func catalog() -> Dictionary:
	var book:=BOOK.duplicate(true)
	const Trials=preload('res://scripts/charter_trials.gd')
	for kind in Trials.BOOK:
		book[kind]=Trials.BOOK[kind].duplicate(true)
		book[kind].channel='guild'
		book[kind].tier=int(kind[5])
	for list in DECKS:
		for kind in list: book[kind].channel='board'
	for list in PEOPLE:
		for kind in list: book[kind].channel='resident'
	for role in STOCK:
		for kind in STOCK[role]:
			book[kind].channel='shop'
			book[kind].role=role
			book[kind].clue='Bring the listed stock to the same shopkeeper. Only the requested amounts will be taken.'
	return book

static func choose(deck:Array,salt:Array,cycle:int) -> String:
	if deck.size()<=2: return shuffle_deck(deck,salt)[cycle%deck.size()]
	var season:=floori(float(cycle)/deck.size())
	var cards:=shuffle_deck(deck,salt+[season])
	# Only swap the first two; the preceding season's final card never
	# changes. This avoids a recursive walk back through years of saves.
	if season>0 and cards[0]==shuffle_deck(deck,salt+[season-1]).back():
		var first=cards[0]
		cards[0]=cards[1]
		cards[1]=first
	return cards[cycle%cards.size()]

static func shuffle_deck(deck:Array,salt:Array) -> Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(salt)
	var cards:=deck.duplicate()
	for i in range(cards.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var tmp=cards[i]
		cards[i]=cards[j]
		cards[j]=tmp
	return cards

static func decks(source:Dictionary) -> Array:
	match source.get('channel','board'):
		'board': return DECKS
		'resident': return PEOPLE
		'shop':
			var stock:Array=STOCK.get(source.get('role'),STOCK.merchant)
			return [stock.slice(0,2),stock.slice(2)]
		'guild': return [['trial0a','trial0b'],['trial1a','trial1b'],['trial2a','trial2b'],['trial3a','trial3b']]
	return []

static func receipt(q:Dictionary) -> String:
	return 'job/%s%d/%s/%s/%s'%[q.town,int(q.cycle),q.channel,q.issuer_key,q.kind]

static func valid(q:Dictionary,entry:Dictionary) -> bool:
	if q.get('channel')!=entry.channel or q.get('tier')!=entry.tier: return false
	if not q.get('issuer_key') is String or not q.get('issuer') is String or q.issuer.is_empty(): return false
	if (q.channel=='board')!=q.issuer_key.is_empty(): return false
	if not (q.get('cycle') is int or q.get('cycle') is float): return false
	if not is_finite(q.cycle) or q.cycle<0 or q.cycle!=floorf(q.cycle): return false
	if q.id!=receipt(q) or q.has('contact') or q.has('thread'): return false
	return entry.has('field') or q.stage==0

static func postings(live,source:Dictionary,tier:int,first_only:=false) -> Array:
	var service=live.writs
	var channel:String=source.get('channel','board')
	var key:String=source.get('key','')
	var at:Vector3=source.node.global_position
	if channel=='guild':
		at=live.mage_hall.center(live)
	elif channel!='board' and live.actors.has(key):
		var actor:Dictionary=live.actors[key]
		at=live.ShopShift.station(live,actor) if live.ShopShift.keeper(actor) else actor.home
	var cycle:int=service.week(live.world._day)
	var jobs:Dictionary=service.active(live)
	var result:=[]
	var piles:=decks(source)
	for slot in piles.size():
		var kind:=choose(piles[slot],[live.world._cfg_seed,source.town,channel,key,slot],cycle)
		var entry:Dictionary=service.BOOK.get(kind,{})
		if entry.is_empty() or (tier!=-1 and entry.tier!=tier): continue
		var q:Dictionary={kind=kind,town=source.town,issuer=source.get('issuer','Notice board'),issuer_key=key,
			channel=channel,tier=entry.tier,cycle=cycle,origin=service.coords(at),target=service.coords(at),stage=0}
		q.id=receipt(q)
		if jobs.has(q.id) or service.paid(live,q.id): continue
		var held:=false
		for other in jobs.values():
			if other is Dictionary and other.get('kind')==kind and other.get('town')==q.town:
				held=true
				break
		if held: continue
		if entry.has('field') and not service.field.prepare(live,q,entry.field): continue
		result.append(q)
		if first_only: break
	return result
