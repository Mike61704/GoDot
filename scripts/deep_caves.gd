extends RefCounted
## No fluid blocks or save state: only dress surviving natural cave floors.
const B = Blocks.Id
const Plan = preload('res://scripts/old_mines_plan.gd')
const Audio = preload('res://scripts/play_audio.gd')
const SIDES = [Vector3i.RIGHT,Vector3i.BACK,Vector3i.LEFT,Vector3i.FORWARD]
var pools := {}
var webs := {}
var next_scan := 0.0
var skin: ShaderMaterial
var silk_cube:BoxMesh

func _loaded(live,x:int,z:int) -> bool:
	var rd:Variant=live.world.regions.get(Vector2i(x>>8,z>>8))
	return rd is Dictionary and rd.has('blocks') and rd.blocks.size()==65536*WorldGen.REGION_HEIGHT

func _stone(live,c:Vector3i) -> bool:
	return _loaded(live,c.x,c.z) and live.world.get_block_world(c.x,c.y-1,c.z)==B.STONE and live.world.get_block_world(c.x,c.y,c.z)==B.AIR

func _natural(live,c:Vector3i) -> bool:
	var key := Vector2i(c.x>>8,c.z>>8)
	var region:Variant = live.world.regions.get(key)
	if not region is Dictionary or not region.has('blocks') or not region.has('heightmap'): return false
	if region.blocks.size()!=65536*WorldGen.REGION_HEIGHT or region.heightmap.size()!=65536: return false
	if not live.vaults.plans.has(key): return false
	var plan:Dictionary = live.vaults.plans[key]
	if not plan.is_empty() and absi((c.x&255)-plan.entry.x)<36 and (c.z&255)>=plan.entry.z-20 and (c.z&255)<=plan.boss.z+12: return false
	return region.heightmap[(c.x&255)+(c.z&255)*256]>c.y+6 and Plan._cave(live.gen,c) and (c.y==2 or not Plan._cave(live.gen,c-Vector3i.UP*4)) and _stone(live,c)

func _scan(live,p:Vector3):
	# Nearest first; probe only a sparse, seeded subset of columns.
	var candidates:Array[Vector3i]=[]
	for x in range(floori(p.x)-13,floori(p.x)+14):
		for z in range(floori(p.z)-13,floori(p.z)+14):
			var roll := WorldGen._hash2(live.gen._seed+7701,x,z)
			if roll%13==0 and webs.size()<10:
				for y in [2,6,10,14,18,22]:
					var anchor:=Vector3i(x,y,z)
					if Vector3(anchor).distance_squared_to(p)<144: _web(live,anchor,roll)
			if roll%55: continue
			for y in [2,6,10]:
				var c := Vector3i(x,y,z)
				if Vector3(c).distance_squared_to(p)<169 and _natural(live,c): candidates.append(c)
	candidates.sort_custom(func(a,b):return Vector3(a).distance_squared_to(p)<Vector3(b).distance_squared_to(p))
	for c in candidates:
		if pools.size()>=3: break
		if pools.has(c): continue
		var overlap := false
		for other in pools:
			if c.distance_squared_to(other)<16: overlap=true
		if overlap: continue
		var tiles:Array[Vector3i]=[c]
		for side in SIDES:
			if _stone(live,c+side): tiles.append(c+side)
		if tiles.size()<3: continue
		for i in 4:
			var corner:Vector3i=c+SIDES[i]+SIDES[(i+1)%4]
			if tiles.has(c+SIDES[i]) and tiles.has(c+SIDES[(i+1)%4]) and WorldGen._hash2(live.gen._seed,corner.x,corner.z)%2 and _stone(live,corner): tiles.append(corner)
		_mount(live,c,tiles)
		# Streaming or upgrading an old save may reveal a pool underfoot.
		if tiles.has(Vector3i(floori(p.x),roundi(p.y),floori(p.z))):
			pools[c].safe_until=live.clock+1.5

