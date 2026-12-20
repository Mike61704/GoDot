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

static func talk(live,a):
	if live.clock<a.get('talk_after',0) or not LINES.has(a.title): return
	if Audio.speaker and is_instance_valid(Audio.speaker.get_ref()): return
	var index:int=a.get('line_index',0)
	var cue:String='voice.court.'+a.title.to_lower().replace(' ','_')+'.'+str(index)
	var sound=Audio.emit(live.field,cue,a.node.position+Vector3.UP,1.5)
	var duration:float=maxf(3.5,sound.stream.get_length()+.5) if sound else 4.0
	live.say(a.title+': '+LINES[a.title][index])
	live.until=live.clock+duration
	a.talk_after=live.until
	a.line_index=(index+1)%LINES[a.title].size()
	if not a.watch: a.pause=maxf(a.pause,live.until)
