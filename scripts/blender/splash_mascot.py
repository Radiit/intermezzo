"""
Intermezzos splash mascot — procedural Blender scene + animation.

Geometry is taken 1:1 from intermezzo/intermezzos-app-icon-source.svg
(origin = SVG translate(512,520); 1 SVG unit = 0.01 Blender units; SVG y-down -> Blender -Z).

Render (headless):
    blender -b --factory-startup --python scripts/blender/splash_mascot.py -- <output_dir>

Output: RGBA PNG sequence splash_0001.png … with transparent background.
The app dithers these frames at runtime (Theme/Dither.metal), so Blender's
motion blur turns into dot trails.
"""

import bpy
import math
import os
import sys

# ---------------------------------------------------------------- config
FPS = 30
FRAMES = 78                  # 2.6 s; app shows splash for 2.8 s incl. fade
RES = 480                    # in-app dither dots (1.5pt ≈ 4.5px) are coarser than upscaled source pixels
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/splash_frames"
U = 0.01                     # SVG unit -> Blender unit
DEPTH = 34 * U               # extrusion so the 3D turn reads

def srgb(hex_):
    """Shader node colors are linear; convert from sRGB hex so brand colors match."""
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(int(hex_[0:2], 16)), lin(int(hex_[2:4], 16)), lin(int(hex_[4:6], 16)), 1)


WHITE = (1, 1, 1, 1)
RIM = srgb("C9BEFF")      # lavender side walls, visible only mid-turn
PUPIL = srgb("3F2C9E")    # same as app icon


# ---------------------------------------------------------------- scene reset
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.fps = FPS
scene.frame_start, scene.frame_end = 1, FRAMES
scene.render.resolution_x = scene.render.resolution_y = RES
scene.render.film_transparent = True
scene.render.use_motion_blur = True
scene.render.motion_blur_shutter = 0.6
scene.eevee.taa_render_samples = 32
scene.view_settings.view_transform = "Standard"   # white must stay #FFFFFF
scene.view_settings.look = "None"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.image_settings.compression = 90
scene.render.filepath = os.path.join(OUT, "splash_")


def material(name, rgba):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = rgba
    em.inputs["Strength"].default_value = 1.0
    nt.links.new(em.outputs[0], out.inputs[0])
    return m


M_WHITE = material("White", WHITE)
M_RIM = material("Rim", RIM)
M_PUPIL = material("Pupil", PUPIL)


# ---------------------------------------------------------------- geometry helpers
def rounded_rect(w, h, r, seg=10):
    """Centered rounded-rect outline (SVG units), counter-clockwise."""
    pts = []
    corners = [(w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90),
               (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)]
    for cx, cy, a0 in corners:
        for i in range(seg + 1):
            a = math.radians(a0 + 90 * i / seg)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def ellipse(rx, ry, seg=64):
    return [(rx * math.cos(2 * math.pi * i / seg), ry * math.sin(2 * math.pi * i / seg)) for i in range(seg)]


def cubic(p0, p1, p2, p3, n=12):
    out = []
    for i in range(n):
        t = i / n
        mt = 1 - t
        out.append((mt**3 * p0[0] + 3 * mt * mt * t * p1[0] + 3 * mt * t * t * p2[0] + t**3 * p3[0],
                    mt**3 * p0[1] + 3 * mt * mt * t * p1[1] + 3 * mt * t * t * p2[1] + t**3 * p3[1]))
    return out


def star_outline():
    # SVG: M0,-90 C 13,-33 19,-21 90,0 C 19,21 13,33 0,90 C -13,33 -19,21 -90,0 C -19,-21 -13,-33 0,-90 Z
    segs = [((0, -90), (13, -33), (19, -21), (90, 0)),
            ((90, 0), (19, 21), (13, 33), (0, 90)),
            ((0, 90), (-13, 33), (-19, 21), (-90, 0)),
            ((-90, 0), (-19, -21), (-13, -33), (0, -90))]
    pts = []
    for s in segs:
        pts += cubic(*s)
    return pts


