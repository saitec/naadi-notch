"""The app icon and the installer's wall, modelled in soft moulded vinyl and rendered with Blender.

    python design/clay.py icon out.png [width] [samples]
    python design/clay.py wall out.png [width] [samples]      needs: pip install bpy numpy

The icon is a chandrabindu: a crescent Moon holding a dot.
"""
import math, sys
import bpy, numpy as np
from mathutils import Vector

what, out = sys.argv[1], sys.argv[2]
width = int(sys.argv[3]) if len(sys.argv) > 3 else 640
samples = int(sys.argv[4]) if len(sys.argv) > 4 else 48

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def put(o): scene.collection.objects.link(o); return o

def vinyl(name, rgb, rough=0.36, coat=0.35, grain=0.05, soft=0.10):
    """sRGB 0-255 in, a moulded material with the faintest skin out."""
    c = [(v / 255 / 12.92 if v / 255 <= 0.04045 else ((v / 255 + 0.055) / 1.055) ** 2.4) for v in rgb]
    m = bpy.data.materials.new(name); m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links; s = n["Principled BSDF"]
    for k, v in {"Base Color": (*c, 1), "Roughness": rough, "Coat Weight": coat, "Coat Roughness": 0.18, "Subsurface Weight": soft, "Subsurface Scale": 0.05}.items(): s.inputs[k].default_value = v
    where, noise, bump = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeTexNoise"), n.new("ShaderNodeBump")
    noise.inputs["Scale"].default_value = 95; noise.inputs["Detail"].default_value = 3
    bump.inputs["Strength"].default_value = grain; bump.inputs["Distance"].default_value = 0.02
    l.new(where.outputs["Position"], noise.inputs["Vector"]); l.new(noise.outputs[0], bump.inputs["Height"]); l.new(bump.outputs[0], s.inputs["Normal"])
    return m

INDIGO, LILAC, MARIGOLD = vinyl("indigo", (66, 70, 160)), vinyl("lilac", (158, 160, 222)), vinyl("marigold", (246, 168, 58))
CREAM, INK = vinyl("cream", (250, 246, 238), 0.34), vinyl("ink", (34, 34, 42), 0.32)
WALL = vinyl("wall", (232, 230, 226), 0.8, 0.0, 0.22, 0.0)

def solid(name, verts, faces, m):
    d = bpy.data.meshes.new(name); d.from_pydata([tuple(v) for v in verts], [], faces); d.shade_smooth(); d.materials.append(m)
    return put(bpy.data.objects.new(name, d))

def tube(points, radii, m, sides=64):
    """The skin around a row of balls: a soft tube that can swell, with round ends."""
    p, r = np.array(points, float), np.array(radii, float)
    t = np.gradient(p, axis=0); step = np.linalg.norm(t, axis=1); t /= step[:, None]
    lean = np.clip(np.gradient(r) / step, -0.95, 0.95)                       # how fast it swells
    first, last = np.linspace(math.pi / 2, math.asin(lean[0]), 16)[:-1], np.linspace(math.asin(-lean[-1]), math.pi / 2, 16)[1:]
    centre = np.vstack([p[0] - np.outer(np.sin(first), t[0]) * r[0], p - t * (r * lean)[:, None], p[-1] + np.outer(np.sin(last), t[-1]) * r[-1]])
    r = np.maximum(np.concatenate([r[0] * np.cos(first), r * np.sqrt(1 - lean ** 2), r[-1] * np.cos(last)]), 1e-4)
    t = np.vstack([[t[0]] * len(first), t, [t[-1]] * len(last)])
    side = np.cross(t, [0, 0, 1.0]); side /= np.linalg.norm(side, axis=1)[:, None]; up = np.cross(side, t)
    a = np.linspace(0, 2 * math.pi, sides, endpoint=False)
    v = (centre[:, None] + r[:, None, None] * (np.cos(a)[None, :, None] * side[:, None] + np.sin(a)[None, :, None] * up[:, None])).reshape(-1, 3)
    f = [(i * sides + j, (i + 1) * sides + j, (i + 1) * sides + (j + 1) % sides, i * sides + (j + 1) % sides) for i in range(len(centre) - 1) for j in range(sides)]
    return solid("tube", v, f, m)

def ball(x, y, z, r, m, flat=1.0):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=96, ring_count=48, location=(x, y, z)); o = bpy.context.object
    o.scale.z = flat; o.data.shade_smooth(); o.data.materials.append(m); return o

