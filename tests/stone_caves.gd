extends SceneTree
const B=Blocks.Id
const Decay=preload('res://scripts/vault_decay.gd')
const SIZE=Vector2i(640,360)
var sheet:Image
var cam:Camera3D
var w
var live
var caves
var found:={}
var samples:={}
var largest:=0
var changed:=false

func _initialize(): run.call_deferred()

func run():
	w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.setup()
	live=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	caves=live.deep_caves
	live.vaults.scan(live,Vector3(128,6,128))
	if DisplayServer.get_name()!='headless':
		root.size=SIZE
		sheet=Image.create(3*SIZE.x,2*SIZE.y,false,Image.FORMAT_RGB8)
		cam=Camera3D.new()
		w.add_child(cam)
		var light:=OmniLight3D.new()
		cam.add_child(light)
		light.light_color=Color('ffd2a5')
		light.omni_range=8
		light.light_energy=5
	for x in range(24,236,18):
		for z in range(24,236,18):
			var p:=Vector3(x,14,z)
			live.clock+=1
			caves.tick(live,p)
			assert(caves.webs.size()<=10)
			for c in caves.webs.keys():
				var web:Node3D=caves.webs[c]
				var kind:int=web.get_meta('weave')
				var key:int=kind+(3 if web.get_meta('occupied') else 0)
				var anchors:Array=web.get_meta('anchors')
				var parts:int=web.get_node('CaveSilk').multimesh.instance_count
				assert(parts<=110 and web.get_child_count()==1)
				largest=maxi(largest,anchors.size())
				samples[key]=samples.get(key,0)+1
				if not changed and anchors.size()>=3:
					var last:Vector3i=anchors.back()+Vector3i.UP*4
					var rd:Dictionary=w.regions[Vector2i.ZERO]
					WorldGen.set_block(rd,last.x,last.y,last.z,B.AIR)
					assert(not caves._intact(live,c))
					WorldGen.set_block(rd,last.x,last.y,last.z,B.STONE)
					assert(caves._intact(live,c))
					changed=true
				if found.has(key) or (kind==Decay.SHEET and anchors.size()<3): continue
				var target:=Vector3(c)+Vector3(.5,2.69,.5)+Vector3(anchors.back()-c)*.5
				for side in caves.SIDES:
					if anchors.size()>1 and Vector3(anchors.back()-c).dot(Vector3(side))!=0: continue
					var pos:Vector3=target+Vector3(side)*3.36+Vector3.DOWN*1.1
					var foot:=Vector3i(pos.floor())+Vector3i.DOWN
					if not caves._stone(live,foot) or not live.unobstructed(pos,target): continue
					if w.get_block_world(foot.x,foot.y+1,foot.z)!=B.AIR: continue
					found[key]=c
					print('SILK_SITE ',key,' ',c,' span=',anchors.size(),' eye=',pos)
					if cam: await capture(key,pos,target)
					break
			await process_frame
			if found.size()==6: break
		if found.size()==6: break
	print('SILK_SURVEY ',samples,' max=',largest)
	live.clock+=2
	caves.tick(live,Vector3(128,100,128))
	assert(caves.webs.is_empty())
	w.free()
	if found.size()!=6 or not changed:
		quit(1)
		return
	if sheet:
		var file:='res://artifacts/stone_silk.png'
		if OS.get_cmdline_user_args().has('--scratch'): file='user://stone_silk.png'
		assert(sheet.save_png(file)==OK)
		print('CAPTURE_OK ',file)
	print('STONE_CAVES_OK')
	quit()

func capture(key:int,pos:Vector3,target:Vector3):
	var terrain:=Node3D.new()
	w.add_child(terrain)
	var c:=Vector3i(target.floor())
	for x in range((c.x-8)>>4,((c.x+8)>>4)+1):
		for z in range((c.z-8)>>4,((c.z+8)>>4)+1):
			for y in range((c.y-4)>>4,((c.y+4)>>4)+1):
				if y<0: continue
				var chunk:=MeshInstance3D.new()
				chunk.mesh=Mesher.build_chunk_mesh(w.regions[Vector2i.ZERO],x,y,z)
				chunk.position=Vector3(x,y,z)*16
				terrain.add_child(chunk)
	cam.position=pos
	cam.look_at(target)
	for i in 4: await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(image,Rect2i(Vector2i.ZERO,SIZE),Vector2i(key%3,key/3)*SIZE)
	terrain.free()
