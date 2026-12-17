# Derive PBR normal + roughness from a photoreal dirt albedo (the ComfyUI-generated
# JuggSDXL tile) using Blender's Cycles bake. Albedo itself is just the photo (copied
# separately). Headless:
#   "...blender.exe" -b -P tests/bake_dirt_from_photo.py -- <photo.png>
import bpy, os, sys

OUT = r"C:/Users/Mike6/source/voxelgodot/assets/textures/pbr/"
# arg after '--' is the source photo path
src = None
if "--" in sys.argv:
    tail = sys.argv[sys.argv.index("--") + 1:]
    if tail:
        src = tail[0]
if not src or not os.path.exists(src):
    raise SystemExit("PHOTO_NOT_FOUND " + str(src))

RES = 1024
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 1

bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
obj = bpy.context.view_layer.objects.active
bpy.ops.object.select_all(action='DESELECT')
obj.select_set(True)
bpy.context.view_layer.objects.active = obj

mat = bpy.data.materials.new("dirt_from_photo")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
out = nt.nodes.new('ShaderNodeOutputMaterial'); out.location = (700, 0)
bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.location = (420, 0)
bsdf.inputs['Metallic'].default_value = 0.0
nt.links.new(bsdf.outputs[0], out.inputs['Surface'])

uv = nt.nodes.new('ShaderNodeUVMap'); uv.location = (-900, 0)
uv.uv_map = "UVMap"

# source photo (used as height + for a roughness variation reference)
img_node = nt.nodes.new('ShaderNodeTexImage'); img_node.location = (-650, 100)
img_node.image = bpy.data.images.load(src)
nt.links.new(uv.outputs['UV'], img_node.inputs['Vector'])

# luminance of photo -> height
lum = nt.nodes.new('ShaderNodeRGBToBW'); lum.location = (-400, 120)
nt.links.new(img_node.outputs['Color'], lum.inputs['Color'])

# high-pass of the photo's luminance = true micro-relief (pebble/grain edges),
# not the broad color variation that made the first bake look flat.
blur = nt.nodes.new('ShaderNodeBlur'); blur.location = (-400, -120)
try:
    blur.inputs['x'].default_value = 6
    blur.inputs['y'].default_value = 6
except Exception:
    blur.inputs[1].default_value = 6; blur.inputs[2].default_value = 6
nt.links.new(lum.outputs['Val'], blur.inputs['Image'] if 'Image' in blur.inputs else blur.inputs[0])

hp = nt.nodes.new('ShaderNodeMath'); hp.operation = 'SUBTRACT'; hp.location = (-180, -60)
nt.links.new(lum.outputs['Val'], hp.inputs[0])
nt.links.new(blur.outputs['Color'] if 'Color' in blur.outputs else blur.outputs[0], hp.inputs[1])

gain = nt.nodes.new('ShaderNodeMath'); gain.operation = 'MULTIPLY'; gain.location = (-20, -60)
gain.inputs[1].default_value = 1.6
nt.links.new(hp.outputs['Value'], gain.inputs[0])

hp_mid = nt.nodes.new('ShaderNodeMath'); hp_mid.operation = 'ADD'; hp_mid.use_clamp = True; hp_mid.location = (140, -60)
hp_mid.inputs[1].default_value = 0.5
nt.links.new(gain.outputs['Value'], hp_mid.inputs[0])

# macro bump from broad luminance (soft clumps) chained into fine high-pass relief
bump_macro = nt.nodes.new('ShaderNodeBump'); bump_macro.location = (60, -160)
bump_macro.inputs['Strength'].default_value = 0.12
bump_macro.inputs['Distance'].default_value = 0.02
nt.links.new(blur.outputs['Color'] if 'Color' in blur.outputs else blur.outputs[0], bump_macro.inputs['Height'])

bump_fine = nt.nodes.new('ShaderNodeBump'); bump_fine.location = (240, -160)
bump_fine.inputs['Strength'].default_value = 0.55
bump_fine.inputs['Distance'].default_value = 0.05
nt.links.new(hp_mid.outputs['Value'], bump_fine.inputs['Height'])
nt.links.new(bump_macro.outputs['Normal'], bump_fine.inputs['Normal'])
nt.links.new(bump_fine.outputs['Normal'], bsdf.inputs['Normal'])

# roughness: mostly matte, glossy flecks where the photo is dark/shiny
ramp_r = nt.nodes.new('ShaderNodeValToRGB'); ramp_r.location = (60, 320)
ramp_r.color_ramp.elements[0].position = 0.0
ramp_r.color_ramp.elements[0].color = (0.55, 0.55, 0.55, 1)
ramp_r.color_ramp.elements[1].position = 1.0
ramp_r.color_ramp.elements[1].color = (0.92, 0.92, 0.92, 1)
nt.links.new(lum.outputs['Val'], ramp_r.inputs['Fac'])
nt.links.new(ramp_r.outputs['Color'], bsdf.inputs['Roughness'])

obj.data.materials.append(mat)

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
bake('NORMAL', OUT + "dirt_normal.png")
bake('ROUGHNESS', OUT + "dirt_rough.png")
print("BLENDER_PHOTO_DERIVED_OK", OUT)