def outline(w, h, corner, power=2.35, n=24):
    """A rounded rectangle with Apple's kind of corner."""
    a = np.linspace(0, math.pi / 2, n); cx, cy = np.cos(a) ** (2 / power), np.sin(a) ** (2 / power); pts = []
    for q, (sx, sy) in enumerate([(1, 1), (-1, 1), (-1, -1), (1, -1)]):
        for i in (range(n) if q % 2 == 0 else reversed(range(n))): pts.append((sx * (w / 2 - corner + corner * cx[i]), sy * (h / 2 - corner + corner * cy[i])))
    return [q for q, before in zip(pts, pts[-1:] + pts) if math.dist(q, before) > 1e-4]   # doubled points crease

def slab(x, y, z, pts, tall, edge, m, turn=0.0):
    """A flat piece with a fat rounded edge. Its outline stays exactly pts."""
    c = bpy.data.curves.new("slab", "CURVE"); c.dimensions = "2D"; c.fill_mode = "BOTH"
    c.extrude, c.bevel_depth, c.bevel_resolution, c.offset = tall / 2 - edge, edge, 14, -edge
    s = c.splines.new("POLY"); s.points.add(len(pts) - 1); s.use_cyclic_u = True
    for q, (a, b) in zip(s.points, pts): q.co = (a, b, 0, 1)
    o = put(bpy.data.objects.new("slab", c)); o.location, o.rotation_euler.z = (x, y, z + tall / 2), turn; c.materials.append(m); return o

def crescent(x, y, z, size, m, faces=78, hole=0.70, shift=0.46, tip=0.085):
    """One circle with a smaller one cut from it, blown up. It opens towards `faces` degrees."""
    both = 1 + hole                                                          # row of balls that touch both circles
    far = math.acos((both - (both ** 2 - shift ** 2) / (2 * (1 - tip))) / shift)
    a = np.linspace(far, 2 * math.pi - far, 200); reach = (both ** 2 - shift ** 2) / (2 * (both - shift * np.cos(a))); a += math.radians(faces)
    return tube(np.stack([x + size * reach * np.cos(a), y + size * reach * np.sin(a), np.full(200, z)], 1), size * (1 - reach), m)

def light(place, look, w, h, power, colour=(1, 1, 1)):
    d = bpy.data.lights.new("l", "AREA"); d.shape, d.size, d.size_y, d.energy, d.color = "RECTANGLE", w, h, power, colour
    o = put(bpy.data.objects.new("l", d)); o.location = place; o.rotation_euler = (Vector(look) - Vector(place)).to_track_quat("-Z", "Y").to_euler()

world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; sky = world.node_tree.nodes["Background"]

if what == "icon":
    # One unit is half the tile; Apple's grid is an 824 point tile on 1024. finish_icon.swift trims the edge.
    wide, tall = 2 * 1024 / 824, 2 * 1024 / 824
    slab(0, 0, -0.5, outline(2.02, 2.02, 0.46), 0.5, 0.12, INDIGO)
    crescent(0, -0.035, 0.17, 0.71, CREAM)
    ball(0.062, 0.30, 0.24, 0.27, MARIGOLD)
    light((-2.6, 3.0, 3.6), (0, 0, 0), 2.6, 2.6, 205, (1.0, 0.97, 0.93)); light((3.6, 0.5, 2.6), (0, 0, 0), 1.0, 3.2, 34, (0.90, 0.92, 1.0))
    sky.inputs[0].default_value, sky.inputs[1].default_value = (0.86, 0.89, 1, 1), 0.42
