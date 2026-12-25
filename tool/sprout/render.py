"""Renders Sprout, the onboarding character. Needs Blender 4.2 or newer.

    blender -b -P render.py -- <pose> <output folder> [frame ...]

Poses: wave, peek, read, and icon, which has just one frame. Without frame numbers it renders the whole loop and,
as a picture of its own, the shadow on the floor ("shadow" for just that).
See build.sh for turning the frames into the app's images.
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

FPS, SECONDS = 20, 4
FRAMES = FPS * SECONDS
SIZE = {"wave": (760, 800), "peek": (640, 480), "read": (760, 760), "icon": (1536, 1536)}

pose, out, *only = sys.argv[sys.argv.index("--") + 1 :]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


# ---------------------------------------------------------------- materials
def srgb(h):
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(
        x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c
    ) + (1,)


def material(color, rough=0.55, soft=0.15, coat=0.0):
    m = bpy.data.materials.new(color)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"].inputs
    b["Base Color"].default_value = srgb(color)
    b["Roughness"].default_value = rough
    b["Subsurface Weight"].default_value = soft
    b["Subsurface Radius"].default_value = (0.3, 0.15, 0.08)
    b["Subsurface Scale"].default_value = 0.3
    b["Coat Weight"].default_value = coat
    return m


SKIN = material("FFB51F")
BELLY = material("FFDF9A")
LEAF = material("2FA866")
EYE = material("1B1420", 0.12, 0, 1)
WHITE = material("FFFFFF", 0.3, 0)
CHEEK = material("FF7F6E")
BLUE = material("3F6BFF", 0.4)
RED = material("FF5B4A", 0.5)
PAPER = material("FFF6E6")
GOLD = material("FFC93C", 0.3, 0, 0.4)
HOLE = bpy.data.materials.new("hole")
HOLE.use_nodes = True
_n = HOLE.node_tree
_n.nodes.clear()
_n.links.new(
    _n.nodes.new("ShaderNodeOutputMaterial").inputs[0],
    _n.nodes.new("ShaderNodeHoldout").outputs[0],
)


# ------------------------------------------------------------------- shapes
def done(o, m):
    bpy.ops.object.shade_smooth()
    if m:
        o.data.materials.append(m)
    return o


def ball(at, scale, m=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=48, ring_count=24, location=at, rotation=rot
    )
    o = bpy.context.object
    o.scale = scale
    return done(o, m)


def limb(a, b, r, m=None):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=48, radius=r, depth=d.length, location=(a + b) / 2
    )
    o = bpy.context.object
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    done(o, m)
    return [o, ball(a, (r,) * 3, m), ball(b, (r,) * 3, m)]


def bevel(o, width):
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments = width, 6
    return o


def box(at, size, rot, m, round_=0.07):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return done(bevel(o, round_), m)


def disc(at, r, depth, rot, m, round_=0.05):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=64, radius=r, depth=depth, location=at, rotation=rot
    )
    return done(bevel(bpy.context.object, round_), m)


def ring(at, r, thick, rot, m):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=r, minor_radius=thick, major_segments=64, location=at, rotation=rot
    )
    return done(bpy.context.object, m)


def fuse(parts, m):
    """Melts the parts into one soft body."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    o = bpy.context.object
    r = o.modifiers.new("r", "REMESH")
    r.mode, r.voxel_size, r.use_smooth_shade = "VOXEL", 0.03, True
    s = o.modifiers.new("s", "SMOOTH")
    s.iterations, s.factor = 18, 0.6
    o.data.materials.clear()
    o.data.materials.append(m)
    return o