func _material() -> ShaderMaterial:
	if skin: return skin
	skin=ShaderMaterial.new()
	skin.shader=Shader.new()
	skin.shader.code="""shader_type spatial;
render_mode unshaded, world_vertex_coords;
varying vec3 at;
void vertex(){at=VERTEX;}
void fragment(){
	vec2 q=floor(at.xz*16.0)/16.0;
	float t=TIME*1.4;
	float v=sin(q.x*8.0+sin(q.y*6.0+t))+cos(q.y*9.0-t)+0.55*sin(dot(q,vec2(18.0,13.0))+t);
	float hot=1.0-abs(v)*0.54;
	vec3 crust=vec3(0.13,0.012,0.008);
	vec3 flow=mix(vec3(0.79,0.035,0.003),vec3(2.0,0.62,0.015),smoothstep(0.40,1.0,hot));
	ALBEDO=mix(crust,flow,smoothstep(0.13,0.38,hot));
}"""
	return skin

func _mount(live,c:Vector3i,tiles:Array[Vector3i]):
	var root:=Node3D.new()
	root.name='MoltenPool'
	live.add_child(root)
	root.position=Vector3(c)+Vector3(.5,0,.5)
	var tile:=BoxMesh.new()
	tile.size=Vector3(1,.066,1)
	tile.material=_material()
	for cell in tiles:
		var slab:=MeshInstance3D.new()
		slab.mesh=tile
		slab.position=Vector3(cell-c)+Vector3.UP*.033
		slab.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(slab)
	var glow:=OmniLight3D.new()
	glow.position.y=.66
	glow.light_color=Color('ff6220')
	glow.omni_range=6
	glow.shadow_enabled=true
	root.add_child(glow)
	var ball:=MeshInstance3D.new()
	var sphere:=SphereMesh.new()
	sphere.radial_segments=8
	sphere.rings=4
	sphere.radius=.23
	sphere.height=.46
	var hot:=ShaderMaterial.new()
	hot.shader=Shader.new()
	hot.shader.code="""shader_type spatial;
render_mode unshaded;
void fragment(){
	vec2 p=floor(UV*vec2(22.0,12.0));
	float crack=sin(p.x*3.0+p.y*4.0+TIME*5.0);
	float core=smoothstep(0.25,0.98,dot(NORMAL,VIEW)+crack*0.17);
	ALBEDO=mix(vec3(0.92,0.046,0.001),vec3(2.9,1.3,0.10),core);
}"""
	sphere.material=hot
	ball.mesh=sphere
	ball.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.visible=false
	root.add_child(ball)
	var delay:=2.0+WorldGen._hash2(live.gen._seed,c.x,c.z)%24*.1
	pools[c]={root=root,tiles=tiles,glow=glow,ball=ball,launch=live.clock+delay,turn=0,progress=0.0}

func _arc(axis:Vector3,t:float) -> Vector3:
	return axis*3.25*t+Vector3.UP*(.31+7.8*t*(1.0-t))

func _clear(live,q:Vector3) -> bool:
	var lo:=Vector3i((q-Vector3.ONE*.23).floor())
	var hi:=Vector3i((q+Vector3.ONE*.23).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.z,hi.z+1):
			if not _loaded(live,x,z): return false
			for y in range(lo.y,hi.y+1):
				if live.world.get_block_world(x,y,z)!=B.AIR: return false
	return true

func _rest(v:Dictionary,now:float):
	v.ball.visible=false
	v.progress=0.0
	v.turn=(v.turn+1)%4
	v.launch=maxf(v.launch+5.6,now+2.0)

func _erupt(live,v:Dictionary,p:Vector3):
	var t:float=live.clock-v.launch
	var base:Vector3=v.root.position
	var ball:MeshInstance3D=v.ball
	v.glow.position=Vector3.UP*.66
	v.glow.light_energy=2.4+.22*sin(live.clock*7.0)
	if t< -1.2: return
	if t>=0 and not ball.visible:
		_rest(v,live.clock)
		return
	if t<0:
		if not ball.visible:
			if live.unobstructed(base+Vector3.UP*.5,p+Vector3.UP):
				Audio.emit(live.field,'trail.vent',base,.65)
			ball.visible=true
		var charge:float=(t+1.2)/1.2
		ball.position=Vector3.UP*(.08+.23*charge)
		ball.scale=Vector3(1.5,1,1.5)*(.4+charge*.6)
		v.glow.light_energy+=charge*(3.0+sin(t*22.0))
		return
	ball.scale=Vector3.ONE
	var axis:=Vector3(SIDES[v.turn])
	# Sweep the whole projectile volume even when a frame was missed.
	t=minf(t,1.0)
	var steps:=maxi(1,ceili((t-v.progress)*48))
	for i in range(1,steps+1):
		var q:=base+_arc(axis,lerpf(v.progress,t,float(i)/steps))
		if not _clear(live,q) or not live.unobstructed(ball.global_position,q):
			_rest(v,live.clock)
			return
		ball.global_position=q
		var body:=p+Vector3.UP*clampf(q.y-p.y,.26,1.42)
		if q.distance_squared_to(body)<.49*.49 and live.unobstructed(q,body):
			live.damage(5,'Lava burst',q,true)
			_rest(v,live.clock)
			return
	if t>=1.0:
		_rest(v,live.clock)
		return
	v.glow.position=ball.position
	v.progress=t

