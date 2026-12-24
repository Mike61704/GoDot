extends RefCounted
## Follow-ups remember the *issuer*, not just a global quest count. Freeze the
## version at acceptance so later events never change an old letter in place.
const AFTER={
	'bowl': {prior='kiln',story='Your kiln fired three good bowls. I lost the labels in the rain! Which is the wedding gift: Rose, Reed or Star? — Bram',
		ending='The pair press two thumbs to the marks you helped save. Bram’s apprentice is the groom. He kept that cracked first bowl too.'},
	'wake': {prior='pilgrims',story='The posts you paid for stand clear above the fog. Three pilgrims missed the last fork. Send our call from the twin lanterns. — Ash',
		ending='A second ribbon appears beside the first. “She followed your lights home,” writes Ash. “She’d like to tend them next winter.”'},
	'tithe': {prior='cache',story='The tollmen saw us pay our apprentices. They want a second cut. Take my box of painted lead to their flag and catch them. — Ysabel',
		ending='The warrant bears the name of the courier who saved the silver. He points to the date. “I was six.” The magistrate turns pale.'},
	'vigil': {prior='garden',story='Three trees stand where you brought us soil. A fourth child never came home. Plant a sapling and set a torch at my stakes. — Elin',
		ending='Four names now hang in Elin’s window. In spring, she says, the three will be tall enough to see the fourth from home.'},
	'winter/Service': {story='The new watchman brought a ladder and no timber. Vale writes a fine order but can’t mend a roof. Spare planks and glass? — Tilda',
		ending='Vale has blisters on both hands. Tilda has dry boots. For the first time in years, the watch invites him in to supper.'},
	'winter/Exile': {story='Two seals on every order since Vale left. A week to approve a patch! Send glass and planks before it rains again. — Tilda',
		ending='The roof is dry. Tilda pins up a rule beneath the two seals. “A leak may be stopped without asking both of us.”'}
}

static func district(seed_value:int,town:String) -> String:
	var roll:=hash([seed_value,town])
	return ['Ash','Elder','Oak','Mist','Dun','Moss','Hart','Grey','Raven','High','Rose','North'][roll%12]+['wick','ford','mere','holt','brook','wood','field','stead','bridge','bury','combe','fell'][(roll>>8)%12]

static func address(live,q:Dictionary) -> void:
	if q.kind=='winter' and live.state.get('verdict') in ['Service','Exile']:
		q.thread='winter/'+live.state.verdict
		return
	var done=live.state.get('writ_done')
	if not done is Dictionary or not AFTER.has(q.kind): return
	for id in done:
		if id is String and id.begins_with('local/'+q.town) and done[id]==AFTER[q.kind].prior:
			q.thread=q.kind
			return

static func archive(live,q:Dictionary) -> void:
	if not AFTER.has(q.get('thread')): return
	if not live.state.get('writ_threads') is Dictionary: live.state.writ_threads={}
	live.state.writ_threads[q.id]=q.thread

static func read_letter(live,kind:String,id:String,thread=null) -> Dictionary:
	var receipts=live.state.get('writ_threads')
	if thread==null and receipts is Dictionary: thread=receipts.get(id)
	var entry:Dictionary=live.writs.BOOK[kind]
	if not AFTER.has(thread) or thread.get_slice('/',0)!=kind: return entry
	return entry.merged(AFTER[thread],true)