class Group:
    """Everything made inside `with` hangs from one empty."""

    def __init__(self, at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
        self.at, self.rot, self.scale = at, rot, scale

    def __enter__(self):
        self.before = set(bpy.data.objects)

    def __exit__(self, *_):
        e = bpy.data.objects.new("group", None)
        scene.collection.objects.link(e)
        for o in set(bpy.data.objects) - self.before:
            if o is not e and o.parent is None:
                o.parent = e
        e.location, e.rotation_euler, e.scale = self.at, self.rot, self.scale


# ---------------------------------------------------------------- character
def cycle(t, times=1, shift=0.0):
    """A sine that fits `times` whole turns in the loop."""
    return math.sin(2 * math.pi * (times * t / SECONDS + shift))


def eyelids(t):
    d = min(abs(t - 1.3), abs(t - 3.35))
    return max(0.08, min(1, d / 0.12))


def eyes(t, look=(0, 0), z=2.55):
    lid = eyelids(t)
    for x in (-0.36, 0.36):
        at = Vector((x + look[0], -0.9, z + look[1]))
        ball(at, (0.115, 0.07, 0.155 * lid), EYE)
        if lid > 0.5:
            ball(at + Vector((0.04, -0.066, 0.055 * lid)), (0.034, 0.02, 0.038), WHITE)


def cheeks(z=2.3):
    for s in (-1, 1):
        ball((0.70 * s, -0.735, z), (0.16, 0.05, 0.10), CHEEK, (0, 0, 0.75 * s))


def laugh():
    o = ball((0, -0.925, 2.40), (0.21, 0.07, 0.25), EYE)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(
        bm,
        geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
        plane_co=(0, 0, 0.12),
        plane_no=(0, 0, 1),
        clear_outer=True,
    )
    bmesh.ops.contextual_create(bm, geom=[e for e in bm.edges if e.is_boundary])
    bm.to_mesh(o.data)
    ball((0, -0.972, 2.215), (0.115, 0.03, 0.055), CHEEK)


def line(points, thick=0.028):
    """A round-ended line in the colour of the eyes."""
    c = bpy.data.curves.new("line", "CURVE")
    c.dimensions, c.bevel_depth, c.bevel_resolution = "3D", thick, 8
    spline = c.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for p, at in zip(spline.points, points):
        p.co = (*at, 1)
    c.materials.append(EYE)
    scene.collection.objects.link(bpy.data.objects.new("line", c))
    for at in (points[0], points[-1]):
        ball(at, (thick,) * 3, EYE)


def smile(z=2.27):
    points = []
    for i in range(33):
        a = math.pi * (1.18 + 0.64 * i / 32)
        x, dz = 0.17 * math.cos(a), 0.13 * math.sin(a)
        points.append((x, -0.955 + 0.25 * x * x, z + 0.1 + dz))
    line(points)


def smirk(z=2.06):
    """Flat on one side, up on the other."""
    points = []
    for i in range(33):
        t = i / 32
        x = -0.17 + 0.42 * t
        points.append((x, -0.965 + 0.3 * x * x, z + 0.17 * t**2.4 - 0.02 * math.sin(math.pi * t)))
    line(points, 0.032)


def shades(z, y, tilt):
    """Sunglasses, with [tilt] leaning them back."""
    with Group((0, y, z), (tilt, 0, 0)):
        for s in (-1, 1):
            with Group((s * 0.35, 0, 0), (0, -s * 0.05, s * 0.2)):
                box((0, 0, 0), (0.62, 0.13, 0.43), (0, 0, 0), EYE, 0.063)
                box((-0.10, -0.063, 0.01), (0.08, 0.012, 0.26), (0, 0.5, 0), WHITE, 0.004)
                box((0.02, -0.063, 0.01), (0.035, 0.012, 0.26), (0, 0.5, 0), WHITE, 0.004)
            limb((s * 0.62, 0.04, 0.10), (s * 0.98, 0.72, 0.02), 0.042, EYE)
        limb((-0.08, -0.02, 0.09), (0.08, -0.02, 0.09), 0.045, EYE)


def leaves(t, stem=0.55):
    """Two leaves that lag a little behind the body."""
    tip = 0.05 + 0.05 * cycle(t, 1, -0.12)
    limb((0, 0, 3.2), (tip, 0, 3.2 + stem), 0.075, LEAF)
    for s in (1, -1):
        lift = 0.55 + 0.10 * cycle(t, 2, -0.1 if s > 0 else 0.0)
        ball(
            (tip + 0.48 * s * math.cos(lift - 0.55), 0, 3.43 + stem + 0.3 * (lift - 0.55)),
            (0.52, 0.2, 0.27),
            LEAF,
            (0, -s * lift, 0.18 * s),
        )


TORSO = [((0, 0, 1.35), (1.25, 1.08, 1.2)), ((0, 0, 2.35), (1.02, 0.92, 0.98))]


def torso():
    return [ball(at, scale) for at, scale in TORSO]


def coin(at, rot, r=0.42):
    with Group(at, rot):
        flat = (math.pi / 2, 0, 0)
        disc((0, 0, 0), r, 0.17, flat, GOLD)
        for y in (-0.085, 0.085):
            ring((0, y, 0), r * 0.74, 0.03, flat, GOLD)


def dumbbell(at, rot, scale=1.0):
    with Group(at, rot, (scale,) * 3):
        limb((-0.6, 0, 0), (0.6, 0, 0), 0.11, PAPER)
        for x, r, w in (
            (-0.62, 0.46, 0.24),
            (-0.86, 0.33, 0.2),
            (0.62, 0.46, 0.24),
            (0.86, 0.33, 0.2),
        ):
            disc((x, 0, 0), r, w, (0, math.pi / 2, 0), BLUE, 0.08)


def wave(t):
    breath = 0.012 * cycle(t, 2)
    with Group((0, 0, 0), (0, 0.035 * cycle(t, 1), 0), (1 - breath, 1 - breath, 1 + breath)):
        a = 0.86 + 0.34 * cycle(t, 4)
        shoulder = Vector((-0.98, -0.15, 1.78))
        hand = shoulder + 1.02 * Vector((-math.cos(a), -0.32, math.sin(a)))
        parts = torso() + limb(shoulder, hand, 0.27)
        parts += limb((1.0, -0.25, 1.55), (1.30, -1.05, 0.92), 0.25)
        parts += limb((1.30, -1.18, 0.86), (1.30, -1.42, 1.12), 0.17)
        parts += [ball((s * 0.55, -0.35, 0.25), (0.46, 0.62, 0.32)) for s in (-1, 1)]
        fuse(parts, SKIN)
        ball((0, -0.60, 1.28), (0.86, 0.62, 0.80), BELLY)
        eyes(t)
        cheeks()
        laugh()
        leaves(t)
        turn = (0.18, 0.10, -0.42)
        box((1.38, -1.08, 1.62), (0.95, 0.28, 1.22), turn, RED)
        box((1.435, -1.055, 1.62), (0.93, 0.19, 1.12), turn, PAPER, 0.03)
    dumbbell((-1.62, 0.1, 0.44), (0.0, 0.0, 0.5), 0.9)
    bob = 0.09 * cycle(t, 1)
    coin((1.62, 0.25, 3.55 + bob), (0.12, 0, 2 * math.pi * t / SECONDS + 0.5))
    coin((-1.62, 0.35, 3.62 - bob), (-0.1, 0, -2 * math.pi * t / SECONDS - 0.6), 0.3)


# Where the top of the list crosses the picture.
EDGE = 1.80


def peek(t):
    with Group((0, 0, 0.05 * cycle(t, 1) - 0.05), (0.05, 0.03 * cycle(t, 1, 0.25), 0)):
        fuse(torso(), SKIN)
        # Glances along the list, left and right.
        g = max(-1, min(1, 1.8 * cycle(t, 1)))
        eyes(t, (0.07 * g, -0.05), 2.52)
        cheeks(2.27)
        smile(2.2)
        leaves(t)
    for s in (-1, 1):
        fuse(
            limb((s * 0.95, -0.6, EDGE + 0.02), (s * 1.12, -1.42, EDGE + 0.12), 0.22)
            + limb((s * 1.12, -1.42, EDGE + 0.10), (s * 1.12, -1.56, EDGE - 0.20), 0.225),
            SKIN,
        )
    bpy.ops.mesh.primitive_plane_add(
        size=1, location=(0, -1.34, EDGE - 5), rotation=(math.pi / 2, 0, 0)
    )
    o = bpy.context.object
    o.scale = (20, 10, 1)
    o.data.materials.append(HOLE)


def read(t):
    breath = 0.012 * cycle(t, 2)
    with Group((-0.25, 0, -0.18), (0, 0.03 * cycle(t, 1), 0), (1 - breath, 1 - breath, 1 + breath)):
        parts = torso()
        for s in (-1, 1):
            parts += limb((s * 0.98, -0.35, 1.65), (s * 0.98, -1.35, 1.18), 0.24)
            parts += [ball((s * 0.72, -0.95, 0.42), (0.42, 0.55, 0.42))]
        fuse(parts, SKIN)
        # Reading along the lines.
        g = cycle(t, 2)
        eyes(t, (0.05 * g, -0.06), 2.55)
        for s in (-1, 1):
            ring((s * 0.37, -1.0, 2.52), 0.255, 0.032, (math.pi / 2, 0, 0), EYE)
            limb((s * 0.62, -0.98, 2.56), (s * 0.93, -0.55, 2.62), 0.026, EYE)
        limb((-0.12, -1.02, 2.56), (0.12, -1.02, 2.56), 0.026, EYE)
        cheeks(2.24)
        smile(2.12)
        leaves(t)
        with Group((0, -1.52, 1.22), (-0.30 + 0.02 * cycle(t, 1), 0, 0)):
            for s in (-1, 1):
                turn = (0, 0, -0.30 * s)
                box((s * 0.47, 0.15, 0), (0.96, 0.09, 1.16), turn, RED, 0.04)
                box((s * 0.46, 0.235, 0.02), (0.88, 0.10, 1.06), turn, PAPER, 0.03)
            limb((0, 0.0, -0.53), (0, 0.0, 0.53), 0.075, RED)
        for s in (-1, 1):
            limb((s * 0.93, -1.42, 1.02), (s * 0.80, -1.60, 1.16), 0.15, SKIN)
    # Savings, stacked. One more coin is always on its way.
    for i, (dx, dy) in enumerate(((0, 0), (0.05, 0.02), (-0.03, 0.03), (0.02, -0.02))):
        at = (1.72 + dx, -0.55 + dy, 0.10 + 0.19 * i)
        disc(at, 0.44, 0.17, (0, 0, 0), GOLD)
        ring((at[0], at[1], at[2] + 0.085), 0.325, 0.03, (0, 0, 0), GOLD)
    coin((1.74, -0.5, 1.72 + 0.1 * cycle(t, 1)), (0.12, 0, 2 * math.pi * t / SECONDS + 0.4), 0.42)


def icon(t):
    """Looking cool. The middle two thirds is what an icon shows."""
    parts = torso() + limb((-0.98, -0.15, 1.70), (-1.47, -0.45, 2.40), 0.26)
    parts += limb((1.02, -0.15, 1.72), (1.50, -0.35, 1.22), 0.23)
    parts += limb((1.50, -0.35, 1.22), (1.10, -0.72, 0.92), 0.22)
    fuse(parts, SKIN)
    ball((0, -0.60, 1.28), (0.86, 0.62, 0.80), BELLY)
    shades(2.60, -1.02, 0.02)
    cheeks(2.24)
    smirk(2.05)
    leaves(t, 0.34)


POSES = {"wave": wave, "peek": peek, "read": read, "icon": icon}
FLOOR = pose in ("wave", "read")


# -------------------------------------------------------------------- stage
def stage():
    if FLOOR:
        bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, -0.03))
        bpy.context.object.is_shadow_catcher = True

    def area(at, size, power, color):
        light = bpy.data.lights.new("area", "AREA")
        light.size, light.energy, light.color = size, power, color
        o = bpy.data.objects.new("area", light)
        scene.collection.objects.link(o)
        o.location = at
        o.rotation_euler = (
            (Vector((0, 0, 1.8)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        )

    area((-4.5, -5, 7), 4, 560, (1, 0.95, 0.88))
    area((5, -3.5, 3.5), 5, 170, (0.85, 0.88, 1))
    area((2.5, 4, 6), 3, 460, (1, 0.85, 0.8))
    cam = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    scene.collection.objects.link(cam)
    z, lens, aim = {
        "wave": (2.7, 72, 2.02),
        "peek": (2.75, 86, 2.72),
        "read": (2.7, 78, 2.0),
        "icon": (2.7, 67, 2.52),
    }[pose]
    cam.location, cam.data.lens = (0, -11, z), lens
    cam.rotation_euler = (
        (Vector((0, 0, aim)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    )
    scene.camera = cam


world = bpy.data.worlds.new("world")
scene.world = world
world.use_nodes = True
sky = world.node_tree.nodes["Background"].inputs
sky[0].default_value, sky[1].default_value = srgb("E4DBFF"), 0.65

scene.render.engine = "CYCLES"
# Smooth clay needs few samples; more of them look the same after denoising.
scene.cycles.samples = 20
scene.cycles.adaptive_threshold = 0.03
scene.cycles.max_bounces = 4
scene.cycles.use_denoising = True
scene.cycles.denoising_prefilter = "FAST"
scene.cycles.denoising_quality = "BALANCED"
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA", "METAL", "HIP"):
    try:
        prefs.compute_device_type = kind
        prefs.get_devices()
    except Exception:
        continue
    if any(d.type == kind for d in prefs.devices):
        for d in prefs.devices:
            d.use = d.type == kind
        scene.cycles.device = "GPU"
        break
scene.render.resolution_x, scene.render.resolution_y = SIZE[pose]
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

def fade_shadow(path):
    """Lets the floor shadow die out before the edge of the picture."""
    image = bpy.data.images.load(path)
    w, h = image.size
    px = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    x = np.minimum(np.arange(w), np.arange(w)[::-1]) / (w * 0.22)
    y = np.arange(h) / (h * 0.12)
    near = np.minimum(1, x)[None, :] * np.minimum(1, y)[:, None]
    fade = near * near * (3 - 2 * near)
    shadow = px[..., :3].max(axis=2) < 0.02
    px[..., 3] *= np.where(shadow, fade, 1)
    image.pixels.foreach_set(px.ravel())
    image.save()
    bpy.data.images.remove(image)


def draw(name, t, shadow_only=False):
    path = os.path.join(out, f"{pose}-{name}.png")
    if os.path.exists(path):
        return
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for kind in (bpy.data.meshes, bpy.data.curves, bpy.data.lights, bpy.data.cameras):
        for data in list(kind):
            kind.remove(data)
    POSES[pose](t)
    if shadow_only:
        for o in bpy.data.objects:
            o.visible_camera = False
    stage()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    if FLOOR:
        fade_shadow(path)


for frame in [f for f in only if f != "shadow"] or (
    [] if only else range(1 if pose == "icon" else FRAMES)
):
    draw(f"{int(frame):03}", int(frame) / FPS)
if FLOOR and (not only or "shadow" in only):
    draw("shadow", 0, shadow_only=True)
