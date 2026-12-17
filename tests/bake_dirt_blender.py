# Author a REAL procedural dirt material in Blender and bake PBR maps to 1K PNGs.
# Headless:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P this.py
#
# Emits (overwriting the weak sine placeholders):
#   assets/textures/pbr/dirt_albedo.png   (DIFFUSE color-only bake, unlit)
#   assets/textures/pbr/dirt_normal.png   (tangent-space NORMAL bake, OpenGL green-up)
#   assets/textures/pbr/dirt_rough.png    (ROUGHNESS bake)
#
# Note: voxel block faces draw each atlas tile ONCE (neighbors are different
# textures), so this material does NOT need to tile seamlessly -- we want
# maximum real-looking detail, not wrap continuity.
import bpy, os

OUT = r"C:/Users/Mike6/source/voxelgodot/assets/textures/pbr/"
RES = 1024

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 1   # color/normal/roughness bakes are direct, not light-sampled
try:
    prefs = bpy.context.preferences.addons['cycles'].preferences
    prefs.compute_device_type = 'NONE'
except Exception:
    pass

# ---- one UV'd quad (Generated coords give the procedural variation) ----
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
obj = bpy.context.view_layer.objects.active
bpy.ops.object.select_all(action='DESELECT')
obj.select_set(True)
bpy.context.view_layer.objects.active = obj

mat = bpy.data.materials.new("dirt")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
out = nt.nodes.new('ShaderNodeOutputMaterial'); out.location = (900, 0)
bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.location = (600, 0)
bsdf.inputs['Metallic'].default_value = 0.0
nt.links.new(bsdf.outputs[0], out.inputs['Surface'])

# ---- layered dirt color: broad noise + voronoi grit, mapped to earthy browns ----
noise_big = nt.nodes.new('ShaderNodeTexNoise'); noise_big.location = (-600, 200)
noise_big.inputs['Scale'].default_value = 7.0
noise_big.inputs['Detail'].default_value = 8.0
noise_big.inputs['Roughness'].default_value = 0.62

vor = nt.nodes.new('ShaderNodeTexVoronoi'); vor.location = (-600, -60)
vor.inputs['Scale'].default_value = 42.0

noise_fine = nt.nodes.new('ShaderNodeTexNoise'); noise_fine.location = (-600, -320)
noise_fine.inputs['Scale'].default_value = 120.0
noise_fine.inputs['Detail'].default_value = 6.0

# mix big noise + voronoi (for pebbles/clumps)
mix1 = nt.nodes.new('ShaderNodeMix'); mix1.data_type = 'FLOAT'
mix1.location = (-380, 120)
mix1.inputs['Factor'].default_value = 0.4
nt.links.new(noise_big.outputs['Fac'], mix1.inputs['A'])
nt.links.new(vor.outputs['Distance'], mix1.inputs['B'])

mix2 = nt.nodes.new('ShaderNodeMix'); mix2.data_type = 'FLOAT'
mix2.location = (-180, 60)
mix2.inputs['Factor'].default_value = 0.25
nt.links.new(mix1.outputs['Result'], mix2.inputs['A'])
nt.links.new(noise_fine.outputs['Fac'], mix2.inputs['B'])

# earthy brown ramp (dark soil -> mid -> dry highlight, cool shadow flecks)
ramp = nt.nodes.new('ShaderNodeValToRGB'); ramp.location = (60, 200)
ramp.color_ramp.interpolation = 'EASE'
cr = ramp.color_ramp.elements
cr[0].position = 0.0
cr[0].color = (0.030, 0.018, 0.010, 1)   # near-black wet crevice
cr[1].position = 1.0
cr[1].color = (0.300, 0.205, 0.115, 1)   # dry lighter brown
e1 = cr.new(0.35); e1.color = (0.085, 0.050, 0.028, 1)   # rich dark earth
e2 = cr.new(0.62); e2.color = (0.150, 0.092, 0.050, 1)   # mid soil brown
nt.links.new(mix2.outputs['Result'], ramp.inputs['Fac'])
nt.links.new(ramp.outputs['Color'], bsdf.inputs['Base Color'])

# ---- bump -> normal (grit relief), drives the NORMAL bake ----
bump = nt.nodes.new('ShaderNodeBump'); bump.location = (300, -260)
bump.inputs['Strength'].default_value = 0.45
bump.inputs['Distance'].default_value = 0.06
nt.links.new(mix2.outputs['Result'], bump.inputs['Height'])
# add extra fine-grain relief
noise_micro = nt.nodes.new('ShaderNodeTexNoise'); noise_micro.location = (100, -420)
noise_micro.inputs['Scale'].default_value = 320.0
noise_micro.inputs['Detail'].default_value = 4.0
bump2 = nt.nodes.new('ShaderNodeBump'); bump2.location = (480, -360)
bump2.inputs['Strength'].default_value = 0.25
bump2.inputs['Distance'].default_value = 0.02
nt.links.new(noise_micro.outputs['Fac'], bump2.inputs['Height'])
nt.links.new(bump.outputs['Normal'], bump2.inputs['Normal'])
nt.links.new(bump2.outputs['Normal'], bsdf.inputs['Normal'])

# ---- roughness: mostly matte with slightly shinier damp/wet flecks ----
ramp_r = nt.nodes.new('ShaderNodeValToRGB'); ramp_r.location = (300, -640)
ramp_r.color_ramp.elements[0].position = 0.0
ramp_r.color_ramp.elements[0].color = (0.62, 0.62, 0.62, 1)
ramp_r.color_ramp.elements[1].position = 1.0
ramp_r.color_ramp.elements[1].color = (0.95, 0.95, 0.95, 1)
nt.links.new(mix2.outputs['Result'], ramp_r.inputs['Fac'])
nt.links.new(ramp_r.outputs['Color'], bsdf.inputs['Roughness'])

obj.data.materials.append(mat)

# ---- bake helper ----
def bake(bake_type, filepath, extra=None):
    img = bpy.data.images.new(os.path.basename(filepath)[:-4], RES, RES, alpha=False)
    tex_node = nt.nodes.new('ShaderNodeTexImage')
    tex_node.image = img
    nt.nodes.active = tex_node
    for n in nt.nodes:
        n.select = (n == tex_node)
    kwargs = dict(type=bake_type, margin=8, use_selected_to_active=False)
    if extra:
        kwargs.update(extra)
    bpy.ops.object.bake(**kwargs)
    img.filepath_raw = filepath
    img.file_format = 'PNG'
    img.save()
    nt.nodes.remove(tex_node)
    bpy.data.images.remove(img)
    print("BAKED", filepath)

os.makedirs(OUT, exist_ok=True)
bake('DIFFUSE', OUT + "dirt_albedo.png", extra={'pass_filter': {'COLOR'}})
bake('NORMAL',  OUT + "dirt_normal.png")
bake('ROUGHNESS', OUT + "dirt_rough.png")
print("BLENDER_DIRT_BAKE_OK", OUT)
