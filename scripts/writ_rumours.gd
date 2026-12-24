extends RefCounted
## Locals only know about their own board. A receipt never changes an
## unfinished case, and nobody knows about the arrow before the dispatch.
const Court=preload('res://scripts/court_dialogue.gd')
const Shift=preload('res://scripts/shop_shift.gd')
const DUTIES={
	'Knight':'I oil the gate at dawn. You can hear a lame horse if it opens quietly.',
	'March watch':'The safe side of a bridge? Whichever end you can still run back to.',
	'Tower archer':'From here a rider is a speck. I know them by their horses.',
	'Archer':'I save the crooked shafts for stirring paint.',
	'Warden':'A dog knows every pair of boots in this lane. I know most.',
	'Guard':'They send the new lads for the key to the town square.',
	'Servant':'His Majesty’s cloak has a patch cut from my old apron.',
	'Squire':'I polish the backs of the shields. Someone has to look at them.',
	'Smith':'See those little crescents? My apprentice is left-handed.',
	'Blacksmith':'A bad edge sings when I turn it. A good one hardly whispers.',
	'Miller':'A mouse took up lodging in my best sack. Paid in holes.',
	'Crofter':'Pull the weeds after rain. They let go easier.',
	'Farmer':'I sow in rows. The hens prefer a scatter.',
	'Hunter':'Wet grass keeps a better tally than any clerk.',
	'Bard':'You can tell the true verses. Nobody rhymes in them.',
	'Traveler':'One boot’s worn through. I know which roads are cobbled.',
	'Server':'Thumb on the rim, never in the stew. First thing they teach you.',
	'Bartender':'I can spot a thirsty man by how he watches the foam.',
	'Patron':'I came in to dry my coat. That was two bowls ago.',
	'Witch':'Don’t sniff the blue jar. It sniffs back.',
	'Sorcerer':'I taught a candle to light itself. Now it won’t sleep.',
	'Parent':'We count the children before supper. And again after the pie.',
	'Neighbor':'I knew the bairn was walking when the latch moved on its own.',
	'Child':'If you meet the King, ask if he’s allowed to climb trees.',
	'Villager':'New notes every seven days. Keep the one you took.'
}

static func news(live,role:String,q:Dictionary)->String:
	var done:bool=not live.writs.field.pending(q)
	match q.kind:
		'beacons':
			if q.stage==0:
				if role=='Parent': return 'I hang a lantern in the window till the last rider passes.'
				if role in ['Knight','March watch','Guard']: return 'A red seal on the board. Read that one first.'
				if role=='Child': return 'We used to count the lights at bedtime. Where did they go?'
			elif role in ['Smith','Blacksmith']: return 'Black iron, yes. But the seam runs down the wrong side.'
			elif role in ['Archer','Tower archer']: return 'Those black feathers? No bird sheds a quill cut square like that.'
		'bowyers':
			if role=='Archer': return 'Mira wants her bow back. Good to hear her fuss again.' if done else 'Ket signs every shaft under the feather. Look for a little K.'
			if role=='Parent': return 'I set two more places. I knew you’d bring them back.' if done else 'Two missing. I keep thinking of the two at my table.'
		'brood':
			if role in ['Neighbor','Parent']: return 'I can hear the clock again.' if done else 'We shut the door on them. Then we heard them in the rafters.'
		'lost':
			if role=='Child': return 'Owen promised to show me the rabbit run!' if done else 'Nell’s blue marks are low down. Even I can see them.'
			if role=='Neighbor': return 'I heard Nell scolding him. Best sound all week.' if done else 'Nell took a strip from her Sunday dress to mark the trail.'
		'collier':
			if role=='Miller' or role=='Neighbor': return 'Giles is back! Bess wants a sketch of them both.' if done else 'Bess keeps a candle for her father. It’s down to a stub.'
		'cache':
			if role in ['Farmer','Crofter','Merchant']: return 'I hope the silver kept dry.' if done else 'Red pennant, red cross. Read the scrap before you dig.'
		'vigil':
			if role=='Parent': return 'Elin can find the tree after dark now.' if done else 'We kept a place for one more tree. I hoped we’d never need it.'
		'ledger':
			if role=='Servant': return 'Kit slept with his satchel under his head. Even in the hall.'
		'fires':
			if role=='Squire': return 'I saw the lights answer!' if done else 'Watch the road between flashes. His men wear black.'
		'witness':
			if role=='Knight': return 'Kit asked if his father was here.' if done else 'Bring Kit to the bell. We’ll see him safe from there.'
		'sealbreak','assize':
			if role in ['Knight','Warden','March watch']:
				if done: return 'A signet leaves a mark. So does the hand that wears it.'
				return 'Step across a thrust. When the point sticks, make your first blow count.'
	return ''

static func choose(live,a:Dictionary,passive:bool)->String:
	var role:=Court.display_role(a)
	if role=='King' or a.node.get_meta('playing_lute',false): return ''
	if role=='Healer' and live.health<live.max_health: return 'Point with the good hand. Where does it hurt?'
	var near_board:=false
	for board in live.writs.boards(live,a.village):
		if is_instance_valid(board) and a.node.position.distance_to(board.global_position)<6:
			near_board=true
			break
	for q in live.writs.active(live).values():
		if not live.writs.valid(q) or q.town!=a.village: continue
		var line:=news(live,role,q)
		if line!='': return line
		if near_board and q.id.begins_with('local/') and int(q.id.get_slice('/',2))<live.writs.week(live.world._day):
			return 'They changed the notices. Yours is still in your journal.'
	if near_board and role in ['Merchant','Neighbor','Villager','Traveler','Farmer','Parent']:
		return 'New notes every seven days. Keep the one you took.'
	if role=='Merchant' and not Shift.available(live,a): return 'Catch me at the counter. I left the till behind.'
	var night:bool=live.world._time<.23 or live.world._time>.77
	if night and role=='Tower archer' and live.writs.paid(live,'royal/beacons'): return 'Count the lights. All the way to the bend tonight.'
	if night and role in ['Innkeeper','Bartender']: return 'There’s a fellow upstairs who snores in two keys.'
	if night and role in ['Guard','Knight','March watch']: return 'Walk where the watch can see you. Keep a light in hand.'
	if live.state.get('verdict')=='Service' and role=='Knight': return 'Vale asked me how to hold a spear. I gave him a broom to start.'
	if live.state.get('verdict')=='Exile' and role=='Servant': return 'I’ve put the steward’s keys away. He won’t need them on the road.'
	if role=='Parent' and live.writs.paid(live,'royal/beacons'): return 'The children won’t sleep till they’ve counted all the lights.'
	if role=='Child' and live.writs.paid(live,'royal/assize'): return 'Keeper! Can I carry the torch next time?'
	if role=='Traveler' and live.world._weather and live.world._weather.wet>.4: return 'One dry sock left. I’m saving it for the walk back.'
	if passive and a.node.task<0 and not a.get('watch',false) and not a.has('stag'): return ''
	return DUTIES.get(role,'')
