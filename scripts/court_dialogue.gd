extends RefCounted
const Audio=preload("res://scripts/play_audio.gd")
const LINES={
	"King": [
		"Welcome. Leave your sword in its sheath.",
		"The west chamber is yours if you need a bed."
	],
	"Knight": [
		"Mind the steps to the throne.",
		"My watch ends when the candles burn out."
	],
	"Archer": [
		"I can see the mill from here.",
		"Look past the trees. See that glint?"
	],
	"Smith": [
		"Hold that end. Not the hot one!",
		"Three more horseshoes before supper."
	],
	"Guard": [
		"State your business at the gate.",
		"Straight through the yard for the great hall."
	],
	"Squire": [
		"One day I'll wear that armour.",
		"Have you seen a little brass buckle?"
	],
	"Bard": [
		"The king likes a song with a sad ending.",
		"Know a verse about a runaway mule?"
	],
	"Servant": [
		"Careful! Those plates are hot.",
		"We set an extra place for strangers."
	],
	"March watch": [
		"Keep to the road after dark.",
		"My relief is late again."
	],
	"Tower archer": [
		"The road is clear as far as the bend.",
		"Mind your head on the way down."
	],
	"Child": [
		"You're it! No running through the forge!",
		"Don't tell them where I'm hiding!"
	],
	"Traveler": [
		"My boots are full of road dust.",
		"Is the stew any good at the Red Stag?"
	],
	"Crofter": [
		"Leave a little water for the last row.",
		"Best carrots this side of the river."
	],
	"Miller": [
		"Flour gets everywhere. Even in my ears.",
		"A dry sack is worth two damp ones."
	],
	"Warden": [
		"No castle here. We watch our own.",
		"Stay on the path between the cottages."
	]
}

const More=preload('res://scripts/town_lines57.gd')

static func display_role(a:Dictionary) -> String:
	if a.group!='citizen': return a.kind.capitalize()
	if a.kind=='knight' and a.title=='Guard': return 'Knight'
	if a.has('household') and a.title!='Child': return 'Parent' if a.seat%2==0 else 'Neighbor'
	return a.title

static func voice_bank(role:String)->String:
	if role in ['Server','Bartender']: return 'Innkeeper'
	return 'Traveler' if role=='Patron' else role

static func talk(live,a):
	if live.clock<a.get('talk_after',0): return
	if Audio.speaker and is_instance_valid(Audio.speaker.get_ref()): return
	var role := display_role(a)
	var recorded:Array=LINES.get(role,[])
	var extra:Array=More.lines(voice_bank(role))
	if extra.is_empty(): extra=More.lines('Villager')
	var count:int=recorded.size()+extra.size()
	var start:int=0 if role=='King' else posmod(a.key.hash()+live.world._day,count)
	var index:int=a.get('line_index',start)%count
	var sound=null
	var line:String
	if index<recorded.size():
		var voice:String='young' if role=='Child' else role.to_lower().replace(' ','_')
		sound=Audio.emit(live.field,'voice.court.'+voice+'.'+str(index),a.node.position+Vector3.UP,1.5)
		line=recorded[index]
	else:
		line=extra[index-recorded.size()]
		sound=preload('res://scripts/lane_voices.gd').speak(live,a,line)
	var duration:float=maxf(3.5,sound.stream.get_length()+.5) if sound else maxf(3.5,line.length()*.065)
	live.say(role+': '+line)
	live.until=live.clock+duration
	live.speech.own(live,a,sound)
	a.talk_after=live.until
	a.line_index=(index+1)%count
	if a.group=='citizen' and not a.watch: a.pause=maxf(a.pause,live.until)
