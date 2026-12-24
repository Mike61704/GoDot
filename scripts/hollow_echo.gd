extends RefCounted
## A singing fissure is fixed to the stone. It never follows the player.
## Stand clear during the rising facets; cross on the dim beat or jump.
const S=preload('res://scripts/writ_sites.gd')
const Props=preload('res://scripts/hollow_props.gd')
const P=preload('res://scripts/writ_props.gd')
const Burst=preload('res://scripts/spell_duel_fx.gd')
const RADIUS=2.4
var faults:=[]

func setup(root:Node3D,q:Dictionary) -> void:
	var n:int=q.trail.size()
	var points:=[8,n-7]
	if n>=45: points.append(n/3+13)
	if n>=69: points.append(n-19)
	for i in points:
		var at:=S.pos(q.trail[i])
		var stand:=Props.group(root,at)
		var quiet:bool=(q.ward==1 and q.stage==2) or (q.ward==2 and q.stage==3)
		for j in 5:
			var angle:=j*TAU/5
			var here:=Vector3(.26*sin(angle),.065,.26*cos(angle))
			P.block(stand,here,Vector3(.21,.13,.22),'453644').rotation.y=angle
			Props.shine(stand,here+Vector3.UP*.09,Vector3(.073,.09,.073),Props.SKY if quiet else 'ea4222')
		if quiet: continue
		var warning:=Props.group(stand,Vector3.ZERO)
		warning.visible=false
		for j in 24:
			var angle:=j*TAU/24
			var point:=Vector3(sin(angle),0,cos(angle))*RADIUS
			Props.shine(warning,point+Vector3.UP*.095,Vector3(.39,.16,.14),'ff3611').rotation.y=angle
		for j in 6:
			var angle:=j*TAU/6
			var point:=Vector3(sin(angle),0,cos(angle))*1.18
			Props.shine(warning,point+Vector3.UP*.042,Vector3(.09,.075,1.85),'ff8b27').rotation.y=angle
		Props.light(warning,.6,'ff4828',5)
		faults.append({at=at,warning=warning,ready=0.0,hit=0.0})

func tick(live,p:Vector3,carrying:bool) -> void:
	for f in faults:
		var d:=p.distance_to(f.at)
		if f.hit>0:
			var left:float=f.hit-live.clock
			f.warning.scale.y=1+3*pow(1-clampf(left/1.35,0,1),2)
			if left>0: continue
			f.hit=0.0
			f.warning.visible=false
			f.ready=live.clock+3.6
			live.Audio.emit(live.field,'magic.ember',f.at,.3)
			Burst.burst(live,f.at+Vector3.UP*.16,Color('ff8623'))
			if d<RADIUS and absf(p.y-f.at.y)<.68 and live.unobstructed(f.at+Vector3.UP*.55,p+Vector3.UP*.55):
				live.damage(7 if carrying else 5,'Bell fracture',Vector3.INF,true)
				return
		elif d<4 and live.clock>=f.ready and not live.world._inventory.is_creative():
			if not live.unobstructed(f.at+Vector3.UP*.55,p+Vector3.UP*.55): continue
			f.hit=live.clock+(1.05 if carrying else 1.35)
			f.warning.scale.y=1
			f.warning.visible=true
			live.say('Stone sings! Jump or leave the red spokes')
			live.until=f.hit
			live.Audio.emit(live.field,'magic.cast_start',f.at,.3)