func _span(live,c:Vector3i) -> bool:
	if not _loaded(live,c.x,c.z): return false
	for y in range(c.y+1,c.y+4):
		if live.world.get_block_world(c.x,y,c.z)!=B.AIR: return false
	return live.world.get_block_world(c.x,c.y+4,c.z)==B.STONE

func _intact(live,c:Vector3i) -> bool:
	if not _stone(live,c): return false
	var face:Vector3i=webs[c].get_meta('face')
	for cell in webs[c].get_meta('anchors'):
		if not _span(live,cell): return false
		if face!=Vector3i.ZERO and not _backing(live,cell+face): return false
	return true

func _backing(live,w:Vector3i) -> bool:
	return _loaded(live,w.x,w.z) and live.world.get_block_world(w.x,w.y+3,w.z)==B.STONE

func _web(live,c:Vector3i,roll:int):
	if webs.has(c) or webs.size()>=10 or not _natural(live,c) or not _span(live,c): return
	for other in webs:
		if c.distance_squared_to(other)<10: return
	var batch:=preload('res://scripts/vault_decay.gd').new()
	batch.rng.seed=hash([roll,c])
	var anchors:=[c]
	var axis:Vector3i=SIDES[roll%4]
	var face:=Vector3i.ZERO
	var form:=batch.SWAG
	# Hunt for a sheltered side rather than hanging every sheet across the path.
	for i in 4:
		var wall:Vector3i=SIDES[(roll+i)%4]
		if _backing(live,c+wall):
			face=wall
			axis=Vector3i(wall.z,0,-wall.x)*(1 if roll%3 else -1)
			form=batch.SHEET
			break
	for j in range(1,4):
		var next:=c+axis*j
		if not _span(live,next): break
		if form==batch.SHEET and not _backing(live,next+face): break
		anchors.append(next)
	var offset:=Vector3(face)*.35
	var a:=offset-Vector3(axis)*.47
	var b:=offset+Vector3(axis)*(anchors.size()-.53)
	if anchors.size()==1:
		form=batch.FAN
		b-=offset*2
	elif form==batch.SWAG:
		# Stagger the two ends so the drape reads even from down the tunnel.
		var skew:=Vector3(axis.z,0,-axis.x)*.37
		a+=skew
		b-=skew
	batch._web(a,b,3.99,2.86 if form!=batch.SWAG else 2.04,form)
	if not silk_cube:
		silk_cube=BoxMesh.new()
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		silk_cube.material=mat
	var root:=Node3D.new()
	live.add_child(root)
	root.position=Vector3(c)+Vector3(.5,0,.5)
	root.set_meta('anchors',anchors)
	root.set_meta('face',face)
	root.set_meta('weave',form)
	root.set_meta('occupied',batch.occupied)
	batch._mount(root,silk_cube,'CaveSilk',Vector3(-.5,0,-.5))
	webs[c]=root

func tick(live,p:Vector3):
	if p.y>26 and pools.is_empty() and webs.is_empty(): return
	if live.clock>=next_scan:
		next_scan=live.clock+.6
		for c in webs.keys():
			if Vector3(c).distance_squared_to(p)>256 or not _intact(live,c):
				webs[c].queue_free()
				webs.erase(c)
		_scan(live,p)
	for c in pools.keys():
		var v:Dictionary=pools[c]
		var valid:bool=v.root.position.distance_squared_to(p)<17*17
		for cell in v.tiles:
			if not _stone(live,cell):
				valid=false
				break
		if not valid:
			v.root.hide()
			v.root.queue_free()
			pools.erase(c)
			continue
		_erupt(live,v,p)
		if live.clock>=v.get("safe_until",0.0) and p.y>=c.y-.08 and p.y<c.y+.12 and v.tiles.has(Vector3i(floori(p.x),c.y,floori(p.z))):
			live.damage(6,'Molten lava',Vector3.INF,true)
