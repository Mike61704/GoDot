extends Node3D
# Stream with the original blockwork. No saved blocks or navigation cells are replaced.
const B=Blocks.Id
const Homes=preload('res://scripts/village_homes.gd')
const Guild=preload('res://scripts/guild_street.gd')
const WOOD=Color('50302a')
const TRIM=Color('986039')
const GOLD=Color('ecb94d')
const RED=Color('a32937')
const SLATE=Color('374966')
var cube:=BoxMesh.new()
var parts:=[]
var anchors:=[]
var origin:Vector3i

func block(x,y,z,w,h,d,color):
	parts.append([Transform3D(Basis.from_scale(Vector3(w,h,d)),Vector3(x,y,z)),color])

func finish(title:String,at:Vector3,checks:Array):
	var node:=MultiMeshInstance3D.new()
	node.name=title
	var m:=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_colors=true
	m.mesh=cube
	m.instance_count=parts.size()
	for i in parts.size():
		m.set_instance_transform(i,parts[i][0])
		m.set_instance_color(i,parts[i][1].srgb_to_linear())
	parts.clear()
	node.multimesh=m
	add_child(node)
	node.position=at
	anchors.append([node,checks])

func refresh(world):
	for pair in anchors:
		var show_part:=true
		for test in pair[1]:
			var p:Vector3i=origin+test[0]
			if world.get_block_world(p.x,p.y,p.z)!=test[1]:
				show_part=false
				break
		pair[0].visible=show_part

func build(world):
	origin=Vector3i(global_position.floor())
	cube.material=StandardMaterial3D.new()
	cube.material.vertex_color_use_as_albedo=true
	if get_parent().get('modern')==true:
		streets()
		return
	var district=get_parent().get('district')
	if district:
		for i in district.lots.size(): frontage(district.lots[i],i)
	else:
		for i in Homes.LOTS.size():
			var c:Vector3=Homes.LOTS[i]
			var material_id:int=world.get_block_world(origin.x+int(c.x),origin.y+7,origin.z+int(c.z))
			if material_id in [B.BRICK,B.THATCH,B.OAK_SHINGLES]: roof('Cottage'+str(i),c,4,8,1,material_id)
	for i in [0,1,3,4,5]:
		roof('Guild'+str(i),Guild.center(i),5,[7,9,0,7,12,7][i],1 if i==4 else 2,[B.OAK_SHINGLES,B.BRICK,0,B.THATCH,B.OAK_SHINGLES,B.THATCH][i])
	for x in [4,17]:
		for z in [5,14]: turret(x,z)
	gate()
	streets()

# Mount each assembly at the real door, not the old roof ridge. Hide it
# if the owner cuts out a window, corner or lintel or fills the doorway.
func frontage(lot:Dictionary,i:int):
	var at:=Vector3i(lot.entry.x,0,lot.entry.y)
	var f:=-signi(at.z)
	var w:int=lot.w
	var h:int=lot.h
	var checks:=[[at,B.AIR],[at+Vector3i.UP*2,lot.wall]]
	var cloth:Color={B.BRICK:RED,B.THATCH:Color('227266'),B.OAK_SHINGLES:SLATE}[lot.tile]
	block(0,2.18,f*.59,2.7,.26,.22,WOOD)
	block(0,2.36,f*.63,2.96,.12,.3,TRIM)
	block(0,h-.16,f*.58,w*2+1,.32,.26,WOOD)
	for side in [-1,1]:
		checks.append([at+Vector3i(w*side,h-1,0),B.HEWN_OAK])
		checks.append([at+Vector3i((w-1)*side,1,0),B.GLASS])
		block(side*.65,1.06,f*.57,.23,2.12,.18,WOOD)
		block(side*.65,.23,f*.63,.31,.46,.25,Color('8a7966'))
		block(side*.65,1.88,f*.64,.31,.29,.24,TRIM)
		for j in 3: block(side*(w-.18),h-.67+.21*j,f*(.66+.19*j),.34,.24,.39,TRIM)
		# The smith needs room for the fireback and tool rack.
		if i==2: continue
		var x:int=(w-1)*side
		block(x,.91,f*.71,1.46,.28,.42,TRIM)
		block(x,.81,f*.92,1.48,.07,.06,WOOD)
		for j in 6:
			var dx:=x-.54+j*.213
			block(dx,1.12,f*.76,.23,.19,.32,Color('467139'))
			block(dx,1.28+.07*(j%2),f*.78,.14,.15,.14,GOLD if j%2 else RED)
	# A striped cloth hood on the near stalls; taller halls display their
	# colours as two long hanging pennants between the corner beams.
	if lot.gallery:
		block(0,3.12,f*3.51,2*w+1,.29,.11,WOOD)
		for x in range(-w,w+1):
			block(x,2.99,f*3.59,.96,.18,.11,TRIM)
			block(x,2.84,f*3.61,.84,.21,.09,cloth if x%2 else GOLD)
	elif h<6 and i!=2:
		for j in range(-4,5):
			var dye:=cloth if j%2==0 else Color('f8dfaf')
			for k in 5: block(.37*j,3.31-.107*k,f*(.64+.255*k),.371,.14,.28,dye)
			block(.37*j,2.74,f*1.78,.371,.28,.08,dye)
	else:
		for side in [-1,1]:
			var x:int=side*(w-1)
			block(x,h-.55,f*.72,1.43,.12,.15,TRIM)
			for k in 6: block(x,h-.77-.21*k,f*.75,1.11-maxi(0,k-3)*.29,.23,.09,cloth)
			block(x,h-1.12,f*.81,.81,.14,.045,GOLD)
			block(x,h-1.12,f*.81,.14,.81,.045,GOLD)
	finish('Front'+str(i),Vector3(at),checks)

