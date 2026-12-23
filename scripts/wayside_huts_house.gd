extends 'res://scripts/village_homes.gd'
## The show face and steps point down local +Z. Base is the meadow, deck at +1.
const Builder = preload('res://scripts/bastion.gd')
const WAYHOUSE = 'Lantern wayhouse'
static var frames := {}
var wayhouse := false

func build() -> void:
	name = 'WaysideHut'
	if not frames.has(wayhouse): frames[wayhouse] = _frame()
	var shell := MeshInstance3D.new()
	shell.mesh = frames[wayhouse]
	add_child(shell)
	collider(self,Vector3(0,0,0),Vector3(5,2,5))
	for s in [-1,1]:
		collider(self,Vector3(s*2.32,2.5,0),Vector3(.36,3,5))
		collider(self,Vector3(s*1.62,2.5,2.32),Vector3(1.76,3,.36))
		prop(872,Vector3(s*1.58,2.1,2.5))
		prop(872,Vector3(s*2.48,2.1,0),s*PI/2)
		prop(872,Vector3(s*2.13,2.1,0),-s*PI/2)
	collider(self,Vector3(0,2.5,-2.32),Vector3(5,3,.36))
	collider(self,Vector3(0,3.65,2.32),Vector3(1.6,.7,.36))
	Kit.threshold(self,Vector3(0,0,3),1,2,802,1)
	Kit.roof(self,Vector3.ZERO,3,4,839 if wayhouse else 829,877 if wayhouse else 876)
	prop(894,Vector3(0,6.1,-1.75))
	prop(734,Vector3(0,1,-1.67),0,true)
	lamp(Vector3(0,1.73,-.98),2,5)
	prop(735,Vector3(-.92,1.81,2.78))
	lamp(Vector3(-.92,2.96,3.04),1.4,4)
	prop(1152,Vector3(-1.54,1,-.54),0,true)
	prop(527,Vector3(0,1.01,.7))
	if wayhouse:
		prop(1156,Vector3(1.56,1,-.47),-PI/2,true)
		prop(1163,Vector3(1.37,1,1.13),0,true)
		prop(1160,Vector3(-1.58,1,1.27),PI/2,true)
		prop(1085,Vector3(1.94,0,3.36),0,true)
		prop(1060,Vector3(-1.83,0,3.65))
		prop(1068,Vector3(-2.83,0,3.4))
		prop(1088,Vector3(-1.42,0,2.94))
	else:
		prop(1155,Vector3(1.58,1,-1.15),-PI/2,true)
		prop(931,Vector3(1.6,1,.82),-PI/2,true)
		prop(1155,Vector3(-1.94,0,3.35),0,true)
		prop(1010,Vector3(-2.83,0,3.32))
		collider(self,Vector3(1.83,.39,3.47),Vector3(.74,.78,.74))
	prop(1005,Vector3(2.68,0,3.82))
	for body in find_children('*','StaticBody3D',true,false):
		body.set_collision_layer_value(19,true)

# Bake wood courses, worn plank edges and irregular masonry together; the actual
# shingles, stair treads, casements and fittings come from the building catalog.
func _frame() -> Mesh:
	var b := Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := ['82776b','988775','726962','887e73','a3917b']
	var boards := ['ae7546','a66a3e','9c623e','ac7045','b0784a']
	b.box(Vector3(0,-.06,0),Vector3(4.86,1.88,4.86),'584b41')
	if not wayhouse: _axe_block(b)
	for i in 12:
		b.box(Vector3((i-5.5)*.416, .93,0),Vector3(.41,.14,5),boards[i%5])
	for s in [-1,1]:
		for row in 6:
			for j in 7:
				var at := Vector3((j-3)*.71,row*.31-.84,s*2.32)
				b.box(at,Vector3(.7,.30,.34),stone[(j*2+row)%5])
				b.box(Vector3(at.z,at.y,at.x),Vector3(.32,.29,.7),stone[(j+row*3)%5])
		for z in [-2.32,2.32]:
			b.box(Vector3(s*2.32,2.5,z),Vector3(.39,3,.39),'563324')
		b.box(Vector3(s*2.32,2.5,0),Vector3(.23,3,4.5),'593724')
		b.box(Vector3(s*1.53,2.5,2.32),Vector3(1.43,3,.23),'593724')
		for i in 10:
			var y := 1.15+.3*i
			b.box(Vector3(s*2.32,y,0),Vector3(.29,.292,4.5),'ddc599' if wayhouse else boards[i%5])
			b.box(Vector3(s*1.53,y,2.32),Vector3(1.43,.292,.29),'ecd4ae' if wayhouse else boards[(i+1)%5])
			b.box(Vector3(s*1.03,y,2.47),Vector3(.048,.048,.025),'644429')
		for z in [-.62,.62]:
			b.box(Vector3(s*2.32,2.5,z),Vector3(.4,3,.15),'64452b')
		b.box(Vector3(s*2.32,2,0),Vector3(.75,.13,1.5),'815534')
		# Damp moss follows the low joints, thicker by the jamb than the sill.
		for i in 8:
			var at := Vector3(s*(1.13+i*.17),.25+.29*(i%3),2.495)
			b.box(at,Vector3(.24,.06+.035*(i%3),.04),'667338' if i%3 else '798748')
		b.box(Vector3(s*.83,2.5,2.39),Vector3(.23,3,.39),'513121')
		b.box(Vector3(s*1.55,2,2.55),Vector3(1.2,.15,.39),'784528')
		for y in [1.12,3.85]:
			b.box(Vector3(s*2.32,y,0),Vector3(.38,.24,4.56),'633b26')
			b.box(Vector3(s*1.58,y,2.32),Vector3(1.37,.24,.38),'663c27')
	b.box(Vector3(0,3.65,2.32),Vector3(1.65,.7,.34),'5d3723')
	b.box(Vector3(0,2.5,-2.32),Vector3(4.62,3,.29),'ddbf92')
	for i in 16:
		b.box(Vector3(0,2.59+i*.235,-1.8),Vector3(1.12,.23,.62),stone[i%5])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .93
	b.surface.set_material(mat)
	b.surface.index()
	return b.surface.commit()

func _axe_block(b):
	var p := Vector3(1.83,0,3.47)
	b.box(p+Vector3(0,.36,0),Vector3(.69,.72,.69),'593423')
	b.box(p+Vector3(0,.75,0),Vector3(.64,.06,.64),'c49356')
	b.box(p+Vector3(0,.78,0),Vector3(.44,.025,.44),'dba969')
	for i in 7:
		b.box(p+Vector3(-.07+i*.11,1.02+i*.098,0),Vector3(.155,.128,.124),'c3813d')
	b.box(p+Vector3(-.07,.98,0),Vector3(.27,.29,.2),'41414a')
	b.box(p+Vector3(-.02,.845,0),Vector3(.37,.15,.145),'c6d5d8')
	for i in 5:
		b.box(p+Vector3(.16-i*.077,.789,.17),Vector3(.064,.044,.052),'ebbf7d',i*.73)