else:
    # One unit is 100 points of the installer window, measured from its middle.
    W, H = 720, 460; wide, tall = W / 100, H / 100
    def at(x, y): return (x - W / 2) / 100, (H / 2 - y) / 100
    # the wall, with a dent pressed in for the Applications folder
    N, M = 1300, 840; xs, ys = np.linspace(-3.9, 3.9, N), np.linspace(-2.6, 2.6, M); X, Y = np.meshgrid(xs, ys, indexing="ij")
    ax, ay = at(560, 256); qx, qy = np.maximum(np.abs(X - ax) - 0.37, 0), np.maximum(np.abs(Y - ay) - 0.37, 0)
    gap = (qx ** 2.35 + qy ** 2.35) ** (1 / 2.35); t = np.clip((0.33 - gap) / 0.085, 0, 1); Z = -0.12 * t * t * (3 - 2 * t)
    i, j = np.meshgrid(np.arange(N - 1), np.arange(M - 1), indexing="ij"); k = (i * M + j).ravel()
    solid("wall", np.stack([X, Y, Z], -1).reshape(-1, 3), np.stack([k, k + M, k + M + 1, k + 1], 1).tolist(), WALL)
    # the tray the app sits on, and the arrow that leaves it
    x, y = at(200, 256); slab(x, y, 0, outline(1.24, 1.24, 0.35), 0.20, 0.09, MARIGOLD)
    s = np.linspace(0, 1, 90)[:, None]; a, b, c, d = [np.array(at(*q)) for q in ((246, 222), (292, 128), (410, 146), (462, 244))]
    path = (1 - s) ** 3 * a + 3 * (1 - s) ** 2 * s * b + 3 * (1 - s) * s ** 2 * c + s ** 3 * d
    tube(np.hstack([path, np.full((90, 1), 0.24)]), [0.082] * 90, CREAM)
    way = math.atan2(*(path[-1] - path[-6])[::-1])
    for turn in (2.42, -2.42):
        tip = path[-1] + 0.02 * np.array([math.cos(way), math.sin(way)]); e = tip + 0.36 * np.array([math.cos(way + turn), math.sin(way + turn)]); u = np.linspace(0, 1, 20)[:, None]
        tube(np.hstack([tip + (e - tip) * u, np.full((20, 1), 0.24)]), [0.082] * 20, CREAM)
    # the sky's pieces
    x, y = at(88, 92); ball(x, y, 0.36, 0.40, MARIGOLD)                                      # Saturn
    a = np.linspace(0, 2 * math.pi, 200); tilt = math.radians(24); rx, ry = 0.70 * np.cos(a), 0.24 * np.sin(a)
    tube(np.stack([x + rx * math.cos(tilt) - ry * math.sin(tilt), y + rx * math.sin(tilt) + ry * math.cos(tilt), 0.36 - 0.46 * np.sin(a)], 1), [0.066] * 200, CREAM)
    x, y = at(258, 72); slab(x, y, 0, outline(1.30, 0.50, 0.25, 2), 0.28, 0.13, INK)        # the notch
    ball(x - 0.40, y, 0.28, 0.105, MARIGOLD, 0.6); tube([(x - 0.16 + 0.03 * i, y, 0.28) for i in range(21)], [0.035] * 21, CREAM)
    x, y = at(72, 388); g = math.radians(-9); slab(x, y, 0, outline(1.02, 1.02, 0.26), 0.24, 0.10, LILAC, g)   # the chart
    def line(p, q):
        r = lambda v: (x + v[0] * math.cos(g) - v[1] * math.sin(g), y + v[0] * math.sin(g) + v[1] * math.cos(g), 0.245)
        P, Q = np.array(r(p)), np.array(r(q)); tube([P + (Q - P) * f for f in np.linspace(0, 1, 12)], [0.026] * 12, CREAM)
    e = 0.31
    for p, q in (((-e, -e), (e, -e)), ((e, -e), (e, e)), ((e, e), (-e, e)), ((-e, e), (-e, -e)), ((-e, -e), (e, e)), ((-e, e), (e, -e)), ((0, e), (e, 0)), ((e, 0), (0, -e)), ((0, -e), (-e, 0)), ((-e, 0), (0, e))): line(p, q)
    x, y = at(396, 58); crescent(x, y, 0.12, 0.27, INDIGO, 146)
    x, y = at(20, 236); ball(x, y, 0.30, 0.34, INDIGO)                                       # Rahu, half off the wall
    for px, py, r, m in ((118, 186, 0.105, LILAC), (330, 118, 0.085, MARIGOLD), (150, 372, 0.075, MARIGOLD), (172, 128, 0.06, INDIGO), (152, 428, 0.10, INDIGO), (424, 116, 0.05, MARIGOLD)):
        x, y = at(px, py); ball(x, y, r, r, m)
    light((-5.4, 6.4, 8.0), (0.4, 0, 0), 4.0, 4.0, 1020, (1.0, 0.975, 0.94)); light((5.0, 1.0, 4.0), (0, 0, 0), 1.6, 4.0, 90, (0.92, 0.94, 1.0))
    sky.inputs[0].default_value, sky.inputs[1].default_value = (0.93, 0.95, 1, 1), 0.44

cam = bpy.data.cameras.new("eye"); cam.type = "ORTHO"; cam.ortho_scale = max(wide, tall)
eye = put(bpy.data.objects.new("eye", cam)); eye.location.z = 9; scene.camera = eye
r = scene.render; r.engine = "CYCLES"; r.resolution_x, r.resolution_y = width, round(width * tall / wide); r.film_transparent = True
r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGBA"; r.filepath = out
c = scene.cycles; c.device = "CPU"; c.samples = samples; c.use_denoising = True; c.max_bounces = 6
scene.view_settings.view_transform = "Standard"
bpy.ops.render.render(write_still=True)
