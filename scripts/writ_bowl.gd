extends RefCounted
## The potter needs a deduction, not three more ingredients. Each witness rules
## out one rim. Keep only their posts and a stable permutation in the save.
const RIMS=['Rose','Reed','Star']
const PATTERNS=[['Rose','Reed','Star'],['Rose','Star','Reed'],['Reed','Rose','Star'],['Reed','Star','Rose'],['Star','Rose','Reed'],['Star','Reed','Rose']]
const TALES={
	Rose='Rose was for the widow. I saw it by her loom.',
	Reed='Reed went to Osric. He eats his broth on the ferry.',
	Star='Star is in the loft. The little one likes to count the points.'
}

static func prepare(live,q:Dictionary) -> bool:
	var posts:= ['bard','blacksmith']
	if live.hamlets.has(q.town): posts=['grower','miller']
	elif live.cities.has(q.town): posts=['city/bard0','city/smith0']
	elif live.homes[q.town].modern: posts=['court/bard','court/smith']
	q.witnesses=[]
	for post in posts:
		var id:String=q.town+post
		if not live.actors.has(id): return false
		var a:Dictionary=live.actors[id]
		q.witnesses.append([id,a.get('title',a.kind.capitalize())])
	q.pattern=posmod(hash([live.gen._seed,q.id]),PATTERNS.size())
	q.contact=q.witnesses[0][0]
	q.person=q.witnesses[0][1]
	q.target=live.writs.coords(live.actors[q.contact].home)
	return true

static func valid(q:Dictionary) -> bool:
	if not q.get('witnesses') is Array or q.witnesses.size()!=2 or q.stage>3: return false
	if not (q.get('pattern') is int or q.get('pattern') is float): return false
	if q.pattern<0 or q.pattern>=PATTERNS.size() or not is_finite(q.pattern) or floorf(q.pattern)!=q.pattern: return false
	for pair in q.witnesses:
		if not pair is Array or pair.size()!=2 or not pair[0] is String or not pair[1] is String or not pair[0].begins_with(q.town): return false
	return q.witnesses[mini(q.stage,1)]==[q.get('contact'),q.get('person')]

static func testimony(q:Dictionary,i:int) -> String:
	return q.witnesses[i][1]+': '+TALES[PATTERNS[int(q.pattern)][i]]

static func clue(q:Dictionary) -> String:
	if q.stage==0: return 'Three bowls, one wedding. Two neighbours remember the others. Ask by daylight, while they’re awake.'
	if q.stage==1: return testimony(q,0)+' Ask the '+q.person+' about the second bowl.'
	if q.stage==2: return testimony(q,0)+'\n'+testimony(q,1)
	return 'Bram has wrapped the '+PATTERNS[int(q.pattern)][2]+' bowl in wedding linen. Collect your thanks at the board.'

static func step(live,q:Dictionary,words:String) -> void:
	var old:=q.duplicate(true)
	q.stage+=1
	if q.stage==1:
		q.contact=q.witnesses[1][0]
		q.person=q.witnesses[1][1]
		q.target=live.writs.coords(live.actors[q.contact].home) if live.actors.has(q.contact) else q.origin.duplicate()
	else: q.target=q.origin.duplicate()
	if not live.try_save():
		q.assign(old)
		live.say('Could not save. Ask again.')
		return
	live.Audio.emit(live.field,'ui.select',Vector3.INF,.5)
	live.say(words)
	live.until=live.clock+5

static func choose(live,source:Dictionary,q:Dictionary,design:String) -> String:
	var service=live.writs
	if not is_same(service.active(live).get(q.id),q) or q.kind!='bowl' or q.stage!=2 or not service.valid(q): return 'Hear both witnesses first.'
	if not service.matches(source,q) or not service.in_reach(live,source): return 'Return to the notice board.'
	if PATTERNS[int(q.pattern)][2]!=design: return 'That one has another home. Read both statements.'
	step(live,q,'Bram: Just in time!')
	return 'Bram: Just in time! Turn in for payment.' if q.stage==3 else 'Could not save. Choose again.'
