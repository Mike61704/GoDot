extends SceneTree
## Probe the occupied palm, not the often much larger model bounds.
const PALM := AABB(Vector3(-.040,-.046,-.038),Vector3(.083,.096,.079))

func _initialize() -> void:
	run.call_deferred()


func touches(part: MeshInstance3D, hand: Node3D) -> bool:
	var xf := hand.global_transform.affine_inverse() * part.global_transform
	if part.mesh is QuadMesh:
		var quad := part.mesh as QuadMesh
		var image := (quad.material as StandardMaterial3D).albedo_texture.get_image()
		if image.is_compressed(): image.decompress()
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x,y).a < .5: continue
				var uv := (Vector2(x,y)+Vector2(.5,.5))/Vector2(image.get_size())
				var point := Vector3(uv.x-.5,.5-uv.y,0)*quad.size.x
				if PALM.has_point(xf * point): return true
		return false
	var faces := part.mesh.get_faces()
	for i in range(0,faces.size(),3):
		var a := xf * faces[i]
		var b := xf * faces[i+1]
		var c := xf * faces[i+2]
		if PALM.has_point(a) or PALM.intersects_segment(a,b)!=null or PALM.intersects_segment(b,c)!=null or PALM.intersects_segment(c,a)!=null:
			return true
		for axis in [Vector3.UP,Vector3.RIGHT,Vector3.BACK]:
			var radius: Vector3 = axis*PALM.size*.5
			if Geometry3D.segment_intersects_triangle(-radius,radius,a,b,c)!=null: return true
	return false


func run() -> void:
	root.size = Vector2i(577,360)
	var cam := Camera3D.new()
	root.add_child(cam)
	var arm := ArmView.new()
	arm.setup()
	root.add_child(arm)
	var count := 0
	var misses := []
	for id in Items.catalog_ids():
		arm.set_held_item(id)
		arm.set_draw(false,0)
		if Items.is_block(id) and id != Blocks.Id.SAPLING:
			if arm._held.visible or arm._torch.visible: misses.append(id)
			continue
		count += 1
		var mount: Node3D = arm._torch if arm._torch.visible else arm._held
		if id in [206,552,554,555]:
			var tool := mount.get_child(0) as MeshInstance3D
			var box := tool.get_aabb()
			if tool.mesh is QuadMesh or (tool.transform * box).position.y > -.035:
				print("Shallow grip ",id," ",box," ",tool.transform)
				misses.append(id)
		if id == 592:
			var arch := mount.get_child(0) as MeshInstance3D
			for vertex in arch.mesh.get_faces():
				if cam.unproject_position(arch.to_global(vertex)).x >= root.size.x:
					print("Gate arch outside right edge")
					misses.append(id)
					break
		var found := false
		for part in mount.find_children("*","MeshInstance3D",true,false):
			if part.is_visible_in_tree() and touches(part,arm._hand):
				found = true
				break
		if not found: misses.append("%d %s" % [id,Items.item_name(id)])
		if count % 32 == 0: await process_frame
	if not misses.is_empty():
		print("HELD_CONTACT_FAIL ",misses.size(),"/",count," ",misses)
		quit(1)
		return
	print("HELD_CONTACT_OK mounts=",count)
	quit()
