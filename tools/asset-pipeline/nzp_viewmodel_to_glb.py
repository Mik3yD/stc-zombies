"""Bake an NZ:P viewmodel (arms + gun) at one frame into a static mesh in camera space and export it as GLB.
Camera space: -Z forward, +Y up, +X right (same as a Godot Camera3D), in Blender units * SCALE.
Usage (frame 1 is the idle pose; open untrusted .blend files with --disable-autoexec):
  blender -b --disable-autoexec <nzp>/source/models/weapons/m1911/v_colt/mesh.blend \\
    --python tools/asset-pipeline/nzp_viewmodel_to_glb.py -- v_colt assets/models/weapons/nzp/v_colt.glb 1
The skin is texture_0.png (or texture.png) next to mesh.blend."""
import bpy, sys, os
from mathutils import Matrix
argv = sys.argv[sys.argv.index("--")+1:]
name, out, frame = argv[0], argv[1], int(argv[2])
SCALE = 0.01
d = os.path.dirname(bpy.data.filepath)
tex = os.path.join(d, "texture_0.png")
if not os.path.exists(tex): tex = os.path.join(d, "texture.png")
sc = bpy.context.scene
cam = sc.camera
def is_main(o):
    return (o.type == 'MESH' and o.visible_get() and any(m.type == 'ARMATURE' for m in o.modifiers)
            and any(mat and mat.node_tree and any(n.type == 'TEX_IMAGE' for n in mat.node_tree.nodes) for mat in o.data.materials))
mains = [o for o in bpy.data.objects if is_main(o)]
assert len(mains) == 1, [o.name for o in mains]
src = mains[0]
sc.frame_set(frame)
dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(src.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
# camera-local -> blender coords that the glTF exporter (Z-up -> Y-up) turns back into camera-local
conv = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
me.transform(Matrix.Scale(SCALE, 4) @ conv @ cam.matrix_world.inverted() @ src.matrix_world)
# camera-space bounds: c = (b.x, b.z, -b.y)
cs = [(v.co.x, v.co.z, -v.co.y) for v in me.vertices]
print("BOUNDS", name, "x", round(min(c[0] for c in cs),3), round(max(c[0] for c in cs),3),
      "y", round(min(c[1] for c in cs),3), round(max(c[1] for c in cs),3),
      "z", round(min(c[2] for c in cs),3), round(max(c[2] for c in cs),3), "lens", cam.data.lens, "angle_deg", round(cam.data.angle*57.2958,1))
mat = bpy.data.materials.new(name)
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
ti = nt.nodes.new('ShaderNodeTexImage'); ti.image = bpy.data.images.load(tex); ti.interpolation = 'Closest'
nt.links.new(ti.outputs['Color'], bsdf.inputs['Base Color'])
bsdf.inputs['Roughness'].default_value = 0.8
me.materials.clear(); me.materials.append(mat)
for p in me.polygons: p.material_index = 0
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
ob = bpy.data.objects.new(name, me)
sc.collection.objects.link(ob)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False, export_animations=False, export_skins=False, export_morph=False)
print("WROTE", out)