func streets():
	var n:=0
	for lane in [0,-34]:
		var radius:=1 if lane==0 else 2
		for side in [-1,1]:
			for start in range(-24,21,4):
				var checks:=[]
				for x in range(start,mini(start+4,21)):
					if absi(x)<=1: continue
					checks.append([Vector3i(x,-1,lane+radius*side),B.GRAVEL])
					var z:float=lane+side*(radius+.32)
					block(x,.023,z,.968,.08,.33,Color('897c6b').lightened(.055*posmod(x*7+side,4)))
					for k in 2:
						var t:=posmod(7*x+side*13+k*3,11)
						block(x-.24+.5*k,.009,z-side*(.37+.025*t),.465,.024,.27+.03*t,Color('776a5e').lightened(.022*t))
				if parts.size():
					finish('Verge'+str(n),Vector3.ZERO,checks)
					n+=1
	# Continue the edging along the long lane connecting both districts.
	for s in [-1,1]:
		for start in range(-31,-1,5):
			var checks:=[]
			for z in range(start,start+5):
				checks.append([Vector3i(s,-1,z),B.GRAVEL])
				block(s*1.32,.023,z,.33,.08,.968,Color('897c6b').lightened(.05*posmod(z+s,3)))
				block(s*.99,.009,z+.22,.26,.024,.49,Color('837c72'))
			finish('Lane'+str(n),Vector3.ZERO,checks)
			n+=1
	# Ropes cross above head height; leave the central sightline open.
	n=0
	for pair in [[-14,-34,3],[14,-34,3],[-23,0,2],[18,0,2]]:
		var x:int=pair[0]
		var z:int=pair[1]
		if z==0 and get_parent().get('district'): continue
		var span:int=pair[2]
		var checks:=[]
		for s in [-1,1]:
			checks.append([Vector3i(x,-1,z+s*span),B.GRASS])
			for y in 5: checks.append([Vector3i(x,y,z+s*span),B.AIR])
			block(0,2.12,s*span,.15,4.24,.15,WOOD)
			block(0,4.22,s*span,.25,.23,.25,GOLD)
			block(0,.28,s*span,.36,.56,.36,Color('767168'))
		for j in range(-span*4,span*4+1):
			var y:=3.61+.45*pow(j/(4.0*span),2)
			block(0,y,j*.25,.055,.075,.26,WOOD)
			if j%3==0 and absi(j)<span*4:
				for k in 3: block(0,y-.12-k*.19,j*.25,.045,.2,.51-k*.16,[RED,GOLD,Color('20767a')][posmod(j/3+n,3)])
		finish('Fair'+str(n),Vector3(x,0,z),checks)
		n+=1