def to3d(pts):
    # SVG (x, y-down) -> Blender (x, 0, z-up)
    return [(x * U, 0.0, -y * U) for x, y in pts]


def make_filled(name, pts, mat, depth=DEPTH):
    verts = to3d(pts)
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], [list(range(len(verts)))])
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    finish(ob, mat, depth)
    return ob


def make_ring(name, w, h, r, stroke, mat):
    outer = rounded_rect(w + stroke, h + stroke, r + stroke / 2)
    inner = rounded_rect(w - stroke, h - stroke, max(r - stroke / 2, 1))
    vo, vi = to3d(outer), to3d(inner)
    n = len(vo)
    faces = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(vo + vi, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    finish(ob, mat, DEPTH)
    return ob


def finish(ob, mat, depth):
    ob.data.materials.append(mat)
    ob.data.materials.append(M_RIM)
    if depth > 0:
        sol = ob.modifiers.new("Solidify", "SOLIDIFY")
        sol.thickness = depth
        sol.offset = 0
        sol.use_rim = True
        sol.material_offset_rim = 1


def empty(name, loc=(0, 0, 0), parent=None):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    bpy.context.collection.objects.link(e)
    if parent:
        e.parent = parent
    return e


def at(svg_x, svg_y, toward_cam=0.0):
    return (svg_x * U, -toward_cam, -svg_y * U)


# ---------------------------------------------------------------- build mascot
face = empty("Face")

# Glasses: each lens is its own pivot so it can turn in 3D.
lensL = empty("LensL", at(-210, -10), face)
lensR = empty("LensR", at(210, -10), face)
ringL = make_ring("RingL", 240, 240, 62, 40, M_WHITE)
ringR = make_ring("RingR", 240, 240, 62, 40, M_WHITE)
ringL.parent, ringR.parent = lensL, lensR

armL = make_filled("ArmL", rounded_rect(90, 34, 17), M_WHITE)
armL.parent = lensL
armL.location = at(-365 + 210, -3)
armL.rotation_euler = (0, math.radians(-10), 0)
armR = make_filled("ArmR", rounded_rect(90, 34, 17), M_WHITE)
armR.parent = lensR
armR.location = at(365 - 210, -3)
armR.rotation_euler = (0, math.radians(10), 0)

bridge = make_filled("Bridge", rounded_rect(180, 36, 18), M_WHITE)
bridge.parent = face
bridge.location = at(0, -12)

eyes = []
for side, x in (("L", -210), ("R", 210)):
    eye = empty(f"Eye{side}", at(x, -10, 0.25), face)
    white = make_filled(f"EyeWhite{side}", ellipse(58, 58), M_WHITE, depth=0)
    white.parent = eye
    pupil = make_filled(f"Pupil{side}", ellipse(26, 26, 48), M_PUPIL, depth=0)
    pupil.parent = eye
    pupil.location = (0, -0.05, 0)
    eyes.append((eye, pupil))

mouth = make_filled("Mouth", ellipse(70, 85), M_WHITE)
mouth.parent = face
mouth.location = at(0, 195)

star = make_filled("Star", [(x * 0.5, y * 0.5) for x, y in star_outline()], M_WHITE, depth=12 * U)
star.parent = face
star.location = at(35, -285, 0.3)

# ---------------------------------------------------------------- camera
cam_data = bpy.data.cameras.new("Cam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 10.4
cam = bpy.data.objects.new("Cam", cam_data)
cam.location = (0, -20, 0.2)
cam.rotation_euler = (math.radians(90), 0, 0)
bpy.context.collection.objects.link(cam)
scene.camera = cam


# ---------------------------------------------------------------- animation helpers
def track(ob, path, frames_values):
    for f, v in frames_values:
        setattr(ob, path, v)
        ob.keyframe_insert(data_path=path, frame=f)


def tiny(v=0.001):
    return (v, v, v)


# Start state for anything that "arrives": hidden at near-zero scale on frame 1.
# ---- 1. Lenses turn in from edge-on (3D), left then right, with overshoot.
for lens, t0 in ((lensL, 1), (lensR, 4)):
    track(lens, "rotation_euler", [
        (t0, (0, 0, math.radians(88))),
        (t0 + 10, (0, 0, math.radians(-14))),
        (t0 + 14, (0, 0, math.radians(5))),
        (t0 + 18, (0, 0, 0)),
    ])
    track(lens, "location", [
        (t0, (lens.location.x, 0, lens.location.z + 0.9)),
        (t0 + 10, (lens.location.x, 0, lens.location.z - 0.06)),
        (t0 + 15, (lens.location.x, 0, lens.location.z)),
    ])

# ---- 2. Bridge snaps the lenses together.
track(bridge, "scale", [(1, tiny()), (11, tiny()), (15, (1.15, 1, 1)), (19, (1, 1, 1))])

# ---- 3. Eyes pop (from a visible 0.6, not 0 — they appear inside the lenses).
for eye, pupil in eyes:
    track(eye, "scale", [(1, tiny()), (13, tiny()), (14, (0.6, 0.6, 0.6)),
                         (19, (1.18, 1.18, 1.18)), (23, (0.96, 0.96, 0.96)), (26, (1, 1, 1))])
    # Look left, look right, back to center.
    track(pupil, "location", [(26, (0, -0.05, 0)), (31, (-0.18, -0.05, 0.04)),
                              (40, (-0.18, -0.05, 0.04)), (45, (0.18, -0.05, 0.04)),
                              (54, (0.18, -0.05, 0.04)), (59, (0, -0.05, 0))])
    # Blink (vertical squash only).
    track(eye, "scale", [(62, (1, 1, 1)), (64, (1.04, 1, 0.08)), (67, (1, 1, 1))])

# ---- 4. Mouth: "Oh!" — grows with stretch, settles with squash.
track(mouth, "scale", [(1, tiny()), (18, tiny()), (19, (0.5, 1, 0.3)),
                       (25, (0.9, 1, 1.25)), (29, (1.08, 1, 0.92)), (33, (1, 1, 1))])

# ---- 5. Whole face: anticipation squash, then a surprised hop.
fz = face.location.z
track(face, "scale", [(16, (1, 1, 1)), (20, (1.04, 1, 0.95)), (26, (0.97, 1, 1.05)), (32, (1, 1, 1))])
track(face, "location", [(20, (0, 0, fz)), (26, (0, 0, fz + 0.22)), (32, (0, 0, fz - 0.03)), (36, (0, 0, fz))])

# ---- 6. Sparkle: spins in when the "fact" lands, then a slow twinkle.
track(star, "scale", [(1, tiny()), (24, tiny()), (25, (0.3, 0.3, 0.3)),
                      (31, (1.3, 1.3, 1.3)), (35, (0.95, 0.95, 0.95)), (38, (1, 1, 1)),
                      (60, (1.12, 1.12, 1.12)), (FRAMES, (1, 1, 1))])
track(star, "rotation_euler", [(25, (0, math.radians(-200), 0)), (36, (0, 0, 0))])

# ---- 7. Idle breathe to the end so the last frames are never static.
track(face, "location", [(40, (0, 0, fz)), (58, (0, 0, fz + 0.06)), (FRAMES, (0, 0, fz))])

# Spring-like interpolation: smooth beziers everywhere.
for ob in bpy.data.objects:
    ad = ob.animation_data
    if not ad or not ad.action:
        continue
    curves = []
    act = ad.action
    if hasattr(act, "fcurves"):
        curves = act.fcurves
    else:  # Blender 5 layered actions
        for layer in act.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    curves.extend(bag.fcurves)
    for fc in curves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = kp.handle_right_type = "AUTO_CLAMPED"

os.makedirs(OUT, exist_ok=True)
bpy.ops.render.render(animation=True)
print(f"Rendered {FRAMES} frames to {OUT}")
