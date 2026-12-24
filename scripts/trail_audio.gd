extends RefCounted
## Locally designed one-shots. Duration, low/high cut, pitch endpoints and tone mix.
const SHAPES = {
	'trail.whistle':[.62,1100,2400,1150,1580,1.1],
	'trail.lasso':[.3,800,2500,1200,400,.012],
	'trail.saddle':[.2,100,600,180,158,.12],
	'trail.hooves':[.27,150,400,220,90,.38],
	'trail.oar':[.60,300,1200,900,350,.012],
	'trail.vent':[.80,120,380,55,90,.16],
	'trail.summon':[1.2,800,2200,330,440,.22],
	'trail.coyote':[.15,950,2600,320,260,.48],
	'trail.bear':[.40,40,200,85,72,.10],
}
const RATE = 22050
static func make(cue:String) -> AudioStreamWAV:
	var shape:Array = SHAPES[cue]
	var rng := RandomNumberGenerator.new()
	rng.seed = cue.hash()
	var frames := int(RATE*shape[0])
	var buf := PackedFloat32Array()
	buf.resize(frames)
	var phase := 0.0
	var slow := 0.0
	var fast := 0.0
	var low := 1.0-exp(-TAU*shape[1]/RATE)
	var high := 1.0-exp(-TAU*shape[2]/RATE)
	var peak := .001
	for i in frames:
		var t := float(i)/RATE
		var u := float(i)/frames
		var env := smoothstep(0,.015,t)*(1.0-u)
		var hz := lerpf(shape[3],shape[4],u)
		match cue:
			'trail.whistle':
				# Short rising pickup, a breath, then a longer falling note.
				var beat := t if t<.21 else t-.21
				var duration := .18 if t<.21 else .41
				env = smoothstep(0,.028,beat)*(1-smoothstep(duration*.62,duration,beat))
				hz = lerpf(shape[3],shape[4],smoothstep(0,.14,t)) - 490*smoothstep(.28,.62,t)
				hz += 14*sin(TAU*6*t)
			'trail.hooves':
				var beat := t if t<.15 else t-.15
				hz = (90+130*exp(-beat*45))*(1.0 if t<.15 else 1.13)
				env = smoothstep(0,.002,beat)*exp(-beat*28)*(1.0 if t<.15 else .72)
			'trail.summon': hz += 19*sin(TAU*6*t)*u
			'trail.lasso': env *= smoothstep(0,.10,t)
			'trail.oar': env *= .72+.20*sin(52*t)+.08*sin(105*t)
			'trail.bear': env *= smoothstep(0,.05,t)*(.76+.24*sin(TAU*3*t))
			'trail.vent': env *= smoothstep(0,.22,t)*(.75+.25*sin(60*t))
			'trail.coyote': hz += 270*smoothstep(0,.04,t)*(1-smoothstep(.07,.15,t))
		var noise := rng.randf_range(-1,1)
		fast += high*(noise-fast)
		slow += low*(noise-slow)
		phase += TAU*hz/RATE
		var tone := sin(phase)+.32*sin(phase*2.01)+.14*sin(phase*3.04)
		if cue=='trail.whistle': tone = sin(phase)+.04*sin(phase*2)
		var value:float = env*smoothstep(0,.012,shape[0]-t)*(fast-slow+tone*shape[5])
		buf[i] = value
		peak = maxf(peak,absf(value))
	var pcm := PackedByteArray()
	pcm.resize(frames*2)
	for i in frames: pcm.encode_s16(i*2,int(buf[i]*13500/peak))
	var sound := AudioStreamWAV.new()
	sound.mix_rate = RATE
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.data = pcm
	return sound
