"""
STC Zombies - Stage 1: Theatre (spawn room) blockout
-----------------------------------------------------
Run in Blender: Scripting tab > Open this file > Run Script.
Re-running deletes and rebuilds the "STC_Theatre" collection only.

Scale: 1 Blender unit = 1 metre. Screen at Y=0, seats run toward +Y.
"AudLeft"/"AudRight" = left/right as seen by someone seated facing the screen.
Layout follows the seat map: 8 front rows (AA-HH, 24 seats) on a gentle
slope, a cross aisle with railing, then 12 stadium rows (A-L) with stair aisles. The top row (L) runs to the back wall.

Godot 4 import hints used in names:
  "-col"      -> mesh + auto static collision (floors, walls, ramps, steps)
  "-colonly"  -> invisible collision only (one box per seat row)
  "-convcol"  -> mesh + convex collision (loose ripped-out seat props)
  Empties PLAYER_SPAWN_*, ZOMBIE_SPAWN_*, BARRIER_*, DOOR_*, WALLBUY_* come
  through as Node3D markers you can hook scripts to.
"""

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

# ------------------------------------------------------------------ settings
SEAT_W = 0.56            # seat-to-seat spacing (m)
FRONT_ROWS = ["AA", "BB", "CC", "DD", "EE", "FF", "GG", "HH"]
FRONT_COLS = 24
FRONT_START_Y = 4.5      # first front platform starts here
FRONT_PITCH = 1.0        # row depth, front section
FRONT_RISE = 0.12        # height gain per front row
# Room size matches the theatre shell in the Godot game (inner wall faces).
ROOM_W = 19.6
ROOM_L = 28.3
ROOM_H = 10.0
SIDE_AISLE = (ROOM_W - 0.2 - FRONT_COLS * SEAT_W) / 2   # aisle each side of the front block
SIDE_FLAT_TO = 9.0       # side aisles stay flat (screen level) up to here, then ramp up

CROSS_Y0, CROSS_Y1 = 13.25, 15.75   # centred on the Cineplex door (game z = 14.5)
CROSS_Z = 1.6            # cross aisle floor height

REAR_PITCH = 1.05
REAR_RISE = 0.45
# Rear rows: list of (first_col, last_col) seat runs. Cols 0-23 line up with
# the front section. Cols 4-6 and 17-19 are left clear as stair aisles.
REAR_ROWS = {
    "A": [(9, 14)],                               # + wheelchair bays below
    "B": [(7, 16)],
    "C": [(7, 16)],
    "D": [(7, 16)],
    "E": [(7, 16)],
    "F": [(2, 3), (7, 16), (20, 21)],
    "G": [(2, 3), (8, 16), (20, 21)],
    "H": [(2, 3), (8, 15), (20, 21)],
    "I": [(2, 3), (9, 15), (20, 21)],
    "J": [(2, 3), (7, 16), (20, 21)],
    "K": [(2, 3), (7, 16), (20, 21)],
    "L": [(2, 3), (7, 16), (20, 21)],   # backs against the back wall
}
WHEELCHAIR_COLS = [7, 8, 15, 16]
# Stair aisles: 3 seat-widths (1.68 m) so zombies' navmesh fits through.
AISLES_X = [(-4.48, -2.80), (2.80, 4.48)]

HALF_W = ROOM_W / 2
TOP_Z = CROSS_Z + REAR_RISE * (len(REAR_ROWS) - 1)
# The projection booth's floor is this far above the top row, so its window looks out over the
# seats. Must match BOOTH_RAISE in scripts/level_builder.gd.
BOOTH_RAISE = 0.9

# Exit hallways (Mikey's sketch): a walled tunnel down each side, between the side wall and
# the F-J side seats, at cross-aisle height. Each one opens into the theatre at row E, runs
# past the back wall and opens up into a wider exit lobby behind the theatre.
HALL_X = 6.0             # |x| of the tunnel's inner wall (hallway side); tunnel runs to the side wall
HALL_WALL_T = 0.25       # inner wall thickness (it sits on the seat side of HALL_X)
HALL_Y0 = CROSS_Y1 + 4 * REAR_PITCH   # tunnel mouth, level with row E
HALL_H = 3.2             # tunnel ceiling height above the cross aisle
# Exit lobby behind the back wall (walls, exit door and barrier are built in level_builder.gd;
# the Blender copy is preview only and is not exported).
VEST_X0 = 3.0            # lobby runs from |x| = VEST_X0 to the side wall line
VEST_Y0 = ROOM_L + 0.4   # back of the theatre's back wall
VEST_Y1 = VEST_Y0 + 4.5

def col_x(c):
    return (c - (FRONT_COLS - 1) / 2) * SEAT_W

# ------------------------------------------------------------------ cleanup
ROOT_NAME = "STC_Theatre"
if ROOT_NAME in bpy.data.collections:
    root_old = bpy.data.collections[ROOT_NAME]
    def _purge(col):
        for ch in list(col.children):
            _purge(ch)
        for ob in list(col.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
        bpy.data.collections.remove(col)
    _purge(root_old)
    # drop leftover mesh/light data so names stay clean on re-run
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)
    for ld in list(bpy.data.lights):
        if ld.users == 0:
            bpy.data.lights.remove(ld)

root = bpy.data.collections.new(ROOT_NAME)
bpy.context.scene.collection.children.link(root)
COLS = {}
for n in ["Room", "Seating", "Details", "Gameplay", "Lights", "Cameras"]:
    c = bpy.data.collections.new(f"{ROOT_NAME}_{n}")
    root.children.link(c)
    COLS[n] = c

bpy.context.scene.unit_settings.system = "METRIC"
bpy.context.scene.unit_settings.scale_length = 1.0

# ------------------------------------------------------------------ materials
def mat(name, rgb, emit=0.0, rough=0.8, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = (*rgb, 1)   # viewport / workbench colour
    return m

M = {
    "wall":    mat("TH_Wall_Black",     (0.02, 0.02, 0.025)),
    "carpet":  mat("TH_Carpet_Navy",    (0.05, 0.07, 0.20)),
    "step":    mat("TH_Step_Concrete",  (0.18, 0.17, 0.16)),
    "seat":    mat("TH_Seat_Navy",      (0.06, 0.08, 0.16), rough=0.6),
    "seatarm": mat("TH_Seat_Arm",       (0.03, 0.03, 0.035), rough=0.4),
    "panel":   mat("TH_Panel_Beige",    (0.55, 0.48, 0.38)),
    "rail":    mat("TH_Rail_Metal",     (0.7, 0.7, 0.72), rough=0.3, metal=1.0),
    "led":     mat("TH_LED_Warm",       (1.0, 0.65, 0.25), emit=6),
    "star":    mat("TH_Star_Light",     (0.85, 0.9, 1.0), emit=10),
    "screen":  mat("TH_Screen",         (0.9, 0.9, 0.9), emit=0.6),
    "exit":    mat("TH_Exit_Red",       (1.0, 0.05, 0.03), emit=8),
    "wood":    mat("GP_Plank_Wood",     (0.42, 0.28, 0.15)),
    "frame":   mat("GP_Frame_Dark",     (0.12, 0.12, 0.12)),
    "door":    mat("GP_Door_Buyable",   (0.35, 0.05, 0.05)),
    "chalk":   mat("GP_Chalk",          (0.95, 0.95, 0.9), emit=0.5),
    "wheel":   mat("TH_Wheelchair_Bay", (0.1, 0.3, 0.8)),
}

# ------------------------------------------------------------------ helpers
def link(ob, col):
    col.objects.link(ob)
    return ob

def box_mesh(name, sx, sy, sz):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    return me

def box(name, size, center, material, col, rot=(0, 0, 0)):
    me = box_mesh(name, *size)
    me.materials.append(material)
    ob = bpy.data.objects.new(name, me)
    ob.location = center
    ob.rotation_euler = rot
    return link(ob, col)

def box_span(name, x0, x1, y0, y1, z0, z1, material, col):
    return box(name, (x1 - x0, y1 - y0, z1 - z0),
               ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), material, col)

