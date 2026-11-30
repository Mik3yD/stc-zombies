"""Bake an NZ:P viewmodel (arms + gun) at one frame into a static mesh in camera space and export it as GLB.
Camera space: -Z forward, +Y up, +X right (same as a Godot Camera3D), in Blender units * SCALE.
Usage (frame 1 is the idle pose; open untrusted .blend files with --disable-autoexec):
  blender -b --disable-autoexec <nzp>/source/models/weapons/m1911/v_colt/mesh.blend \\
    --python tools/asset-pipeline/nzp_viewmodel_to_glb.py -- v_colt assets/models/weapons/nzp/v_colt.glb 1 anim flipv
Flags: "anim" keeps the rig and its animation (the v_*.glb the game uses); "gun" makes the arm-free,
side-on Mystery Box model (g_*.glb); without either it bakes one static frame. v_colt needs "flipv".
The skin is texture_0.png (or texture.png) next to mesh.blend."""
import bpy, sys, os
from mathutils import Matrix
argv = sys.argv[sys.argv.index("--")+1:]
name, out, frame = argv[0], argv[1], int(argv[2])
flags = argv[3:]  # "gun": gun only, for the Mystery Box; "flipv": the UVs were laid out for an upside-down skin (v_colt)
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
if "flipv" in flags:
    for layer in me.uv_layers:
        for d_ in layer.data:
            d_.uv.y = 1.0 - d_.uv.y
if "gun" in flags:
    # Gun only, for the Mystery Box: drop the arms (mesh islands textured from the sleeve and
    # hand area at the top-left of the atlas), then lay the gun on its side: barrel along +X,
    # top along +Y, centred, 1 unit long.
    import bmesh, numpy as np
    bm = bmesh.new(); bm.from_mesh(me)
    uv = bm.loops.layers.uv.active
    seen, arm_faces = set(), []
    for f in bm.faces:
        if f.index in seen: continue
        island, stack = [], [f]
        seen.add(f.index)
        while stack:
            g = stack.pop(); island.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index); stack.append(h)
        uvs = [l[uv].uv for g in island for l in g.loops]
        u = sum(p.x for p in uvs) / len(uvs); v_img = 1.0 - sum(p.y for p in uvs) / len(uvs)
        if v_img < 0.47 and u < 0.8:
            arm_faces += island
    bmesh.ops.delete(bm, geom=arm_faces, context='FACES')
    # Drop loose props parked away from the gun (a speedloader, a spare shell): small islands
    # (under a tenth of the faces) whose centre is outside the bulk of the gun (5th-95th
    # percentile of all vertices, grown by a quarter of its size).
    bm.faces.ensure_lookup_table()
    seen, islands = set(), []
    for f in bm.faces:
        if f.index in seen: continue
        island, stack = [], [f]
        seen.add(f.index)
        while stack:
            g = stack.pop(); island.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index); stack.append(h)
        islands.append(island)
    def bounds(isl):
        pts = np.array([tuple(v.co) for g in isl for v in g.verts])
        return pts.min(0), pts.max(0)
    allv = np.array([tuple(v.co) for v in bm.verts])
    lo, hi = np.percentile(allv, 5, 0), np.percentile(allv, 95, 0)
    grow = (hi - lo).max() / 4
    stray = []
    for isl in islands:
        a, b = bounds(isl); mid_ = (a + b) / 2
        small = len(isl) < len(bm.faces) / 10
        if small and (np.any(mid_ < lo - grow) or np.any(mid_ > hi + grow)):
            stray += isl
    bmesh.ops.delete(bm, geom=stray, context='FACES')
    bm.to_mesh(me); bm.free()
    c = np.array([(v.co.x, v.co.z, -v.co.y) for v in me.vertices])
    mid = (c.min(0) + c.max(0)) / 2
    w, vecs = np.linalg.eigh(np.cov((c - mid).T))
    ax = vecs[:, np.argmax(w)]
    if ax[2] > 0: ax = -ax                       # barrel points away from the camera
    up = np.array([0.0, 1.0, 0.0]); up = up - ax * up.dot(ax); up /= np.linalg.norm(up)
    side = np.cross(ax, up)
    local = np.stack([(c - mid) @ ax, (c - mid) @ up, (c - mid) @ side], 1)
    local -= (local.min(0) + local.max(0)) / 2
    local /= np.ptp(local[:, 0])
    for v, p in zip(me.vertices, local):
        v.co = (p[0], -p[2], p[1])               # glTF export turns this back into (x, y, z)
    me.update()
    print("GUN", name, "faces", len(me.polygons), "size", np.round(np.ptp(local, 0), 3))
mat = bpy.data.materials.new(name)
if "anim" in flags:
    # Animated: keep the mesh, its rig and the rig's action ("anim", sampled at 10 fps so the
    # NZ:P frame N, counted from 0, is at N / 10 s). A "Root" node moves it all into camera
    # space and an empty "Sight" marks the front sight in the resting pose (frame `frame`).
    import numpy as np
    c = np.array([(v.co.x, v.co.z, -v.co.y) for v in me.vertices])
    cut = c[:, 2].min() + np.ptp(c[:, 2]) * 0.1
    front = c[c[:, 2] <= cut]
    sight = front[np.argmax(front[:, 1])]
    to_cam = Matrix.Scale(SCALE, 4) @ conv @ cam.matrix_world.inverted()
    if "flipv" in flags:
        for layer in src.data.uv_layers:
            for d_ in layer.data:
                d_.uv.y = 1.0 - d_.uv.y
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    ti = nt.nodes.new('ShaderNodeTexImage'); ti.image = bpy.data.images.load(tex); ti.interpolation = 'Closest'
    nt.links.new(ti.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.8
    src.data.materials.clear(); src.data.materials.append(mat)
    for p in src.data.polygons: p.material_index = 0
    for m in list(src.modifiers):
        if m.type != 'ARMATURE': src.modifiers.remove(m)
    rigs = {m.object for m in src.modifiers if m.type == 'ARMATURE' and m.object}
    keep = {src} | rigs
    for o in list(keep):
        p = o.parent
        while p: keep.add(p); p = p.parent
    for o in list(bpy.data.objects):
        if o not in keep: bpy.data.objects.remove(o)
    bpy.data.meshes.remove(me)
    root = bpy.data.objects.new("Root", None); sc.collection.objects.link(root)
    root.matrix_world = to_cam
    for o in keep:
        if o.parent is None:
            o.parent = root; o.matrix_parent_inverse = Matrix.Identity(4)
    marker = bpy.data.objects.new("Sight", None); sc.collection.objects.link(marker)
    marker.location = (sight[0], -sight[2], sight[1])
    for r in rigs:
        act = r.animation_data.action
        act.name = "anim"
        sc.frame_start, sc.frame_end = int(act.frame_range[0]), int(act.frame_range[1])
        print("ANIM", name, "rig", r.name, "frames", tuple(act.frame_range), "sight", np.round(sight, 4))
    sc.render.fps, sc.render.fps_base = 10, 1.0
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=False, export_animations=True,
                              export_animation_mode='ACTIVE_ACTIONS', export_force_sampling=True,
                              export_skins=True, export_morph=False, export_apply=False)
    print("WROTE", out)
    sys.exit(0)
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
