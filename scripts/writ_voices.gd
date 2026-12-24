extends RefCounted
## Only exact writ bank matches can speak. Never substitute numbered court takes.
## Left margin: offer, out on the road, ready for delivery, settled.
const COURT={
	'beacons':[
		'Every post cut through at the same height. That was no storm.',
		'Read the dispatch on our board. My watch put it there for you.',
		'Lay the planks here. Mind the torches near those papers.',
		'Tonight a tired rider will see our lights and know the way home.'],
	'bowyers':[
		'They gave me a count. I asked for names. Go and bring them home.',
		'Mira made my first bow. Ket taught me how to miss with it.',
		'Two safe? Let me hear what Mira saw.',
		'I read their names aloud this morning. They answered for themselves.'],
	'sealbreak':[
		'Our seal is on the door. Whatever’s behind it owes me no allegiance.',
		'Give a heavy blade room to miss. Then close the gap.',
		'Hold that ring to the light. Do you see the cut in the rim?',
		'Strike that name from the watch roll. Leave a space.'],
	'toll':[
		'That bell has no rope below. Who rings it back?',
		'Keep a light on the way out. A stamp is no use in a grave.',
		'Bring it here. I’ve warmed the wax.',
		'Leave the wax on my table. I want to see who tries to take it.'],
	'ledger':[
		'Kit wrote so small he could fit a whole watch on a penny.',
		'The treasury has a copy. I need the one Kit hid.',
		'Iron for the die. Gold for the seal. And now the names.',
		'Vale taught me to count. I never thought to count after him.'],
	'fires':[
		'You gave us back our lights. Let’s put them to work.',
		'Watch the road as well as the sky. Vale has riders out.',
		'Slowly now. Tell me each light as you saw it.',
		'His mother will want to know. I’ll go myself.'],
	'witness':[
		'Kit is a witness, not a prisoner. Bring him up gently.',
		'You’ll need both latches. Then let him set the pace.',
		'Give him my chair. I can stand.',
		'I promised him a hearing. I’m afraid he’s given us one.'],
	'assize':[
		'One last gate. Take your best steel and a ward against frost.',
		'Leave the Brand’s ring. For Hollow, get close, inside the rim.',
		'No clerk will write this for us. What do we owe the watch?',
		'I walked the road last night. For once I took no lantern.']
}

# Signed marginalia, not residents invented at the post.
const NOTES={
	'ferry':['Osric','Four logs left round, please. A plank makes a sorry piling.', 'I tied the first knot with one hand. The other held a child’s mitten.'],
	'glass':['Sister Fen','I can thread a needle by feel. I’d rather see what I’m stitching.', 'Two good lamps, four sound panes, and a boy with very sound lungs.'],
	'garden':['Elin','Three little trees. Give their roots something kinder than river gravel.', 'I wrote the babies’ names on the stakes. Grandfather would know.'],
	'kiln':['Bram','The lad’s offered to pay for the kiln. He’s got half a penny.', 'The bowl came out whole. So did the lad’s halfpenny.'],
	'winter':['Tilda','We drew lots for the dry bunk. There isn’t one now.', 'First night under the new roof. We slept right through the rain.'],
	'pilgrims':['Brother Ash','Two lights at every fork. One light could be anybody’s window.', 'There’s a blue ribbon on the last post. My sister made it through.']
}

static func margin(live,q:Dictionary,offer:bool,settled:bool,note:String)->String:
	if NOTES.has(q.kind) and (offer or settled):
		var letter:Array=NOTES[q.kind]
		return letter[0]+': '+letter[2 if settled else 1]
	if not COURT.has(q.kind): return ''
	if offer: return 'King: '+COURT[q.kind][0]
	if settled: return 'King: '+COURT[q.kind][3]
	if note.begins_with('Make room'): return 'King: Make room first. I’ll keep your reward under seal.'
	if note.begins_with('Still needed'): return 'King: Keep what you have. Bring it all together.'
	if q.kind=='beacons' and q.stage==1 and not ready(live,q):
		return 'King: A black arrow in the wood. Whoever fired it wanted us in the dark.'
	if q.has('verdict'): return 'King: Then let the watch hear your judgment.'
	return 'King: '+COURT[q.kind][2 if ready(live,q) else 1]

static func ready(live,q:Dictionary)->bool:
	if live.writs.awaiting_seal(q) or live.writs.field.pending(q): return false
	for need in live.writs.BOOK[q.kind].needs:
		if not live.world._inventory.has(need[0],need[1]): return false
	return true

static func gate(live,town:String,dais:bool)->String:
	var place:='on the dais' if dais else 'in the courtyard'
	if live.writs.paid(live,'royal/assize'): return 'Keeper! The King is '+place+'.'
	for q in live.writs.active(live).values():
		if not live.writs.valid(q) or q.town!=town or q.kind not in COURT: continue
		if live.writs.awaiting_seal(q): return 'The King’s dispatch is on our notice board. Look for the royal seal.'
		if ready(live,q): return 'Back in one piece! The King is '+place+'.'
		return 'The King is '+place+'. Come for advice?'
	if live.writs.paid(live,'royal/beacons'): return 'The King is '+place+'. He’s kept a light for you.'
	return 'See the dais? The King needs a volunteer.' if dais else 'The King needs a volunteer. Try the courtyard.'