func roof(title,c,r,peak,run,material_id):
	var tile:Color={B.BRICK:Color('984532'),B.THATCH:Color('c69140'),B.OAK_SHINGLES:Color('654336')}[material_id]
	var checks:=[]
	for x in range(-r,r+1):
		var y:int=peak-absi(x) if run==1 else peak-floori(absi(x)*.5)
		if x==0 or absi(x)==r: checks.append([Vector3i(c)+Vector3i(x,y-1,0),material_id])
		for side in [-1,1]:
			block(x,y-.48,side*(r+.57),1.01,1.04,.18,WOOD)
			block(x,y-.14,side*(r+.68),1.02,.18,.09,TRIM)
		if x==0: continue
		if run==1 or absi(x)%2==0:
			for j in range(-r,r+1):
				var shade:=tile.lightened(posmod(x*13+j*7,5)*.027)
				block(x-signi(x)*.245,y+.23,j,.51,.48,.985,shade)
				block(x-signi(x)*.245,y+.445,j,.58,.09,1,shade.darkened(.18))
		if absi(x)==r: block(x,y-.97,0,1.13,.2,2*r+1.42,WOOD)
	var top:int=peak+(1 if r==5 else 0)
	block(0,top+.1,0,1.05,.23,2*r+1.55,WOOD)
	block(0,top+.28,0,.64,.18,2*r+1.7,tile)
	for side in [-1,1]:
		block(0,top+.3,side*(r+.64),.24,.93,.24,TRIM)
		block(0,top+.81,side*(r+.64),.32,.15,.32,GOLD)
		if r==4:
			block(0,5.3,side*3.56,.2,2.62,.17,WOOD)
			block(0,4.96,side*3.56,3.98,.2,.17,WOOD)
			for s in [-1,1]:
				block(s*1.07,5.5,side*3.56,.16,1,.17,TRIM)
				block(s*2,.93,side*3.7,1.32,.28,.38,TRIM)
				for n in 5:
					block(s*2-.48+n*.24,1.13,side*3.73,.25,.21,.32,Color('467139'))
					block(s*2-.48+n*.24,1.27+n%2*.07,side*3.77,.14,.13,.15,RED if n%2 else GOLD)
	finish(title,c,checks)

func turret(x:int,z:int):
	var checks:=[]
	for dx in [0,1]:
		for dz in [0,1]: checks.append([Vector3i(x+dx,9,z+dz),B.ASHLAR])
	block(0,9,0,4.33,.37,4.33,Color('92877b'))
	block(0,11,0,4.68,.28,4.68,WOOD)
	for i in 10:
		var width:=5.22-i*.49
		block(0,11.34+.45*i,0,width,.46,width,SLATE.lightened(.025*(i%3)))
		block(0,11.14+.45*i,0,width+.1,.1,width+.1,SLATE.darkened(.34))
	block(0,16.25,0,.13,2.64,.13,WOOD)
	block(0,17.62,0,.24,.24,.24,GOLD)
	for i in 5: block(.23+i*.38,17.03,.08*sin(i*1.4),.4,.8-i*.12,.1,RED if i!=1 else GOLD)
	for s in [-1,1]:
		block(0,6.36,s*2.035,1.24,3.95,.09,RED)
		block(0,6.36,s*2.09,.2,3.86,.05,GOLD)
		block(0,6.88,s*2.1,1.13,.2,.05,GOLD)
		block(0,8.4,s*2.12,1.8,.15,.17,WOOD)
		for j in 3: block(0,4.29-.17*j,s*2.04,1.22-.36*j,.18,.09,RED)
	finish('WestTurret' if x==4 and z==5 else 'Turret%d_%d'%[x,z],Vector3(x+.5,0,z+.5),checks)

func gate():
	for s in [-1,1]:
		block(s*2.12,2.65,-.7,1.22,5.3,.55,Color('847973'))
		for j in 6: block(s*2.12,.32+j*.91,-1,1.31,.22,.2,Color('b7ad94'))
	block(0,4.56,-.75,4.2,1,.56,WOOD)
	for j in range(-4,5): block(j*.4,4.48,-1.07,.14,.82,.09,TRIM)
	block(0,5.51,0,5.94,1.03,1.66,WOOD)
	for i in 6: block(0,6.12+i*.38,0,6.3,.4,3.75-i*.58,SLATE.lightened(.03*(i%2)))
	block(0,8.45,0,6.4,.18,.44,WOOD)
	for i in 3: block(0,5.38-i*.4,-1.19,1.25-i*.31,.42,.18,RED)
	block(0,5.09,-1.3,.16,1,.08,GOLD)
	block(0,5.23,-1.3,.84,.17,.09,GOLD)
	finish('Gate',Vector3(11,0,4),[[Vector3i(11,4,4),B.STONE_BRICKS],[Vector3i(9,1,4),B.STONE_BRICKS]])
