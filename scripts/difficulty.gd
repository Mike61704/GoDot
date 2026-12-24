extends RefCounted
## Device preference, not world state. SettingsStore keeps this view in memory.
const PEACEFUL:=0
const MEDIUM:=2
const ENDURANCE:=[0.0,.75,1.0,1.25,1.6]
const DAMAGE:=[0.0,.65,1.0,1.35,1.8]

static func current() -> int:
	var value:Variant=SettingsStore.current().get('gameplay/difficulty',2)
	return value if value is int and value>=PEACEFUL and value<=4 else MEDIUM

static func damage(base:int,mode:int) -> int:
	return maxi(1,roundi(base*DAMAGE[mode]))

# Preserve spawn-time rank/level and later flat bonuses (drill, Briar Witch).
# Track the unrounded health fraction until another hit actually lands.
static func apply(a:Dictionary,mode:int) -> void:
	if not a.has('base_hp'):
		a.base_hp=a.max_hp
		a.base_power=a.power
		a.mode=MEDIUM
	if mode==a.mode: return
	if a.hp!=a.get('scaled_hp',-1): a.remaining=float(a.hp)/a.max_hp
	a.max_hp+=roundi(a.base_hp*ENDURANCE[mode])-roundi(a.base_hp*ENDURANCE[a.mode])
	a.power+=damage(a.base_power,mode)-damage(a.base_power,a.mode)
	a.hp=clampi(roundi(a.remaining*a.max_hp),1,a.max_hp)
	a.scaled_hp=a.hp
	a.mode=mode
