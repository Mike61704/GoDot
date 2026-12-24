extends Node3D
## A black-tipped reef hunter, nose toward -Z. Dimensions in sixteenths.
const Kit = preload('res://scripts/nature48.gd')
const BACK := '294052'
const FLANK := '607e91'
const BELLY := 'd5e2de'
const TIP := '172537'
var tail:Node3D
var jaw:Node3D
var wake:Node3D
var spine := Node3D.new()
var beat := 0.0
var hitboxes := {}

# Nature48 bakes relative to the bottom centre; restore the joint's origin.
func _mesh(kit,part:String,hinge:=Vector3.ZERO) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = part
	pivot.position = hinge/16
	if part=='Wake': add_child(pivot)
	else: spine.add_child(pivot)
	var bounds := AABB(kit.parts[0][0],Vector3.ZERO)
	var boxes:Array[AABB] = []
	for box in kit.parts:
		var shape := AABB(box[0]-box[1]*.5,box[1])
		bounds = bounds.merge(shape)
		boxes.append(AABB(shape.position/16,shape.size/16).grow(.10))
	if part!='Wake': hitboxes[pivot] = boxes
	var mesh := MeshInstance3D.new()
	mesh.mesh = kit.bake()
	mesh.position = Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)/16
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mesh)
	return pivot

# Use the painted voxels in joint space, not the empty corners of a single
# bounding box enclosing the entire tail, fins, jaws and wake.
func contact(cam:Camera3D,reach:float) -> float:
	var nearest := INF
	for pivot:Node3D in hitboxes:
		var view := pivot.global_transform.affine_inverse()*cam.global_transform
		for box:AABB in hitboxes[pivot]:
			var point = box.intersects_ray(view.origin,-view.basis.z)
			if point!=null: nearest = minf(nearest,view.origin.distance_to(point))
	return nearest if nearest<reach else INF

func _init():
	name = 'SeaShark'
	add_child(spine)
	var b := Kit.new()
	# Streamlined trunk with a broken boundary between slate and ivory.
	b.box(Vector3(0,0,-2),16,10,24,FLANK)
	b.box(Vector3(0,4,-2),14,5,23,BACK)
	b.box(Vector3(0,6,0),10,2,18,'334f63')
	b.box(Vector3(0,-5,-3),14,5,23,BELLY)
	b.box(Vector3(0,0,11),12,10,7,FLANK)
	b.box(Vector3(0,3,11),10,5,7,BACK)
	b.box(Vector3(0,-4,11),10,4,7,'b6cfcf')
	# Blunt snout, dark mouth lining and interlocking rows of teeth.
	b.box(Vector3(0,2,-16),14,6,7,FLANK)
	b.box(Vector3(0,4,-15),12,3,7,BACK)
	b.box(Vector3(0,1,-20),11,3,4,'7291a2')
	b.box(Vector3(0,2.7,-19.1),9,1.2,3.3,'4c697f')
	b.box(Vector3(0,-.7,-19),13,1.5,5.84,BELLY)
	b.box(Vector3(0,-1.4,-18.5),12,1.2,6.68,'872c38')
	b.box(Vector3(0,-4,-15.6),11,5,4,'361324')
	var lower := Kit.new()
	lower.box(Vector3(0,-1,-3.5),12,3,9,BELLY)
	lower.box(Vector3(0,.6,-3.5),11,1,8,'aa4b55')
	lower.box(Vector3(0,1,-3),9,1.6,5,'711e35')
	for i in 5:
		var x := i*2.1-4.2
		b.box(Vector3(x,-2.2,-21.6),1.6,1.5,1,'fff4d8')
		b.box(Vector3(x,-3,-21.6),.75,1+i%2*.55,1,'fff4d8')
		lower.box(Vector3(x,1.35,-7.1),1.4,1.6,1,'fffaec')
		lower.box(Vector3(x,2.1,-7.1),.6,1,1,'fffaec')
	for s in [-1,1]:
		b.box(Vector3(4.6*s,.35,-22),1,.54,.35,TIP)
		b.box(Vector3(6.6*s,2.3,-18.5),1.9,2.2,3.2,'0c1523')
		b.box(Vector3(6.4*s,3.7,-18.3),2.9,1.3,3.9,BACK)
		b.box(Vector3(5.7*s,3.2,-20),1.65,.9,1.3,BACK)
		b.box(Vector3(7.12*s,2.55,-20.1),.6,.59,.35,'e8f8ed')
		b.box(Vector3(5.4*s,-3.25,-16.9),1.3,4,3.5,'732136')
		lower.box(Vector3(5.27*s,1.45,-2),1,2.5,5,'8f3542')
		for i in 3:
			b.box(Vector3(8*s,.5,-11+i*2),.45,5-i*.7,.9,'293d50')
			b.box(Vector3(s*5.8,-2.25,-16-i*1.5),1,1.55,.84,'fff4d8')
			lower.box(Vector3(s*5,1.5,-2-i*1.6),1,1.5,.9,'fff4d8')
		# Swept pectoral fins and a pale flash along the lateral line.
		b.box(Vector3(8*s,-2,3),.36,1,11,'96b4c3')
		for i in 5:
			b.box(Vector3((8+i*2)*s,-2-i*.55,-4+i*1.7),3,2,9-i*1.5,TIP if i==4 else BACK)
	# Broad single sail, raked back at the tip.
	for i in 8:
		var width := 4.6-i*.43
		b.box(Vector3(0,7+i*2,i*.79),width,2.1,16-i*1.88,TIP if i>5 else BACK)
		if i<5: b.box(Vector3(0,7+i*2,i*1.73-7.8),width+.18,2,.85,'496475')
	_mesh(b,'Body')
	jaw = _mesh(lower,'Jaw',Vector3(0,-4.7,-13))
	var fin := Kit.new()
	fin.box(Vector3(0,0,4),7,7,11,FLANK)
	fin.box(Vector3(0,3,4),6,2,10,BACK)
	for i in 6:
		fin.box(Vector3(0,i*2.1,9+i*1.1),2.6,2.6,7-i*.94,TIP if i>3 else BACK)
		if i<4: fin.box(Vector3(0,-i*2,9+i),2.6,2.6,6-i,FLANK)
	tail = _mesh(fin,'Tail',Vector3(0,0,13))
	var foam := Kit.new()
	for s in [-1,1]:
		for i in 8:
			foam.box(Vector3((4+i*1.55)*s,.4*(i%3),i*5-9),1.45,.54,3+i%2,'ecffff' if i%3 else '90ced9')
	wake = _mesh(foam,'Wake')

func swim(dt:float,speed:float,gape:float,surface:float):
	beat += dt*(6.5+speed*1.45)
	spine.rotation.x = move_toward(spine.rotation.x,.24*gape,dt*3)
	spine.rotation.z = .045*cos(beat*.5)*(1-gape)
	tail.rotation.y = .48*sin(beat)
	jaw.rotation.x = move_toward(jaw.rotation.x,-.69*gape,dt*13)
	wake.visible = position.y>surface-.64
	if wake.visible:
		wake.position.y = surface-position.y+.025
		wake.scale.x = 1+.13*sin(beat)
		wake.scale.z = 1+.11*cos(beat)