def empty(name, loc, col, kind="PLAIN_AXES", size=0.4, rot=(0, 0, 0), parent=None):
    ob = bpy.data.objects.new(name, None)
    ob.empty_display_type = kind
    ob.empty_display_size = size
    ob.location = loc
    ob.rotation_euler = rot
    if parent:
        ob.parent = parent
    return link(ob, col)

def add_box_bm(bm, center, size, rot_x=0.0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    bmesh.ops.scale(bm, vec=size, verts=vs)
    if rot_x:
        bmesh.ops.rotate(bm, verts=vs, cent=(0, 0, 0),
                         matrix=Matrix.Rotation(rot_x, 3, "X"))
    bmesh.ops.translate(bm, vec=center, verts=vs)

# ------------------------------------------------------------------ seat mesh (detailed)
# Seat materials: 0 fabric, 1 plastic shell, 2 cupholder, 3 plaque, 4 step light
SEAT_MATS = ["seat", "seatarm", "cup", "plaque", "led", "foam"]
M["foam"] = mat("TH_Foam_Exposed", (0.78, 0.66, 0.36), rough=0.95)
M["cup"] = mat("TH_Cupholder", (0.10, 0.10, 0.11), rough=0.35)
M["plaque"] = mat("TH_Seat_Plaque", (0.75, 0.72, 0.62), rough=0.4, metal=0.6)
BACK_TILT = -0.25          # recline, radians
SEAT_HALF = 0.24           # half cushion width (arms fill the rest of 0.56)
LOW_POLY_SEATS = False     # True = 1-segment bevels, 8-sided cupholders (~3x fewer triangles)

def _merge(dst, src, mat_idx, smooth):
    vmap = {v: dst.verts.new(v.co) for v in src.verts}
    for f in src.faces:
        try:
            nf = dst.faces.new([vmap[v] for v in f.verts])
        except ValueError:
            continue
        nf.material_index = mat_idx
        nf.smooth = smooth

def rbox(bm, center, size, mat_idx, bevel=0.0, segs=2, rot_x=0.0, smooth=True):
    """Rounded box added to bm (bevelled in its own temp bmesh)."""
    if LOW_POLY_SEATS:
        segs = 1
    t = bmesh.new()
    bmesh.ops.create_cube(t, size=1.0)
    bmesh.ops.scale(t, vec=size, verts=t.verts)
    if bevel > 0:
        bmesh.ops.bevel(t, geom=list(t.edges), offset=bevel, segments=segs,
                        affect="EDGES", profile=0.5, clamp_overlap=True)
    if rot_x:
        bmesh.ops.rotate(t, verts=t.verts, cent=(0, 0, 0),
                         matrix=Matrix.Rotation(rot_x, 3, "X"))
    bmesh.ops.translate(t, vec=center, verts=t.verts)
    _merge(bm, t, mat_idx, smooth and bevel > 0)
    t.free()

def cyl(bm, center, radius, depth, mat_idx, segs=12):
    if LOW_POLY_SEATS:
        segs = 8
    t = bmesh.new()
    bmesh.ops.create_cone(t, cap_ends=True, segments=segs,
                          radius1=radius, radius2=radius, depth=depth)
    bmesh.ops.translate(t, vec=center, verts=t.verts)
    _merge(bm, t, mat_idx, False)
    t.free()

def back_point(origin, off, tilt=BACK_TILT):
    """Place a point given in the reclined back's own frame."""
    c, s_ = math.cos(tilt), math.sin(tilt)
    oy, oz = off[1], off[2]
    return (origin[0] + off[0], origin[1] + oy * c - oz * s_, origin[2] + oy * s_ + oz * c)

def finish_mesh(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for k in SEAT_MATS:
        me.materials.append(M[k])
    return me

def build_seat_mesh():
    """Rocker seat body facing -Y (screen). Origin = floor under seat centre.
    Arms/standards are NOT included: they are shared and built per row."""
    bm = bmesh.new()
    W = SEAT_HALF * 2
    # seat: plastic pan + padded cushion with rounded front lip
    rbox(bm, (0, -0.02, 0.37), (W - 0.02, 0.50, 0.06), 1, 0.015)
    rbox(bm, (0, -0.04, 0.445), (W, 0.52, 0.12), 0, 0.045, 3, rot_x=-0.05)
    rbox(bm, (0, -0.29, 0.43), (W - 0.02, 0.06, 0.10), 0, 0.03, 2)       # front roll
    # under-seat hinge block + hidden cross bar
    rbox(bm, (0, 0.12, 0.25), (W - 0.06, 0.12, 0.16), 1, 0.02)
    # reclined back: shell, cushion, lumbar pad, headrest, seam piping
    o = (0, 0.25, 0.86)
    rbox(bm, back_point(o, (0, 0.075, 0.07)), (W + 0.02, 0.06, 1.02), 1, 0.05, 3, BACK_TILT)
    rbox(bm, o, (W, 0.10, 0.70), 0, 0.045, 3, BACK_TILT)
    rbox(bm, back_point(o, (0, -0.055, -0.20)), (W - 0.06, 0.05, 0.20), 0, 0.025, 2, BACK_TILT)
    rbox(bm, back_point(o, (0, -0.005, 0.46)), (W - 0.04, 0.11, 0.20), 0, 0.045, 3, BACK_TILT)
    rbox(bm, back_point(o, (0, -0.045, 0.355)), (W - 0.02, 0.02, 0.015), 1, 0.006, 1, BACK_TILT)
    # side bolsters on the back cushion
    for sx in (-1, 1):
        rbox(bm, back_point(o, (sx * (SEAT_HALF - 0.035), -0.05, 0.0)),
             (0.07, 0.07, 0.62), 0, 0.03, 2, BACK_TILT)
    return finish_mesh("TH_Seat_Mesh", bm)

SEAT_MESH = build_seat_mesh()

def add_standard(bm, x, y, z, end_side=0):
    """Shared arm standard at x. end_side: 0 = between seats,
    -1/+1 = row end facing the aisle on that side (bigger panel + plaque + step light)."""
    if end_side == 0:
        rbox(bm, (x, y + 0.04, z + 0.31), (0.06, 0.52, 0.62), 1, 0.02)
    else:
        rbox(bm, (x, y + 0.08, z + 0.47), (0.08, 0.78, 0.94), 1, 0.035, 3)
        face_x = x + end_side * 0.042
        rbox(bm, (face_x, y - 0.06, z + 0.78), (0.006, 0.13, 0.08), 3, 0.004, 1)   # row plaque
        rbox(bm, (face_x, y + 0.05, z + 0.07), (0.008, 0.20, 0.03), 4, 0.004, 1)   # step light
    # padded arm top + cupholder pod at the front
    rbox(bm, (x, y + 0.02, z + 0.655), (0.085, 0.56, 0.05), 1, 0.02, 2)
    cyl(bm, (x, y - 0.30, z + 0.64), 0.058, 0.07, 1, 16)
    cyl(bm, (x, y - 0.30, z + 0.66), 0.042, 0.04, 2, 16)

def seat_frame(name, xs_first, n, y, z):
    """One mesh per seat run: standards between seats + row ends."""
    bm = bmesh.new()
    for b in range(n + 1):
        x = xs_first - SEAT_W / 2 + b * SEAT_W
        side = -1 if b == 0 else (1 if b == n else 0)
        add_standard(bm, x, 0.0, 0.0, side)
    me = finish_mesh(f"{name}_Mesh", bm)
    ob = bpy.data.objects.new(name, me)
    ob.location = (0, y, z)
    return link(ob, COLS["Seating"])

def seat(name, x, y, z):
    ob = bpy.data.objects.new(name, SEAT_MESH)   # linked duplicate: one mesh
    ob.location = (x, y, z)
    return link(ob, COLS["Seating"])

def row_collider(name, x0, x1, y, z):
    box_span(f"{name}-colonly", x0 - 0.28, x1 + 0.28, y - 0.30, y + 0.40,
             z, z + 0.9, M["frame"], COLS["Seating"]).hide_render = True

# ------------------------------------------------------------------ room shell
# Collision note (Godot): the player and zombies can't climb steps, so stepped
# floors are visual only and hidden "-colonly" slopes carry them instead.
R = COLS["Room"]

def wedge(name, x0, x1, y0, y1, z0, z1, material, bottom=-0.2):
    """Box whose top slopes from z0 at y0 to z1 at y1."""
    me = bpy.data.meshes.new(name)
    v = [(x0, y0, bottom), (x1, y0, bottom), (x1, y1, bottom), (x0, y1, bottom),
         (x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    me.from_pydata(v, [], f)
    me.materials.append(material)
    return link(bpy.data.objects.new(name, me), R)

# base slab + screen-zone floor
box_span("Floor_Base-col", -HALF_W, HALF_W, 0, ROOM_L, -0.4, -0.2, M["step"], R)
box_span("Floor_ScreenZone-col", -HALF_W, HALF_W, 0, FRONT_START_Y, -0.2, 0.0, M["carpet"], R)

# front section platforms (AA-HH): visual steps + one walkable slope
inner_x0, inner_x1 = -HALF_W + SIDE_AISLE, HALF_W - SIDE_AISLE
for r, label in enumerate(FRONT_ROWS):
    y0 = FRONT_START_Y + r * FRONT_PITCH
    top = FRONT_RISE * (r + 1)
    box_span(f"Floor_Row_{label}", inner_x0, inner_x1, y0, y0 + FRONT_PITCH,
             -0.2, top, M["carpet"], R)
front_end_y = FRONT_START_Y + len(FRONT_ROWS) * FRONT_PITCH
front_top = FRONT_RISE * len(FRONT_ROWS)
box_span("Floor_FrontBack-col", inner_x0, inner_x1, front_end_y, CROSS_Y0,
         -0.2, front_top, M["carpet"], R)
wedge("Floor_FrontSlope-colonly", inner_x0, inner_x1, FRONT_START_Y, front_end_y,
      FRONT_RISE * 0.5, front_top, M["carpet"])

# side aisles: flat at screen level, then a ramp up to the cross aisle
for side, (x0, x1) in (("AudRight", (-HALF_W, inner_x0)), ("AudLeft", (inner_x1, HALF_W))):
    box_span(f"Floor_SideAisle_{side}-col", x0, x1, FRONT_START_Y, SIDE_FLAT_TO, -0.2, 0.0, M["carpet"], R)
    wedge(f"Ramp_{side}-col", x0, x1, SIDE_FLAT_TO, CROSS_Y0, 0.0, CROSS_Z, M["carpet"])

# cross aisle
box_span("Floor_CrossAisle-col", -HALF_W, HALF_W, CROSS_Y0, CROSS_Y1, -0.2, CROSS_Z, M["carpet"], R)
# invisible guard along the railing so nobody walks off the cross-aisle edge
box_span("Rail_Cross_Blocker-colonly", inner_x0, inner_x1, CROSS_Y0, CROSS_Y0 + 0.15,
         CROSS_Z, CROSS_Z + 1.0, M["rail"], R)

# rear stadium risers (A-L) + visual half-steps + walkable ramps in the stair aisles
rear_labels = list(REAR_ROWS.keys())
for i, label in enumerate(rear_labels):
    y0 = CROSS_Y1 + i * REAR_PITCH
    y1 = ROOM_L if i == len(rear_labels) - 1 else y0 + REAR_PITCH
    top = CROSS_Z + REAR_RISE * i
    box_span(f"Floor_Riser_{label}-col", -HALL_X, HALL_X, y0, y1, -0.2, top, M["carpet"], R)
    if i > 0:
        for a, (ax0, ax1) in enumerate(AISLES_X):
            box_span(f"Step_{label}_{'LR'[a]}", ax0, ax1, y0 - REAR_PITCH / 2, y0,
                     -0.2, top - REAR_RISE / 2, M["step"], R)
TOP_ROW_Y = CROSS_Y1 + (len(rear_labels) - 1) * REAR_PITCH
for a, (ax0, ax1) in enumerate(AISLES_X):
    wedge(f"Ramp_Aisle_{'LR'[a]}-colonly", ax0, ax1, CROSS_Y1, TOP_ROW_Y,
          CROSS_Z, TOP_Z, M["step"])

# exit hallways: flat walkway beside rows A-D, then the tunnel from row E to the back wall
M["hall_wall"] = mat("TH_Hall_Wall", (0.10, 0.10, 0.12))
M["hall_floor"] = mat("TH_Hall_Carpet", (0.07, 0.06, 0.08))
for side, sgn in (("AudRight", -1), ("AudLeft", 1)):
    ix, ox = sorted((sgn * HALL_X, sgn * HALF_W))
    box_span(f"Hall_Floor_{side}-col", ix, ox, CROSS_Y1, ROOM_L + 0.4, -0.2, CROSS_Z, M["hall_floor"], R)
    wx0, wx1 = sorted((sgn * (HALL_X - HALL_WALL_T), sgn * HALL_X))
    box_span(f"Hall_InnerWall_{side}-col", wx0, wx1, HALL_Y0, ROOM_L, -0.4, ROOM_H, M["wall"], R)
    # tunnel ceiling + the wall above the mouth (no collision: nobody can reach them,
    # and collision on top would put stray navmesh up there)
    box_span(f"Hall_Ceiling_{side}", ix, ox, HALL_Y0, ROOM_L, CROSS_Z + HALL_H, CROSS_Z + HALL_H + 0.2,
             M["hall_wall"], R)
    box_span(f"Hall_Header_{side}", ix, ox, HALL_Y0, HALL_Y0 + 0.25, CROSS_Z + HALL_H, ROOM_H, M["wall"], R)
    # painted tunnel lining so it reads as a corridor, not the black auditorium
    lx = sgn * (HALF_W - 0.02)
    box_span(f"Hall_Lining_Outer_{side}", lx - 0.02, lx + 0.02, HALL_Y0, ROOM_L, CROSS_Z, CROSS_Z + HALL_H,
             M["hall_wall"], R)
    lx = sgn * (HALL_X + 0.02)
    box_span(f"Hall_Lining_Inner_{side}", lx - 0.02, lx + 0.02, HALL_Y0, ROOM_L, CROSS_Z, CROSS_Z + HALL_H,
             M["hall_wall"], R)
    # preview-only exit lobby behind the back wall (the game builds its own)
    vx0, vx1 = sorted((sgn * VEST_X0, sgn * HALF_W))
    box_span(f"Preview_Lobby_Floor_{side}", vx0, vx1, VEST_Y0 - 0.4, VEST_Y1, -0.2, CROSS_Z, M["hall_floor"], R)
    box_span(f"Preview_Lobby_Ceiling_{side}", vx0, vx1, VEST_Y0 - 0.4, VEST_Y1, CROSS_Z + HALL_H,
             CROSS_Z + HALL_H + 0.2, M["hall_wall"], R)
    box_span(f"Preview_Lobby_WallFar_{side}", vx0, vx1, VEST_Y1, VEST_Y1 + 0.3, CROSS_Z, CROSS_Z + HALL_H,
             M["hall_wall"], R)
    ex = sgn * VEST_X0
    box_span(f"Preview_Lobby_WallIn_{side}", min(ex, ex - sgn * 0.3), max(ex, ex - sgn * 0.3),
             VEST_Y0, VEST_Y1, CROSS_Z, CROSS_Z + HALL_H, M["hall_wall"], R)

# walls + ceiling
T = 0.3
box_span("Wall_AudRight-col", -HALF_W - T, -HALF_W, -T, ROOM_L + T, -0.4, ROOM_H, M["wall"], R)
box_span("Wall_AudLeft-col", HALF_W, HALF_W + T, -T, ROOM_L + T, -0.4, ROOM_H, M["wall"], R)
box_span("Wall_Screen-col", -HALF_W, HALF_W, -T, 0, -0.4, ROOM_H, M["wall"], R)
box_span("Wall_Back-col", -HALL_X, HALL_X, ROOM_L, ROOM_L + T, -0.4, ROOM_H, M["wall"], R)
for side, sgn in (("AudRight", -1), ("AudLeft", 1)):
    ix, ox = sorted((sgn * HALL_X, sgn * HALF_W))
    box_span(f"Wall_Back_{side}_Below-col", ix, ox, ROOM_L, ROOM_L + T, -0.4, CROSS_Z, M["wall"], R)
    box_span(f"Wall_Back_{side}_Above-col", ix, ox, ROOM_L, ROOM_L + T, CROSS_Z + HALL_H, ROOM_H, M["wall"], R)
box_span("Ceiling-col", -HALF_W - T, HALF_W + T, -T, ROOM_L + T, ROOM_H, ROOM_H + 0.3, M["wall"], R)

# ------------------------------------------------------------------ screen (curved)
def curved_screen(width=14.0, height=6.0, bottom=1.4, depth=0.6, segs=24):
    me = bpy.data.meshes.new("TH_Screen")
    verts, faces = [], []
    for i in range(segs + 1):
        x = -width / 2 + width * i / segs
        y = 0.25 + depth * (x / (width / 2)) ** 2
        verts += [(x, y, bottom), (x, y, bottom + height)]
    for i in range(segs):
        a = i * 2
        faces.append((a, a + 2, a + 3, a + 1))
    me.from_pydata(verts, [], faces)
    me.materials.append(M["screen"])
    return link(bpy.data.objects.new("Screen", me), COLS["Details"])

curved_screen()

# ------------------------------------------------------------------ seating
for r, label in enumerate(FRONT_ROWS):
    y = FRONT_START_Y + r * FRONT_PITCH + 0.45
    z = FRONT_RISE * (r + 1)
    offset = SEAT_W / 2 if label == "HH" else 0.0
    n = FRONT_COLS - 1 if label == "HH" else FRONT_COLS
    for c in range(n):
        seat(f"Seat_{label}{c + 1:02d}", col_x(c) + offset, y, z)
    row_collider(f"SeatRow_{label}", col_x(0) + offset, col_x(n - 1) + offset, y, z)
    seat_frame(f"SeatFrame_{label}", col_x(0) + offset, n, y, z)

for i, label in enumerate(rear_labels):
    y = CROSS_Y1 + i * REAR_PITCH + 0.50
    z = CROSS_Z + REAR_RISE * i
    k = 1
    for (c0, c1) in REAR_ROWS[label]:
        for c in range(c0, c1 + 1):
            seat(f"Seat_{label}{k:02d}", col_x(c), y, z)
            k += 1
        row_collider(f"SeatRow_{label}_{c0}", col_x(c0), col_x(c1), y, z)
        seat_frame(f"SeatFrame_{label}_{c0}", col_x(c0), c1 - c0 + 1, y, z)
for c in WHEELCHAIR_COLS:
    box(f"WheelchairBay_A_{c}", (SEAT_W - 0.04, 0.9, 0.01),
        (col_x(c), CROSS_Y1 + 0.5, CROSS_Z + 0.005), M["wheel"], COLS["Seating"])

# ------------------------------------------------------------------ damaged seats
# Materials slot 5 = exposed foam. Tweak counts here; same seed = same layout.
DAMAGE_SEED = 7
N_TORN, N_BROKEN, N_RIPPED_OUT = 28, 10, 6

def build_torn_seat():
    """Upright seat, cushions slashed with foam showing, headrest ripped off."""
    bm = bmesh.new()
    W = SEAT_HALF * 2
    rbox(bm, (0, -0.02, 0.37), (W - 0.02, 0.50, 0.06), 1, 0.015)
    # cushion: intact left half, torn-down right half with foam on top
    rbox(bm, (-W / 4, -0.04, 0.445), (W / 2, 0.52, 0.12), 0, 0.04, 3)
    rbox(bm, (W / 4, -0.04, 0.42), (W / 2 - 0.02, 0.50, 0.07), 5, 0.02, 2)
    rbox(bm, (W / 4 + 0.02, -0.16, 0.452), (0.16, 0.18, 0.05), 5, 0.02, 2)   # foam chunk
    rbox(bm, (W / 4, -0.33, 0.34), (0.20, 0.01, 0.16), 0, 0.004, 1, rot_x=0.35)  # hanging flap
    rbox(bm, (0, 0.12, 0.25), (W - 0.06, 0.12, 0.16), 1, 0.02)
    o = (0, 0.25, 0.86)
    rbox(bm, back_point(o, (0, 0.075, 0.07)), (W + 0.02, 0.06, 1.02), 1, 0.05, 3, BACK_TILT)
    # back cushion slashed across: upper + lower pads with a foam band between
    rbox(bm, back_point(o, (0, 0.0, 0.20)), (W, 0.10, 0.30), 0, 0.04, 3, BACK_TILT)
    rbox(bm, back_point(o, (0, 0.01, -0.06)), (W - 0.04, 0.08, 0.14), 5, 0.03, 2, BACK_TILT)
    rbox(bm, back_point(o, (0, 0.0, -0.25)), (W, 0.10, 0.20), 0, 0.04, 3, BACK_TILT)
    rbox(bm, back_point(o, (-0.06, -0.06, 0.02)), (0.22, 0.012, 0.12), 0, 0.004, 1, BACK_TILT + 0.5)
    # one bolster left, headrest gone (shell top bare), foam stub where it was
    rbox(bm, back_point(o, (-(SEAT_HALF - 0.035), -0.05, 0.0)), (0.07, 0.07, 0.62), 0, 0.03, 2, BACK_TILT)
    rbox(bm, back_point(o, (0, 0.01, 0.43)), (W - 0.12, 0.05, 0.06), 5, 0.02, 2, BACK_TILT)
    return finish_mesh("TH_Seat_Torn_Mesh", bm)

def build_broken_seat():
    """Back snapped and flopped backward, seat cushion folded up."""
    bm = bmesh.new()
    W = SEAT_HALF * 2
    tilt = -1.0
    hinge = (0, 0.17, 0.42)
    o = back_point(hinge, (0, 0, 0.40), tilt)
    rbox(bm, back_point(o, (0, 0.075, 0.07), tilt), (W + 0.02, 0.06, 1.02), 1, 0.05, 3, tilt)
    rbox(bm, o, (W, 0.10, 0.70), 0, 0.045, 3, tilt)
    rbox(bm, back_point(o, (0, -0.005, 0.46), tilt), (W - 0.04, 0.11, 0.20), 0, 0.045, 3, tilt)
    for sx in (-1, 1):
        rbox(bm, back_point(o, (sx * (SEAT_HALF - 0.035), -0.05, 0.0), tilt),
             (0.07, 0.07, 0.62), 0, 0.03, 2, tilt)
    # snapped bracket stubs at the hinge
    for sx in (-0.17, 0.17):
        rbox(bm, (sx, 0.16, 0.47), (0.04, 0.05, 0.16), 1, 0.01, 1, rot_x=0.6)
    # seat folded up (pivot at back of pan)
    fold = 1.35
    pivot = (0, 0.20, 0.40)
    pan_c = back_point(pivot, (0, -0.24, 0.0), fold)
    cush_c = back_point(pivot, (0, -0.25, 0.065), fold)
    rbox(bm, pan_c, (W - 0.02, 0.50, 0.06), 1, 0.015, 2, fold)
    rbox(bm, cush_c, (W, 0.52, 0.12), 0, 0.045, 3, fold)
    rbox(bm, (0, 0.12, 0.25), (W - 0.06, 0.12, 0.16), 1, 0.02)
    return finish_mesh("TH_Seat_Broken_Mesh", bm)

def build_loose_seat():
    """Whole seat ripped from the floor with one standard still attached (prop)."""
    bm = bmesh.new()
    W = SEAT_HALF * 2
    rbox(bm, (0, -0.02, 0.37), (W - 0.02, 0.50, 0.06), 1, 0.015)
    rbox(bm, (0, -0.04, 0.445), (W, 0.52, 0.12), 0, 0.045, 3)
    rbox(bm, (0, 0.12, 0.25), (W - 0.06, 0.12, 0.16), 1, 0.02)
    o = (0, 0.25, 0.86)
    rbox(bm, back_point(o, (0, 0.075, 0.07)), (W + 0.02, 0.06, 1.02), 1, 0.05, 3, BACK_TILT)
    rbox(bm, o, (W, 0.10, 0.70), 0, 0.045, 3, BACK_TILT)
    rbox(bm, back_point(o, (0, -0.005, 0.46)), (W - 0.04, 0.11, 0.20), 0, 0.045, 3, BACK_TILT)
    add_standard(bm, -SEAT_W / 2, 0.0, 0.0, 0)
    rbox(bm, (-SEAT_W / 2, 0.04, 0.01), (0.12, 0.30, 0.02), 1, 0.005, 1)   # torn floor plate
    return finish_mesh("TH_Seat_Loose_Mesh", bm)

TORN_MESH = build_torn_seat()
BROKEN_MESH = build_broken_seat()
LOOSE_MESH = build_loose_seat()

def rest_on_floor(ob, floor_z):
    """Drop a rotated prop so its lowest vertex sits on floor_z."""
    rot = ob.rotation_euler.to_matrix()
    low = min((rot @ v.co).z for v in ob.data.vertices)
    ob.location.z = floor_z - low

rng = random.Random(DAMAGE_SEED)
seat_obs = [o for o in COLS["Seating"].objects
            if o.name.startswith("Seat_") and o.data is SEAT_MESH]
rng.shuffle(seat_obs)
torn = seat_obs[:N_TORN]
broken = seat_obs[N_TORN:N_TORN + N_BROKEN]
removed = seat_obs[N_TORN + N_BROKEN:N_TORN + N_BROKEN + N_RIPPED_OUT]
for ob in torn:
    ob.data = TORN_MESH
    ob.name = ob.name.replace("Seat_", "SeatTorn_")
for ob in broken:
    ob.data = BROKEN_MESH
    ob.name = ob.name.replace("Seat_", "SeatBroken_")
    ob.rotation_euler.z = math.radians(rng.uniform(-8, 8))

# gaps in the rows: torn-out bolt plates where a seat used to be
for gi, ob in enumerate(removed):
    x, y, z = ob.location
    bpy.data.objects.remove(ob, do_unlink=True)
    box(f"SeatGap_Plate_{gi + 1}", (0.12, 0.20, 0.01),
        (x - 0.18, y + 0.04, z + 0.005), M["seatarm"], COLS["Seating"])

# ripped-out seats lying around (kept off the spawn area and stair aisles)
LOOSE_SPOTS = [
    # (x, y, floor_z, rot_x, rot_y, rot_z)  rotations in degrees
    (-5.5, 2.2, 0.0, 0, 90, 30),                    # on its side by the screen
    (4.8, 3.4, 0.0, -100, 0, 160),                  # face-down near the screen
    (-5.0, CROSS_Y0 + 0.6, CROSS_Z, 0, -90, 75),    # cross aisle, audience-right half
    (8.4, 7.0, 0.0, 15, 95, -40),                   # audience-left side aisle
    (0.6, 1.4, 0.0, 80, 0, 10),                     # flipped onto its back under the screen
    (-8.9, HALL_Y0 + 3.2, CROSS_Z, 0, 90, -5),     # dumped against the wall in the AudRight tunnel
]
for i, (x, y, fz, rx, ry, rz) in enumerate(LOOSE_SPOTS[:N_RIPPED_OUT]):
    ob = bpy.data.objects.new(f"SeatLoose_{i + 1}-convcol", LOOSE_MESH)
    ob.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
    ob.location = (x, y, 0)
    link(ob, COLS["Seating"])
    rest_on_floor(ob, fz)

# foam chunks scattered near torn seats
for i, ob in enumerate(torn[:14]):
    x, y, z = ob.location
    ch = box(f"Debris_Foam_{i + 1}", (rng.uniform(0.06, 0.14), rng.uniform(0.05, 0.12), 0.04),
             (x + rng.uniform(-0.3, 0.3), y - rng.uniform(0.35, 0.55), z + 0.02),
             M["foam"], COLS["Seating"], rot=(0, 0, rng.uniform(0, math.pi)))

# ------------------------------------------------------------------ row L ripped out
# The middle of the top row (L), under the projection booth window, has been torn out so zombies
# dropping from the booth land on the floor and walk to a stair aisle, and players can run along
# the row from one aisle to the other. What's left: torn bolt plates where each seat stood,
# snapped-off arm standards, scraps of fabric and foam, and a few of the ripped-out seats thrown
# onto row K's seats. None of it has collision; it's all low enough to walk over.
# (The rest of the ripped-out seats are piled up in the east exit lobby by the game:
# scripts/level_builder.gd _seat_blockade.)
RIPPED_ROW = "L"
RIPPED_RUN = (7, 16)
ripped_i = rear_labels.index(RIPPED_ROW)
ripped_y = CROSS_Y1 + ripped_i * REAR_PITCH + 0.50
ripped_z = CROSS_Z + REAR_RISE * ripped_i
ripped_x0, ripped_x1 = col_x(RIPPED_RUN[0]), col_x(RIPPED_RUN[1])
for ob in list(COLS["Seating"].objects):
    n = ob.name
    in_run = ripped_x0 - 0.3 < ob.location.x < ripped_x1 + 0.3 and abs(ob.location.y - ripped_y) < 0.6
    if n.startswith(("Seat_", "SeatTorn_", "SeatBroken_", "SeatGap_")) and in_run:
        bpy.data.objects.remove(ob, do_unlink=True)
    elif n in (f"SeatRow_{RIPPED_ROW}_{RIPPED_RUN[0]}-colonly", f"SeatFrame_{RIPPED_ROW}_{RIPPED_RUN[0]}"):
        bpy.data.objects.remove(ob, do_unlink=True)

def build_ripped_row():
    bm = bmesh.new()
    rr = random.Random(11)
    n = RIPPED_RUN[1] - RIPPED_RUN[0] + 1
    for k in range(n):
        x = ripped_x0 + k * SEAT_W
        # two torn bolt plates where the seat's hinge block was bolted down
        for sx in (-0.12, 0.12):
            rbox(bm, (x + sx, 0.10, 0.006), (0.09, 0.16, 0.012), 1, 0.003, 1)
            cyl(bm, (x + sx, 0.06, 0.02), 0.012, 0.03, 2, 6)
        # the odd strip of fabric left on the floor
        if rr.random() < 0.5:
            rbox(bm, (x + rr.uniform(-0.15, 0.15), rr.uniform(-0.25, 0.25), 0.008),
                 (rr.uniform(0.12, 0.25), rr.uniform(0.08, 0.18), 0.012), 0, 0.004, 1)
        if rr.random() < 0.6:
            rbox(bm, (x + rr.uniform(-0.2, 0.2), rr.uniform(-0.35, 0.3), 0.02),
                 (rr.uniform(0.06, 0.14), rr.uniform(0.05, 0.12), 0.04), 5, 0.01, 1)
    for b in range(n + 1):
        x = ripped_x0 - SEAT_W / 2 + b * SEAT_W
        # snapped-off arm standard: a jagged stub, some bent over
        h = rr.uniform(0.07, 0.17)
        bend = rr.uniform(-0.5, 0.5) if rr.random() < 0.5 else 0.0
        rbox(bm, (x, 0.04, h / 2), (0.06, 0.22, h), 1, 0.01, 1, rot_x=bend)
        rbox(bm, (x, 0.04, 0.008), (0.10, 0.30, 0.016), 1, 0.004, 1)
    return finish_mesh("TH_Row_Ripped_Mesh", bm)

ob = bpy.data.objects.new(f"SeatRipped_{RIPPED_ROW}", build_ripped_row())
ob.location = (0, ripped_y, ripped_z)
link(ob, COLS["Seating"])

# ripped-out seats thrown onto row K's seat tops (no collision: out of everyone's way)
k_i = ripped_i - 1
k_y = CROSS_Y1 + k_i * REAR_PITCH + 0.50
k_z = CROSS_Z + REAR_RISE * k_i
THROWN = [
    # (x, rot_x, rot_y, rot_z) degrees
    (-1.7, 180, 0, 20),     # upside down across two seats
    (0.4, 0, 95, -70),      # on its side
    (2.0, -100, 0, 170),    # face down, legs in the air
]
for i, (x, rx, ry, rz) in enumerate(THROWN):
    ob = bpy.data.objects.new(f"SeatThrown_K{i + 1}", LOOSE_MESH)
    ob.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
    ob.location = (x, k_y + 0.05, 0)
    link(ob, COLS["Seating"])
    rest_on_floor(ob, k_z + 0.62)   # on the seat cushions and arm tops

# ------------------------------------------------------------------ details
D = COLS["Details"]
# cross-aisle railing (overlooks the front section)
rail_y = CROSS_Y0 + 0.05
box_span("Rail_Cross_Top", inner_x0, inner_x1, rail_y - 0.03, rail_y + 0.03,
         CROSS_Z + 0.97, CROSS_Z + 1.03, M["rail"], D)
box_span("Rail_Cross_Mid", inner_x0, inner_x1, rail_y - 0.015, rail_y + 0.015,
         CROSS_Z + 0.48, CROSS_Z + 0.52, M["rail"], D)
x = inner_x0
k = 0
while x <= inner_x1 + 0.01:
    box_span(f"Rail_Cross_Post_{k}", x - 0.025, x + 0.025, rail_y - 0.025, rail_y + 0.025,
             CROSS_Z, CROSS_Z + 1.0, M["rail"], D)
    x += 1.5
    k += 1

# warm LED strip following the stadium rise on each side wall (photo 1)
run = ROOM_L - CROSS_Y1
rise = TOP_Z - CROSS_Z
ang = math.atan2(rise, run)
length = math.hypot(run, rise)
def led_run(name, x, ya, yb):
    za = CROSS_Z + 0.9 + (ya - CROSS_Y1) * rise / run
    zb = CROSS_Z + 0.9 + (yb - CROSS_Y1) * rise / run
    box(name, (0.04, math.hypot(yb - ya, zb - za), 0.05),
        (x, (ya + yb) / 2, (za + zb) / 2), M["led"], D, rot=(ang, 0, 0))

for side, sx, sgn in (("AudR", -HALF_W + 0.03, -1), ("AudL", HALF_W - 0.03, 1)):
    led_run(f"LED_Strip_{side}", sx, CROSS_Y1, HALL_Y0)
    led_run(f"LED_Strip_{side}_HallWall", sgn * (HALL_X - HALL_WALL_T - 0.03), HALL_Y0 + 0.3, ROOM_L)
    # flat strip along the cross aisle
    box_span(f"LED_Strip_Cross_{side}", sx - 0.02, sx + 0.02, CROSS_Y0, CROSS_Y1,
             CROSS_Z + 0.88, CROSS_Z + 0.93, M["led"], D)

# star mesh
def star_mesh(r_out=0.35, r_in=0.15, depth=0.05):
    me = bpy.data.meshes.new("TH_Star")
    pts = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        r = r_out if i % 2 == 0 else r_in
        pts.append((r * math.cos(a), r * math.sin(a)))
    verts = [(0, -depth / 2, 0), (0, depth / 2, 0)]
    verts += [(px, -depth / 2, pz) for px, pz in pts]
    verts += [(px, depth / 2, pz) for px, pz in pts]
    faces = []
    for i in range(10):
        j = (i + 1) % 10
        faces.append((0, 2 + j, 2 + i))            # front fan
        faces.append((1, 12 + i, 12 + j))          # back fan
        faces.append((2 + i, 2 + j, 12 + j, 12 + i))  # rim
    me.from_pydata(verts, [], faces)
    me.materials.append(M["star"])
    return me

STAR = star_mesh()

# angled acoustic panels + stars along both side walls (photos 1 & 2)
n_panels = 6
for side, sgn in (("AudR", -1), ("AudL", 1)):
    for p in range(n_panels):
        y = 9.0 + p * (ROOM_L - 10.5) / (n_panels - 1)
        floor_here = CROSS_Z + max(0.0, (y - CROSS_Y1)) * (rise / run) if y > CROSS_Y0 else 1.0
        zc = floor_here + 4.2
        wall_x = HALF_W if y < HALL_Y0 - 0.9 else HALL_X - HALL_WALL_T
        box(f"Panel_{side}{p + 1}", (0.18, 1.5, 3.2),
            (sgn * (wall_x - 0.25), y, zc), M["panel"], D,
            rot=(0, 0, math.radians(12 * -sgn)))
        st = bpy.data.objects.new(f"Star_{side}{p + 1}", STAR)
        st.location = (sgn * (wall_x - 0.12), y + 0.9, zc + 2.1)
        st.rotation_euler = (0, 0, math.radians(90))
        link(st, D)

# ------------------------------------------------------------------ gameplay
G = COLS["Gameplay"]

def barrier(idx, center, rot_z, w, h, label):
    """Boardable opening: frame + 6 planks, parented to an Empty.
    Local axes: X = across the opening, Z = up, -Y = into the room."""
    root_e = empty(f"BARRIER_{idx}_{label}", center, G, kind="ARROWS",
                   size=0.6, rot=(0, 0, rot_z))
    def child(ob):
        ob.parent = root_e
        return ob
    ft = 0.12
    child(box(f"BARRIER_{idx}_Frame_Top", (w + 2 * ft, 0.2, ft), (0, 0, h + ft / 2), M["frame"], G))
    child(box(f"BARRIER_{idx}_Frame_L", (ft, 0.2, h), (-w / 2 - ft / 2, 0, h / 2), M["frame"], G))
    child(box(f"BARRIER_{idx}_Frame_R", (ft, 0.2, h), (w / 2 + ft / 2, 0, h / 2), M["frame"], G))
    for k in range(6):
        z = h * (0.15 + 0.14 * k)
        tilt = math.radians((-1) ** k * (6 + 3 * (k % 3)))
        child(box(f"BARRIER_{idx}_Plank_{k + 1}", (w + 0.25, 0.04, 0.18),
                  (0, -0.14, z), M["wood"], G, rot=(0, tilt, 0)))
    # zombie spawn just outside, window-attack point just inside
    empty(f"ZOMBIE_SPAWN_{idx}", (0, 2.5, 0.0), G, kind="SPHERE", size=0.35, parent=root_e)
    empty(f"BARRIER_{idx}_AttackPoint", (0, -0.7, 0.0), G, kind="CONE", size=0.25, parent=root_e)
    return root_e

# rot_z turns local -Y (into room) toward the room interior
barrier(1, (-HALF_W, 2.5, 0.0), math.radians(90), 1.6, 2.2, "ExitAudRight")
barrier(2, (HALF_W, 2.5, 0.0), math.radians(-90), 1.6, 2.2, "ExitAudLeft")
barrier(3, (0.0, ROOM_L, TOP_Z + BOOTH_RAISE + 0.6), 0.0, 1.6, 1.6, "ProjectorBooth")
barrier(4, (-5.8, ROOM_L, TOP_Z), 0.0, 1.2, 1.0, "BackVent")

# lit EXIT sign over each tunnel mouth and a ceiling strip light down each tunnel
for side, sgn in (("AudRight", -1), ("AudLeft", 1)):
    cx = sgn * (HALL_X + HALF_W) / 2
    box(f"HallExitSign_{side}", (0.7, 0.06, 0.25), (cx, HALL_Y0 - 0.05, CROSS_Z + HALL_H + 0.35), M["exit"], D)
    box(f"HallStripLight_{side}", (0.12, ROOM_L - HALL_Y0 - 1.0, 0.04),
        (cx, (HALL_Y0 + ROOM_L) / 2, CROSS_Z + HALL_H - 0.02), M["led"], D)

# exit signs over the boarded emergency exits
for idx, sx in ((1, -HALF_W + 0.06), (2, HALF_W - 0.06)):
    box(f"ExitSign_{idx}", (0.06, 0.45, 0.18), (sx, 2.5, 2.75), M["exit"], D)

# buyable door to the cineplex hallway (cross aisle, audience-left wall)
door_e = empty("DOOR_Buy_750_ToCineplexHall", (HALF_W, (CROSS_Y0 + CROSS_Y1) / 2, CROSS_Z),
               G, kind="ARROWS", size=0.6, rot=(0, 0, math.radians(-90)))
for nm, size, loc in (
    ("DOOR_Panel_L", (0.95, 0.08, 2.3), (-0.48, -0.1, 1.15)),
    ("DOOR_Panel_R", (0.95, 0.08, 2.3), (0.48, -0.1, 1.15)),
):
    box(nm, size, loc, M["door"], G).parent = door_e
box("DOOR_ExitSign", (0.45, 0.06, 0.18), (0, -0.08, 2.6), M["exit"], G).parent = door_e
empty("DOOR_PriceSign", (0, -0.4, 1.4), G, kind="SINGLE_ARROW", size=0.3, parent=door_e)

# wall-buy chalk outline (cross aisle, audience-right wall)
wb = empty("WALLBUY_StarterSMG_1000", (-HALF_W, (CROSS_Y0 + CROSS_Y1) / 2, CROSS_Z + 1.5),
           G, kind="ARROWS", size=0.4, rot=(0, 0, math.radians(90)))
box("WALLBUY_Chalk_Body", (0.9, 0.01, 0.22), (0, -0.02, 0), M["chalk"], G).parent = wb
box("WALLBUY_Chalk_Grip", (0.12, 0.01, 0.3), (-0.12, -0.02, -0.22), M["chalk"], G).parent = wb
box("WALLBUY_Chalk_Mag", (0.10, 0.01, 0.28), (0.12, -0.02, -0.22), M["chalk"], G).parent = wb

# player spawns: cross aisle, facing the screen
for i, x in enumerate((-1.5, -0.5, 0.5, 1.5)):
    empty(f"PLAYER_SPAWN_{i + 1}", (x, (CROSS_Y0 + CROSS_Y1) / 2, CROSS_Z), G,
          kind="SINGLE_ARROW", size=0.6, rot=(math.radians(-90), 0, 0))


# ------------------------------------------------------------------ cameras
# Ref1/Ref2 match where the two reference photos were taken.
def camera(name, loc, target, lens=24):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.clip_start = 0.05
    ob = bpy.data.objects.new(name, cd)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return link(ob, COLS["Cameras"])

EYE = 1.65
CAMERAS = [
    # Ref photo 1: top of the side stairs on the audience-right wall, looking
    # across the room with the screen on the right
    ("Cam_Ref1_SideStairs",   (-7.2, 16.4, CROSS_Z + REAR_RISE * 1 + EYE + 0.3), (4.0, 8.5, 1.2), 13),
    # Ref photo 2: front section on the audience-left side, looking back
    # across the stadium rows toward the panelled audience-right wall
    ("Cam_Ref2_FrontLeft",    (5.2, 9.0, 0.6 + EYE), (-6.5, 18.5, 3.6), 14),
    ("Cam_PlayerSpawn",       (0.0, 13.75, CROSS_Z + EYE), (0.0, 0.0, 3.5), 18),
    ("Cam_TopRowCentre",      (0.0, ROOM_L - 0.6, TOP_Z + EYE), (0.0, 0.0, 2.5), 18),
    ("Cam_ScreenLookingBack", (0.0, 1.0, 2.0), (0.0, 20.0, 4.0), 16),
    ("Cam_ZombieExitLeft",    (HALF_W - 0.8, 2.5, 0.9), (-3.0, 12.0, 1.5), 16),
    ("Cam_ProjectorBooth",    (0.0, ROOM_L - 0.4, TOP_Z + 2.0), (0.0, 6.0, 1.0), 16),
    ("Cam_HallMouth_AudLeft", (0.0, 16.5, CROSS_Z + REAR_RISE + EYE), (8.0, HALL_Y0 + 2.0, CROSS_Z + 1.5), 18),
    ("Cam_InHall_AudRight",  (-7.9, HALL_Y0 + 0.5, CROSS_Z + EYE), (-6.5, VEST_Y1, CROSS_Z + 1.2), 16),
    ("Cam_CrossAisleDoor",    (-6.8, 13.75, CROSS_Z + EYE), (HALF_W, 13.75, CROSS_Z + 1.2), 20),
]
for name, loc, target, lens in CAMERAS:
    camera(name, loc, target, lens)

# ------------------------------------------------------------------ preview lights
L = COLS["Lights"]
def area(name, loc, energy, size, color=(1, 0.9, 0.8)):
    ld = bpy.data.lights.new(name, "AREA")
    ld.energy = energy
    ld.size = size
    ld.color = color
    ob = bpy.data.objects.new(name, ld)
    ob.location = loc
    return link(ob, L)

area("Light_House_Front", (0, 8, ROOM_H - 0.5), 1500, 6)
area("Light_House_Rear", (0, 20, ROOM_H - 0.5), 1500, 6)
area("Light_ScreenSpill", (0, 3, 4), 600, 10, (0.8, 0.85, 1.0))

print(f"STC theatre built: {ROOM_W:.1f} m wide x {ROOM_L:.1f} m deep x {ROOM_H} m tall, "
      f"{sum(1 for o in COLS['Seating'].objects if o.name.startswith('Seat_'))} intact / "
      f"{N_TORN} torn / {N_BROKEN} broken seats, {N_RIPPED_OUT} ripped out")

# ------------------------------------------------------------------ export to the Godot game
# Exports the room interior (floors, seats, details, colliders) for STC Zombies.
# Walls, ceiling, barriers, door and wall-buy are left out: the game builds those
# in scripts/level_builder.gd so the zombie windows and doors keep working.
import os
GODOT_PROJECT = os.environ.get("STC_GODOT_PROJECT", r"C:\Users\Dyma Inc\Documents\stc-zombies")
GAME_GLB = os.path.join(GODOT_PROJECT, "assets", "models", "theatre", "stc_theatre.glb")

def export_for_game(path):
    skip_prefix = ("Wall_", "Ceiling", "ExitSign_", "Preview_")
    keep = []
    for cname in ("Room", "Seating", "Details"):
        for ob in COLS[cname].all_objects:
            if not ob.name.startswith(skip_prefix):
                keep.append(ob)
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    for ob in keep:
        ob.hide_set(False)
        ob.select_set(True)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB",
                              export_lights=False, export_cameras=False, export_extras=False)
    for ob in keep:
        ob.select_set(False)
    print(f"Exported {len(keep)} objects to {path}")

if os.environ.get("STC_SAVE_BLEND"):
    bpy.ops.wm.save_as_mainfile(filepath=os.environ["STC_SAVE_BLEND"])
if os.path.isdir(GODOT_PROJECT):
    export_for_game(GAME_GLB)
else:
    print(f"Godot project not found at {GODOT_PROJECT}; skipped game export")
