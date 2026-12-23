# Рендер «фотографий» игры в Blender (модуль bpy, Cycles).
# python render_photos.py OUT_DIR ASSETS_DIR сцена [сцена...]
import bpy, time, sys, math, random, os
from mathutils import Vector
OUT, ASSETS = sys.argv[1], sys.argv[2]
FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'fonts')
D = math.radians

def reset(w=1280, h=960, spp=64):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'; s.cycles.samples = spp; s.cycles.use_denoising = True
    s.cycles.max_bounces = 6; s.cycles.volume_bounces = 0
    k = float(os.environ.get('SCALE', '1')); s.cycles.samples = max(8, int(spp * float(os.environ.get('SPPK', '0.5'))))
    s.render.resolution_x, s.render.resolution_y = int(w * k), int(h * k)
    s.render.threads_mode = 'FIXED'; s.render.threads = int(os.environ.get('THREADS', '2'))
    s.view_settings.view_transform = 'AgX'
    s.world = bpy.data.worlds.new('w')
    random.seed(7)
    return s

def world(col, power=1.0, fog=0.0, fogcol=(1, 1, 1)):
    w = bpy.context.scene.world
    try: w.use_nodes = True
    except Exception: pass
    n, l = w.node_tree.nodes, w.node_tree.links
    bg = n.get('Background') or n.new('ShaderNodeBackground')
    out = n.get('World Output') or n.new('ShaderNodeOutputWorld')
    l.new(bg.outputs[0], out.inputs['Surface'])
    bg.inputs[1].default_value = power
    if isinstance(col[0], tuple):
        tc = n.new('ShaderNodeTexCoord'); sep = n.new('ShaderNodeSeparateXYZ'); r = n.new('ShaderNodeValToRGB')
        l.new(tc.outputs['Generated'], sep.inputs[0]); l.new(sep.outputs['Z'], r.inputs[0]); l.new(r.outputs[0], bg.inputs[0])
        r.color_ramp.elements[0].color = (*col[0], 1); r.color_ramp.elements[1].color = (*col[-1], 1); r.color_ramp.elements[1].position = 0.6
        for i, c in enumerate(col[1:-1]):
            e = r.color_ramp.elements.new(0.12 * (i + 1)); e.color = (*c, 1)
    else:
        bg.inputs[0].default_value = (*col, 1)

def fogbox(density, col=(0.8, 0.9, 1), size=(120, 160, 40), loc=(0, 40, 18), aniso=0.4):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); o = bpy.context.object; o.scale = size
    m = bpy.data.materials.new('fog'); m.use_nodes = True; n = m.node_tree.nodes; n.clear()
    v = n.new('ShaderNodeVolumeScatter'); v.inputs['Density'].default_value = density; v.inputs['Color'].default_value = (*col, 1); v.inputs['Anisotropy'].default_value = aniso
    out = n.new('ShaderNodeOutputMaterial'); m.node_tree.links.new(v.outputs[0], out.inputs['Volume'])
    o.data.materials.append(m)

def mat(col, rough=0.6, metal=0.0, var=0.25, scale=6.0, bump=0.15, emit=None, es=1.0, alpha=None, trans=0.0):
    m = bpy.data.materials.new('m'); m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links; p = n['Principled BSDF']
    p.inputs['Base Color'].default_value = (*col, 1); p.inputs['Roughness'].default_value = rough; p.inputs['Metallic'].default_value = metal
    if trans: p.inputs['Transmission Weight'].default_value = trans
    if emit:
        p.inputs['Emission Color'].default_value = (*emit, 1); p.inputs['Emission Strength'].default_value = es
    elif var:
        t = n.new('ShaderNodeTexCoord'); q = n.new('ShaderNodeTexNoise'); q.inputs['Scale'].default_value = scale; q.inputs['Detail'].default_value = 8
        r = n.new('ShaderNodeValToRGB'); l.new(t.outputs['Object'], q.inputs['Vector']); l.new(q.outputs[0], r.inputs[0])
        r.color_ramp.elements[0].position = 0.35; r.color_ramp.elements[1].position = 0.7
        r.color_ramp.elements[0].color = (*[c * (1 - var) for c in col], 1); r.color_ramp.elements[1].color = (*[min(1, c * (1 + var)) for c in col], 1)
        l.new(r.outputs[0], p.inputs['Base Color'])
        if bump:
            b = n.new('ShaderNodeBump'); b.inputs['Strength'].default_value = bump; l.new(q.outputs[0], b.inputs['Height']); l.new(b.outputs[0], p.inputs['Normal'])
    return m

def planks(c1, c2, scale=1.0, rough=0.6, brick=False, bw=2.2, rh=0.16, mortar=(0.02, 0.015, 0.01), axis='XY'):
    m = bpy.data.materials.new('pl'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; p = n['Principled BSDF']
    t = n.new('ShaderNodeTexCoord'); mp = n.new('ShaderNodeMapping'); b = n.new('ShaderNodeTexBrick')
    if axis == 'XZ': mp.inputs['Rotation'].default_value = (D(-90), 0, 0)
    if axis == 'YZ': mp.inputs['Rotation'].default_value = (D(-90), 0, D(0)); mp.inputs['Rotation'].default_value = (0, D(90), D(90))
    b.inputs['Color1'].default_value = (*c1, 1); b.inputs['Color2'].default_value = (*c2, 1); b.inputs['Mortar'].default_value = (*mortar, 1)
    b.inputs['Scale'].default_value = scale; b.inputs['Brick Width'].default_value = bw; b.inputs['Row Height'].default_value = rh; b.inputs['Mortar Size'].default_value = 0.008
    l.new(t.outputs['Object'], mp.inputs[0]); l.new(mp.outputs[0], b.inputs[0])
    q = n.new('ShaderNodeTexNoise'); q.inputs['Scale'].default_value = 9; q.inputs['Detail'].default_value = 10; l.new(mp.outputs[0], q.inputs[0])
    x = n.new('ShaderNodeMixRGB'); x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 0.7; l.new(b.outputs[0], x.inputs[1]); l.new(q.outputs[0], x.inputs[2])
    l.new(x.outputs[0], p.inputs['Base Color']); p.inputs['Roughness'].default_value = rough
    bu = n.new('ShaderNodeBump'); bu.inputs['Strength'].default_value = 0.35; l.new(x.outputs[0], bu.inputs['Height']); l.new(bu.outputs[0], p.inputs['Normal'])
    return m

def put(m):
    o = bpy.context.object
    if m: o.data.materials.append(m)
    return o

def box(loc, size, m, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot); o = put(m); o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        b = o.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = 3
    return o

def cyl(loc, r, h, m, r2=None, rot=(0, 0, 0), v=48, smooth=True):
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r, radius2=r if r2 is None else r2, depth=h, location=loc, rotation=rot); o = put(m)
    if smooth:
        for f in o.data.polygons: f.use_smooth = len(f.vertices) == 4
    return o

def ball(loc, r, m, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=40, ring_count=24); o = put(m); o.scale = scale
    bpy.ops.object.shade_smooth(); return o

def rock(loc, r, m, scale=(1, 1, 0.5), seed=0, k=0.5):
    bpy.ops.mesh.primitive_ico_sphere_add(radius=r, subdivisions=5, location=loc); o = put(m); o.scale = scale
    t = bpy.data.textures.new('t', 'CLOUDS'); t.noise_scale = r * 0.45; t.noise_depth = 4
    d = o.modifiers.new('d', 'DISPLACE'); d.texture = t; d.strength = r * k; d.texture_coords = 'GLOBAL'
    return o

def text(s, loc, size, m, rot=(D(90), 0, 0), font='anton', extrude=0.003, align='CENTER'):
    c = bpy.data.curves.new('t', 'FONT'); c.body = s; c.size = size; c.extrude = extrude; c.align_x = align; c.align_y = 'CENTER'
    p = os.path.join(ASSETS, 'anton.ttf') if font == 'anton' else os.path.join(FONTS, font + '.ttf')
    c.font = bpy.data.fonts.load(p); o = bpy.data.objects.new('t', c); o.location = loc; o.rotation_euler = rot
    bpy.context.collection.objects.link(o); c.materials.append(m); return o

def light(kind, loc, power, col=(1, 1, 1), size=0.5, target=None, spot=60, blend=0.5):
    d = bpy.data.lights.new('l', kind); d.energy = power; d.color = col
    if kind == 'AREA': d.size = size
    elif kind == 'SUN': d.angle = size
    else: d.shadow_soft_size = size
    if kind == 'SPOT': d.spot_size = D(spot); d.spot_blend = blend
    o = bpy.data.objects.new('l', d); o.location = loc; bpy.context.collection.objects.link(o)
    if target: o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return o

def cam(loc, target, lens=35, roll=0, dof=None, f=2.8):
    c = bpy.data.cameras.new('c'); c.lens = lens; o = bpy.data.objects.new('c', c); o.location = loc
    q = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y'); o.rotation_euler = q.to_euler(); o.rotation_euler.rotate_axis('Z', D(roll))
    if dof: c.dof.use_dof = True; c.dof.focus_distance = dof; c.dof.aperture_fstop = f
    bpy.context.collection.objects.link(o); bpy.context.scene.camera = o; return o

def water(col=(0.01, 0.03, 0.035), rough=0.08, y=0, size=400, wave=0.5, scale=1.2, z=0.0):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, y, z)); m = mat(col, rough, var=0)
    n, l = m.node_tree.nodes, m.node_tree.links; t = n.new('ShaderNodeTexCoord'); mp = n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (0.6, 1.6, 1)
    q = n.new('ShaderNodeTexNoise'); q.inputs['Scale'].default_value = scale; q.inputs['Detail'].default_value = 6
    b = n.new('ShaderNodeBump'); b.inputs['Strength'].default_value = wave; b.inputs['Distance'].default_value = 0.35
    l.new(t.outputs['Object'], mp.inputs[0]); l.new(mp.outputs[0], q.inputs[0]); l.new(q.outputs[0], b.inputs['Height']); l.new(b.outputs[0], n['Principled BSDF'].inputs['Normal'])
    return put(m)

def person(loc, rot=0, coat=(0.02, 0.02, 0.025), s=1.0, hood=True):
    m = mat(coat, 0.7, scale=12); x, y, z = loc
    for d in (-0.1, 0.1):
        cyl((x + d * math.cos(rot) * s, y + d * math.sin(rot) * s, z + 0.4 * s), 0.09 * s, 0.8 * s, m, 0.1 * s)
    cyl((x, y, z + 1.02 * s), 0.3 * s, 0.95 * s, m, 0.17 * s)
    ball((x, y, z + 1.44 * s), 0.215 * s, m, (1.05, 0.75, 0.6))
    for d in (-1, 1):
        cyl((x + d * 0.27 * math.cos(rot) * s, y + d * 0.27 * math.sin(rot) * s, z + 1.1 * s), 0.065 * s, 0.75 * s, m, 0.075 * s, rot=(0, D(-10 * d) * math.cos(rot), 0))
    ball((x, y, z + 1.67 * s), 0.13 * s, m if hood else mat((0.35, 0.22, 0.16)), (0.95, 1.05, 1.2))

def lighthouse(x, y, z, s=1.0, lit=True, beam=0):
    w = mat((0.75, 0.74, 0.7), 0.7, scale=1.5, var=0.12); r = mat((0.45, 0.06, 0.04), 0.6, var=0.2); k = mat((0.03, 0.035, 0.04), 0.5)
    def rad(h): return (2.6 - 0.085 * h) * s
    for i in range(6):
        h = i * 2.4; cyl((x, y, z + (h + 1.2) * s), rad(h), 2.4 * s, w if i % 2 == 0 else r, rad(h + 2.4))
    for i in range(3): box((x, y - rad(3 + 4 * i) * 0.98, z + (3 + 4 * i) * s), (0.5 * s, 0.2 * s, 0.8 * s), k)
    cyl((x, y, z + 14.5 * s), 2.1 * s, 0.25 * s, k)
    for i in range(18):
        a = i / 18 * math.tau; cyl((x + math.cos(a) * 2 * s, y + math.sin(a) * 2 * s, z + 15 * s), 0.03 * s, 0.9 * s, k, v=8)
    bpy.ops.mesh.primitive_torus_add(location=(x, y, z + 15.45 * s), major_radius=2 * s, minor_radius=0.04 * s); put(k)
    glow = mat((1, 0.8, 0.5), emit=(1, 0.62, 0.22), es=14 if lit else 0.0)
    cyl((x, y, z + 15.7 * s), 1.0 * s, 1.9 * s, glow if lit else mat((0.1, 0.13, 0.14), 0.1))
    for i in range(8):
        a = i / 8 * math.tau; box((x + math.cos(a) * 1.05 * s, y + math.sin(a) * 1.05 * s, z + 15.7 * s), (0.07 * s, 0.07 * s, 1.95 * s), k, (0, 0, a))
    ball((x, y, z + 16.6 * s), 1.25 * s, k, (1, 1, 0.75)); cyl((x, y, z + 17.9 * s), 0.05 * s, 1.0 * s, k, v=8)

def boat(x, y, z, rot, hullc=(0.05, 0.12, 0.16), name='GRACE', reg='ME 4471 K', port=1):
    root = bpy.data.objects.new('boat', None); bpy.context.collection.objects.link(root)
    before = set(bpy.data.objects)
    vs, fs = [], []; st = [(-5, 1.35, 0.0), (-4, 1.5, 0), (-2, 1.6, 0), (0, 1.6, 0.0), (2, 1.5, 0.1), (3.6, 1.05, 0.35), (4.8, 0.5, 0.65), (5.6, 0.04, 0.95)]
    for (px, b, sh) in st:
        for (f, h) in [(0, -0.7), (0.75, -0.45), (0.97, 0.0), (1.0, 1.15 + sh)]:
            vs += [(px, b * f, h), (px, -b * f, h)]
    for i in range(len(st) - 1):
        for j in range(3):
            a = i * 8 + j * 2; c = a + 8
            fs += [(a, c, c + 2, a + 2), (a + 1, a + 3, c + 3, c + 1)]
        a = i * 8; fs += [(a + 6, a + 14, a + 15, a + 7)]
    fs += [(0, 2, 4, 6, 7, 5, 3, 1)]
    me = bpy.data.meshes.new('h'); me.from_pydata(vs, [], fs); o = bpy.data.objects.new('hull', me); bpy.context.collection.objects.link(o)
    me.materials.append(mat(hullc, 0.45, scale=2.5, var=0.35)); 
    wm = mat((0.72, 0.7, 0.64), 0.5, scale=2, var=0.2); red = mat((0.5, 0.08, 0.04), 0.5); dk = mat((0.02, 0.02, 0.02), 0.2, var=0)
    box((1.2, 0, 1.9), (2.6, 2.1, 1.7), wm, bevel=0.06); box((1.2, 0, 2.85), (3.1, 2.5, 0.14), red, bevel=0.03)
    for s in (-1, 1):
        for i in range(2): box((0.6 + i * 1.2, 1.06 * s, 2.15), (0.8, 0.03, 0.6), dk)
        for i in range(-4, 1): cyl((i, 1.45 * s, 1.5), 0.025, 0.75, wm, v=8)
        box((-2, 1.45 * s, 1.88), (4.2, 0.04, 0.04), wm)
        sg = text(reg, (2.05 if s < 0 else 2.05, 1.62 * s, 0.75), 0.52, wm, (D(90), 0, 0 if s < 0 else D(180)), extrude=0.03); sg.rotation_euler.z += D(-3.5 * s) * -1
        text(name, (-3.2, 1.62 * s, 0.75), 0.5, wm, (D(90), 0, 0 if s < 0 else D(180)), extrude=0.03)
    for i in range(3): box((2.55, -0.65 + 0.65 * i, 2.15), (0.03, 0.55, 0.6), dk)
    cyl((-0.6, 0, 3.6), 0.07, 5.0, wm, 0.04); cyl((-2.1, 0, 3.7), 0.045, 4.2, wm, rot=(0, D(-62), 0)); cyl((1.2, 0.5, 3.6), 0.03, 1.5, dk)
    for i in range(3): box((-3.6 + i * 0.8, 0.5, 1.45), (0.7, 0.9, 0.45), mat((0.32, 0.2, 0.08), 0.8), (0, 0, 0.1 * i))
    ball((-4.5, 1.55, 0.9), 0.22, mat((0.8, 0.25, 0.05), 0.5))
    for ob in set(bpy.data.objects) - before: ob.parent = root
    root.location = (x, y, z); root.rotation_euler.z = rot

def house(x, y, z, w, d, h, col, lit=0.5, roof=True):
    box((x, y, z + h / 2), (w, d, h), mat(col, 0.8, scale=1.0, var=0.2))
    if roof:
        o = cyl((x, y, z + h + w * 0.2), max(w, d) * 0.74, w * 0.4, mat((0.05, 0.05, 0.055), 0.8), max(w, d) * 0.12, rot=(0, 0, D(45)), v=4, smooth=False)
    on = mat((1, 1, 1), emit=(1, 0.55, 0.2), es=5); off = mat((0.015, 0.02, 0.025), 0.15, var=0)
    nx, nz = max(1, int(w / 1.3)), max(1, int(h / 1.7))
    for i in range(nx):
        for j in range(nz):
            box((x - w / 2 + (i + 0.5) * w / nx, y - d / 2 - 0.02, z + (j + 0.55) * h / nz), (0.5, 0.05, 0.75), on if random.random() < lit else off)

def pier(length=26, y0=-6, x=0, w=3.2, z=1.0):
    wood = planks((0.2, 0.15, 0.1), (0.13, 0.1, 0.07), 1, 0.7, bw=8, rh=0.25, axis='XY')
    dk = mat((0.07, 0.055, 0.04), 0.85, scale=3, var=0.4)
    o = box((x, y0 + length / 2, z), (w, length, 0.14), wood)
    for i in range(int(length / 3)):
        for s in (-1, 1): cyl((x + s * (w / 2 - 0.1), y0 + 1 + i * 3, z - 0.3), 0.15, 3.4, dk, v=16)

def monitor(x, y, z, glow=(0.2, 0.6, 0.55), es=3, s=1.0):
    p = mat((0.52, 0.47, 0.37), 0.5, scale=1.2, var=0.08, bump=0.03)
    box((x, y + 0.02 * s, z + 0.24 * s), (0.5 * s, 0.1 * s, 0.42 * s), p, bevel=0.02 * s)
    cyl((x, y + 0.26 * s, z + 0.24 * s), 0.2 * s, 0.42 * s, p, 0.13 * s, rot=(D(-90), D(0), D(0)), v=32)
    box((x, y, z + 0.015 * s), (0.3 * s, 0.26 * s, 0.03 * s), p, bevel=0.01 * s)
    scr = mat((0.02, 0.02, 0.02), 0.1, emit=glow, es=es)
    box((x, y - 0.032 * s, z + 0.255 * s), (0.41 * s, 0.01 * s, 0.31 * s), scr, bevel=0.004 * s)
    box((x + 0.2 * s, y - 0.034 * s, z + 0.055 * s), (0.012 * s, 0.01 * s, 0.006 * s), mat((0, 0, 0), emit=(1, 0.5, 0.05), es=10))

def room(w=5, d=5, h=2.7, wall=(0.3, 0.32, 0.28), floor=None):
    wm = mat(wall, 0.85, scale=2, var=0.1)
    box((0, 0, -0.05), (w, d, 0.1), floor or planks((0.25, 0.13, 0.06), (0.17, 0.09, 0.045), 1, 0.35, bw=1.6, rh=0.13))
    box((0, d / 2 + 0.05, h / 2), (w, 0.1, h), wm); box((-w / 2 - 0.05, 0, h / 2), (0.1, d, h), wm); box((w / 2 + 0.05, 0, h / 2), (0.1, d, h), wm)
    box((0, 0, h + 0.05), (w, d, 0.1), mat((0.4, 0.4, 0.38), 0.9))

def glb(name, loc, scale, rot=0):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS, 'glb', name + '.glb'))
    root = bpy.data.objects.new('r', None); bpy.context.collection.objects.link(root)
    for o in set(bpy.data.objects) - before:
        if o.parent is None and o != root: o.parent = root
    root.location = loc; root.scale = (scale,) * 3; root.rotation_euler.z = rot; return root

def harbor(lit=0.5, lh=True, lhx=14, town=True):
    rk = mat((0.07, 0.07, 0.065), 0.9, scale=1.5, var=0.4)
    if lh:
        rock((lhx, 74, -1.0), 9, rk, (1.5, 1, 0.42)); lighthouse(lhx, 74, 2.3, 1.0, lit > 0)
        house(lhx + 7, 74, 1.5, 4, 3, 2.6, (0.5, 0.5, 0.46), 0.6 if lit else 0)
    if town:
        rock((-34, 60, -2), 16, rk, (2.2, 1, 0.35))
        for i in range(16):
            house(-52 + i * 2.7 + random.random(), 48 + random.random() * 9 + (i % 3) * 4, 1.5 + (i % 3) * 1.2, 2.2 + random.random(), 2.5, 2.4 + random.random() * 2.6, random.choice([(0.3, 0.12, 0.08), (0.35, 0.34, 0.3), (0.12, 0.2, 0.22), (0.28, 0.22, 0.12)]), lit)

# ------------------------------------------------------------------ сцены
def sc_bowl():
    reset(1024, 768); world((0.05, 0.05, 0.06), 0.5)
    box((0, 0, -0.05), (4, 4, 0.1), planks((0.3, 0.16, 0.07), (0.2, 0.1, 0.045), 1, 0.35, bw=0.9, rh=0.09))
    box((0, 1.3, 0.5), (4, 0.1, 1), mat((0.5, 0.48, 0.4), 0.7)); box((0, 1.23, 0.06), (4, 0.03, 0.12), mat((0.7, 0.68, 0.6), 0.5))
    r = mat((0.55, 0.05, 0.03), 0.18, var=0.05, bump=0)
    cyl((0, 0, 0.045), 0.155, 0.09, r, 0.12); cyl((0, 0, 0.0905), 0.105, 0.004, mat((0.25, 0.02, 0.01), 0.3)); 
    for i in range(70): 
        a, q = random.random() * 6.28, random.random() ** 0.5 * 0.09; ball((math.cos(a) * q, math.sin(a) * q, 0.098 + random.random() * 0.018), 0.0085, mat((0.22, 0.1, 0.04), 0.8, var=0), (1, 1, 0.6))
    for i, ch in enumerate('BISCUIT'):
        a = D(-90 + (i - 3) * 11.5); rr = 0.1415; text(ch, (math.cos(a) * rr, math.sin(a) * rr, 0.044), 0.058, mat((0.9, 0.87, 0.75), 0.4, var=0), (D(90 - 21), 0, a + D(90)), extrude=0.002)
    ball((0.33, 0.12, 0.05), 0.05, mat((0.8, 0.55, 0.05), 0.95, scale=40, bump=0.6)); 
    light('AREA', (-1.2, -1.5, 1.6), 38, (1, 0.8, 0.55), 0.5, (0, 0, 0)); light('POINT', (0.1, -1.0, 0.8), 9, (1, 1, 1), 0.02)
    cam((0.05, -0.72, 0.42), (0.03, 0.02, 0.05), 42, 3, 0.8, 5.6)

def sc_pier():
    reset(1600, 1200, 56); world([(0.95, 0.42, 0.16), (0.5, 0.25, 0.22), (0.08, 0.12, 0.2)], 0.55)
    water(wave=0.45); harbor(0.55); pier(24, -8, -5.3)
    boat(1.3, 4.2, 0.0, D(8)); light('SUN', (0, 0, 10), 1.6, (1, 0.55, 0.3), 0.05, (-3, 14, -4)); light('AREA', (3, -7, 5), 260, (1, 0.8, 0.6), 3, (1, 3, 1))
    cyl((-3.7, 0.5, 2.6), 0.06, 3.2, mat((0.05, 0.05, 0.05))); ball((-3.7, 0.5, 4.3), 0.17, mat((1, 1, 1), emit=(1, 0.65, 0.3), es=40)); light('POINT', (-3.7, 0.3, 4.2), 90, (1, 0.65, 0.3), 0.15)
    cam((-1.2, -6.6, 2.5), (1.2, 6, 1.7), 28, -1)

def sc_kodiak():
    reset(1600, 1200, 48); world([(0.75, 0.8, 0.85), (0.5, 0.62, 0.78), (0.2, 0.35, 0.62)], 1.0)
    water((0.02, 0.07, 0.08), 0.1, wave=0.6); harbor(0.0, lhx=17, town=False); pier(24, -10, 5.2)
    boat(-2.7, 5.0, 0.0, D(-6), (0.32, 0.05, 0.04), 'MARIGOLD'); light('SUN', (0, 0, 10), 3.6, (1, 0.95, 0.85), 0.01, (6, 12, -9))
    for i, (px, h) in enumerate([(-30, 9), (-20, 13), (-44, 11)]): rock((px, 130, -2), h * 1.6, mat((0.2, 0.24, 0.27), 0.95), (1.8, 1, 0.8), k=0.7)
    person((5.9, 2.6, 1.07), 0.3, (0.55, 0.3, 0.03), 1.0)
    cam((1.6, -7.2, 2.7), (0.9, 8, 1.9), 27, 1)

def studio_set(clock=(3, 47), lit=True, chair=True):
    room(4.4, 4, 2.6, (0.12, 0.1, 0.085))
    foam = mat((0.03, 0.035, 0.04), 0.95)
    for i in range(10):
        for j in range(3): cyl((-1.95 + i * 0.43, 1.97, 1.15 + j * 0.43), 0.28, 0.12, foam, 0.03, rot=(D(90), D(45), 0), v=4, smooth=False)
    dk = planks((0.2, 0.1, 0.05), (0.16, 0.08, 0.04), 1, 0.3, bw=3, rh=0.5)
    box((0, 1.1, 0.75), (2.6, 0.9, 0.05), dk); 
    for s in (-1.2, 1.2): box((s, 1.1, 0.36), (0.06, 0.8, 0.72), dk)
    g = mat((0.09, 0.095, 0.1), 0.4, var=0.05); box((0.35, 1.05, 0.83), (1.1, 0.5, 0.09), g, (D(9), 0, 0), 0.015)
    for i in range(12):
        fx = -0.12 + i * 0.085; box((fx, 0.96, 0.873), (0.006, 0.2, 0.004), mat((0, 0, 0), 0.8, var=0), (D(9), 0, 0))
        box((fx, 0.92 + random.random() * 0.1, 0.885), (0.03, 0.018, 0.018), mat(random.choice([(0.8, 0.8, 0.75), (0.7, 0.1, 0.05)]), 0.4, var=0), (D(9), 0, 0))
        for j in range(3): cyl((fx, 1.13 + j * 0.045, 0.905 + j * 0.007), 0.012, 0.02, mat(random.choice([(0.7, 0.7, 0.65), (0.1, 0.3, 0.5), (0.7, 0.5, 0.1)]), 0.4, var=0), v=16)
        if lit: box((fx, 1.275, 0.93), (0.05, 0.01, 0.01 + random.random() * 0.03), mat((0, 0, 0), emit=(0.2, 1, 0.3) if i % 4 else (1, 0.3, 0.05), es=5))
    ch = mat((0.6, 0.6, 0.6), 0.2, 0.9, var=0)
    cyl((-0.55, 0.95, 0.785), 0.09, 0.02, ch); cyl((-0.55, 0.95, 1.0), 0.012, 0.42, ch); o = cyl((-0.5, 0.88, 1.24), 0.045, 0.16, ch, rot=(D(70), 0, D(-20))); ball((-0.473, 0.805, 1.267), 0.058, mat((0.05, 0.05, 0.05), 0.6, scale=80))
    cyl((0, 1.93, 2.12), 0.2, 0.04, mat((0.02, 0.02, 0.02), 0.4), rot=(D(90), 0, 0)); cyl((0, 1.905, 2.12), 0.18, 0.02, mat((0.85, 0.83, 0.75), 0.5, var=0), rot=(D(90), 0, 0))
    bk = mat((0.01, 0.01, 0.01), 0.5, var=0)
    for i in range(12): a = i / 12 * math.tau; box((math.sin(a) * 0.15, 1.893, 2.12 + math.cos(a) * 0.15), (0.008, 0.004, 0.03), bk, (0, a, 0))
    ha, ma = (clock[0] + clock[1] / 60) / 12 * math.tau, clock[1] / 60 * math.tau
    box((math.sin(ha) * 0.045, 1.89, 2.12 + math.cos(ha) * 0.045), (0.014, 0.004, 0.09), bk, (0, ha, 0)); box((math.sin(ma) * 0.065, 1.888, 2.12 + math.cos(ma) * 0.065), (0.009, 0.004, 0.13), bk, (0, ma, 0))
    box((1.05, 1.9, 2.15), (0.62, 0.1, 0.24), g, bevel=0.01); text('ON AIR', (1.05, 1.845, 2.15), 0.17, mat((0.4, 0.05, 0.03), emit=(1, 0.08, 0.03), es=9 if lit else 0.02))
    box((-1.35, 1.93, 2.1), (0.8, 0.02, 0.36), mat((0.03, 0.1, 0.12), 0.5, var=0)); text('WHLN 88.3', (-1.35, 1.915, 2.16), 0.15, mat((0.9, 0.65, 0.2), 0.5, var=0)); text('THE NIGHT OWL', (-1.35, 1.915, 2.01), 0.085, mat((0.8, 0.78, 0.7), 0.5, var=0))
    glb('boombox', (-1.0, 1.25, 0.92), 14, D(180 + 15))
    cyl((0.98, 0.9, 0.82), 0.04, 0.09, mat((0.75, 0.72, 0.62), 0.3, var=0)); 
    for i in range(5): box((-0.1 + random.random() * 0.2 - 0.25, 0.78 + random.random() * 0.06, 0.778 + i * 0.002), (0.21, 0.29, 0.001), mat((0.8, 0.79, 0.72), 0.8, var=0), (0, 0, random.random() * 0.8 - 0.4))
    if chair:
        k = mat((0.05, 0.06, 0.07), 0.6); box((-0.55, 0.1, 0.48), (0.48, 0.46, 0.09), k, (0, 0, 0.5), 0.03); box((-0.68, -0.13, 0.85), (0.44, 0.07, 0.55), k, (D(-8), 0, 0.5), 0.03); cyl((-0.55, 0.1, 0.24), 0.03, 0.45, ch)
        for i in range(5): a = i / 5 * math.tau; box((-0.55 + math.cos(a) * 0.15, 0.1 + math.sin(a) * 0.15, 0.05), (0.3, 0.04, 0.03), ch, (0, 0, a))

def sc_studio():
    reset(1280, 960, 64); world((0.02, 0.03, 0.04), 0.3); studio_set()
    light('AREA', (0.2, 0.9, 2.4), 40, (1, 0.7, 0.4), 0.3, (0, 1, 0.8)); light('POINT', (1.05, 1.5, 2.1), 5, (1, 0.1, 0.05), 0.1); light('AREA', (-1.6, -1.6, 2.2), 16, (0.3, 0.6, 0.7), 1, (0, 1, 1))
    cam((-0.05, -1.85, 1.55), (-0.02, 1.4, 1.35), 24, 0.5)

def sc_onair():
    reset(1280, 720, 64); world((0.3, 0.2, 0.15), 0.3); studio_set((3, 48), chair=False)
    light('AREA', (0.2, 0.7, 2.4), 45, (1, 0.72, 0.42), 0.5, (0, 1, 0.8)); light('POINT', (1.05, 1.5, 2.1), 8, (1, 0.1, 0.05), 0.1)
    cam((-1.35, -0.15, 1.45), (0.2, 1.5, 1.2), 26, 0, 1.4, 2.8)

def sc_lighthouse():
    reset(1280, 960, 64); world((0.55, 0.6, 0.62), 0.75); water((0.05, 0.08, 0.085), 0.2, wave=0.7)
    rk = mat((0.1, 0.095, 0.085), 0.9, scale=1.5, var=0.4); rock((2, 30, -1.5), 10, rk, (1.7, 1, 0.45)); lighthouse(2, 30, 2.6, 1.0, False); house(9, 31, 2.0, 5, 3.4, 2.8, (0.5, 0.5, 0.46), 0)
    cyl((-7, 29, 5.5), 0.08, 9, mat((0.1, 0.1, 0.1))); fogbox(0.018, (0.9, 0.95, 1), (160, 90, 60), (0, 44.9, 25), 0.2)
    light('SUN', (0, 0, 20), 1.2, (1, 0.98, 0.95), 0.6, (5, 9, -8)); cam((-3, -10, 2.2), (2.2, 30, 9), 32, -1.5)

def sc_evidence():
    reset(1600, 1200, 64); world((0.02, 0.02, 0.025), 0.3); room(3, 3, 2.5, (0.2, 0.19, 0.16), mat((0.12, 0.12, 0.12), 0.8))
    sh = mat((0.25, 0.27, 0.28), 0.4, 0.6); 
    for z in (0.55, 1.1, 1.65): box((0, 1.25, z), (2.4, 0.42, 0.03), sh)
    for x in (-1.2, 0, 1.2): box((x, 1.06, 1.1), (0.04, 0.04, 2.2), sh)
    paper = mat((0.8, 0.78, 0.66), 0.8, var=0.05); ink = mat((0.02, 0.02, 0.05), 0.8, var=0)
    n = 1
    for z in (0.57, 1.12):
        x = -1.08
        while x < 1.05:
            w = 0.19 + random.random() * 0.05; hh = 0.26 + random.random() * 0.06
            if not (-0.02 - w / 2 < x + w / 2 and x + w / 2 < 0.02 + w / 2):
                box((x + w / 2, 1.2, z + hh / 2), (w - 0.012, 0.3, hh), mat(random.choice([(0.3, 0.2, 0.1), (0.2, 0.13, 0.08), (0.12, 0.16, 0.18)]), 0.8))
                box((x + w / 2, 1.047, z + hh * 0.5), (0.13, 0.003, 0.075), paper)
                lab = 'C-19' if (z > 1 and abs(x + w / 2 - 0.45) < w / 2) else 'B-%02d' % (10 + n); text(lab, (x + w / 2, 1.044, z + hh * 0.5), 0.05, ink, font='hand'); n += 1
            x += w
    cyl((-0.6, 0.3, 0.4), 0.25, 0.8, mat((0.3, 0.12, 0.05), 0.6)); light('AREA', (0.3, -1.2, 2.2), 26, (0.9, 0.95, 1), 0.4, (0.1, 1.2, 1.1))
    text('HALLORAN PD  EVIDENCE', (0, 1.03, 1.9), 0.13, mat((0.7, 0.68, 0.6), 0.7), font='mono_bold'); box((0, 1.05, 1.9), (2.1, 0.02, 0.2), mat((0.05, 0.08, 0.12), 0.6))
    cam((0.1, -0.95, 1.4), (0.08, 1.2, 1.2), 26, 1)

def sc_mirror():
    reset(1600, 1200, 72); world((0.05, 0.05, 0.06), 0.4); room(3.2, 3, 2.5, (0.12, 0.2, 0.26))
    dk = planks((0.3, 0.18, 0.09), (0.24, 0.14, 0.07), 1, 0.4, bw=3, rh=0.3); box((0, 1.15, 0.74), (2, 0.65, 0.05), dk)
    box((0.05, 1.44, 1.2), (0.98, 0.03, 0.82), mat((0.1, 0.05, 0.03), 0.4), bevel=0.01); box((0.05, 1.42, 1.2), (0.88, 0.01, 0.72), mat((0.92, 0.94, 0.94), 0.0, 1.0, var=0))
    # пропуск стоит лицом к зеркалу
    pl = mat((0.85, 0.86, 0.84), 0.35, var=0); tl = mat((0.03, 0.25, 0.3), 0.4, var=0); ik = mat((0.02, 0.02, 0.03), 0.5, var=0)
    x, y, z = 0.1, 1.0, 0.93; box((x, y, z), (0.4, 0.006, 0.26), pl, bevel=0.004); box((x, y + 0.004, z + 0.095), (0.39, 0.003, 0.05), tl)
    rb = (D(90), 0, D(180)); text('HALCYON SLEEP STUDY', (x, y + 0.007, z + 0.095), 0.034, pl, rb, 'mono_bold', 0.001)
    text('T. BRIGGS', (x + 0.17, y + 0.006, z + 0.035), 0.042, ik, rb, 'mono_bold', 0.001, 'LEFT'); text('ID TB-0417', (x + 0.17, y + 0.006, z - 0.03), 0.052, ik, rb, 'mono_bold', 0.001, 'LEFT'); text('PARTICIPANT  1999', (x + 0.17, y + 0.006, z - 0.085), 0.026, ik, rb, 'mono_bold', 0.001, 'LEFT')
    box((x, y - 0.03, z - 0.14), (0.3, 0.05, 0.02), dk)
    for i in range(6): box((-0.75 + i * 0.045, 1.2, 0.89), (0.035, 0.18, 0.24 + random.random() * 0.03), mat(random.choice([(0.5, 0.1, 0.05), (0.1, 0.25, 0.3), (0.5, 0.4, 0.1), (0.1, 0.1, 0.12)]), 0.6))
    ball((0.72, 1.1, 0.88), 0.115, mat((0.5, 0.2, 0.05), 0.7, scale=60)); cyl((-0.35, 1.0, 0.82), 0.045, 0.11, mat((0.1, 0.3, 0.25), 0.3))
    box((0.0, -1.3, 1.6), (0.9, 0.02, 1.2), mat((0.05, 0.05, 0.05), 0.6)); text('PORT HALLORAN\nHIGH SWIM TEAM', (-1.1, 1.485, 1.6), 0.1, mat((0.8, 0.6, 0.2), 0.7))
    light('AREA', (0.6, 0.2, 2.3), 24, (1, 0.82, 0.6), 0.5, (0.1, 1.2, 0.9)); light('POINT', (0.35, 1.33, 1.55), 3, (1, 0.9, 0.8), 0.05)
    cam((-0.75, -0.45, 1.38), (0.0, 1.3, 1.08), 34, -1)

def sc_dial():
    reset(1280, 960, 64); world((0.04, 0.04, 0.05), 0.4)
    wd = planks((0.3, 0.14, 0.05), (0.26, 0.12, 0.045), 1, 0.25, bw=9, rh=0.7, axis='XZ'); box((0, 0.2, 0.2), (1.1, 0.4, 0.46), wd, bevel=0.03)
    box((0, -0.005, 0.27), (0.86, 0.02, 0.17), mat((0.03, 0.03, 0.03), 0.3), bevel=0.005); box((0, -0.012, 0.27), (0.82, 0.012, 0.13), mat((0.2, 0.15, 0.08), emit=(1, 0.6, 0.22), es=0.75))
    ink = mat((0.02, 0.01, 0.0), 0.6, var=0); X = lambda f: -0.37 + (f - 87) / 21 * 0.74
    for f in range(87, 109):
        big = f % 2 == 0; box((X(f), -0.0195, 0.295), (0.002, 0.002, 0.03 if big else 0.018), ink)
        if big: text(str(f), (X(f), -0.0195, 0.255), 0.026, ink, font='arimo')
        if f < 108:
            for k in range(1, 5): box((X(f + k * 0.2), -0.0195, 0.302), (0.001, 0.002, 0.01), ink)
    text('FM  MHz', (0.31, -0.0195, 0.222), 0.02, ink, font='arimo'); box((X(97.7), -0.024, 0.27), (0.0035, 0.004, 0.128), mat((0.8, 0.05, 0.02), emit=(1, 0.06, 0.02), es=1.2))
    br = mat((0.6, 0.42, 0.18), 0.25, 0.9, var=0.05)
    for s in (-0.42, 0.42): cyl((s, -0.03, 0.08), 0.055, 0.06, br, rot=(D(90), 0, 0)); cyl((s, -0.062, 0.08), 0.045, 0.012, mat((0.05, 0.03, 0.02), 0.3), rot=(D(90), 0, 0))
    gr = mat((0.18, 0.13, 0.07), 0.9, scale=120, var=0.5); box((0, -0.004, 0.085), (0.62, 0.015, 0.13), gr)
    box((0, 0, -0.06), (3, 2, 0.06), planks((0.15, 0.08, 0.04), (0.12, 0.06, 0.03), 1, 0.3, bw=3, rh=0.4))
    light('AREA', (-0.8, -1, 1.2), 20, (1, 0.8, 0.6), 0.4, (0, 0, 0.2)); cam((-0.08, -1.0, 0.4), (0.0, 0, 0.2), 33, 1.5, 1.0, 5.6)

def sc_cannery():
    reset(1280, 960, 64); world([(0.35, 0.22, 0.2), (0.14, 0.14, 0.2), (0.03, 0.05, 0.1)], 0.5); water((0.01, 0.02, 0.025), wave=0.4, y=-190)
    box((0, 30, 0.1), (90, 60, 0.6), mat((0.09, 0.085, 0.08), 0.9)); br = planks((0.3, 0.1, 0.06), (0.2, 0.07, 0.045), 1, 0.85, bw=0.5, rh=0.16, mortar=(0.2, 0.18, 0.16), axis='XZ')
    box((0, 16, 4.4), (22, 12, 8), br); box((0, 16, 8.55), (22.6, 12.6, 0.35), mat((0.12, 0.12, 0.12), 0.7))
    dk = mat((0.015, 0.02, 0.025), 0.2, var=0); on = mat((1, 1, 1), emit=(1, 0.65, 0.3), es=4)
    for i in range(8):
        for j in range(2): box((-9.4 + i * 2.7, 9.98, 2.6 + j * 3.2), (1.5, 0.1, 1.9), on if (i, j) == (6, 1) else dk); box((-9.4 + i * 2.7, 9.93, 2.6 + j * 3.2), (0.06, 0.06, 1.9), mat((0.1, 0.1, 0.1)))
    text('HALLORAN CANNERY  No 6', (0, 9.9, 7.6), 1.15, mat((0.7, 0.66, 0.55), 0.8, scale=3, var=0.35)); st = mat((0.35, 0.1, 0.07), 0.5, 0.4)
    mx, my = 6.5, 16
    for s in ((-1, -1), (1, -1), (0, 1)): cyl((mx + s[0] * 0.45, my + s[1] * 0.45, 15.5), 0.06, 14, st, 0.04, v=8)
    for i in range(18):
        for a in range(3): cyl((mx, my, 8.9 + i * 0.75), 0.03, 1.1, st, rot=(D(60), 0, D(120 * a)), v=6)
    ball((mx, my, 22.8), 0.2, mat((1, 0, 0), emit=(1, 0.04, 0.02), es=90)); light('POINT', (mx, my, 22.6), 300, (1, 0.05, 0.03), 0.2)
    cyl((-7, 6, 3.5), 0.07, 6.5, dk); light('POINT', (-7, 5.6, 6.5), 420, (1, 0.6, 0.25), 0.15); ball((-7, 5.6, 6.6), 0.16, on)
    box((3.4, 6.5, 1.3), (4.6, 1.9, 1.5), mat((0.55, 0.55, 0.53), 0.35), bevel=0.15); box((1.6, 6.5, 1.0), (1.4, 1.85, 0.9), mat((0.55, 0.55, 0.53), 0.35), bevel=0.15)
    for x in (1.6, 4.7): cyl((x, 5.6, 0.75), 0.38, 0.3, dk, rot=(D(90), 0, 0))
    fogbox(0.008, (0.8, 0.9, 1), (90, 70, 40), (0, 20, 19.5)); light('AREA', (0, 5, 9.5), 500, (1, 0.8, 0.55), 5, (0, 10, 7.4)); light('SUN', (0, 0, 10), 0.35, (0.5, 0.6, 1), 0.3, (3, 8, -7)); cam((-6, -11, 1.9), (0.8, 14, 6.9), 27, 0)

def sc_ward():
    reset(1280, 960, 64); world((0.1, 0.12, 0.13), 0.4); fl = planks((0.4, 0.42, 0.4), (0.3, 0.33, 0.32), 1, 0.15, bw=0.5, rh=0.5)
    box((0, 0, -0.05), (6, 16, 0.1), fl); w = mat((0.42, 0.5, 0.47), 0.7, var=0.08)
    for s in (-3.05, 3.05): box((s, 0, 1.5), (0.1, 16, 3), w); box((s * 0.985, 0, 0.6), (0.02, 16, 1.2), mat((0.13, 0.28, 0.27), 0.5))
    box((0, 8, 1.5), (6, 0.1, 3), w); box((0, 0, 3.05), (6, 16, 0.1), mat((0.6, 0.6, 0.58), 0.9)); me = mat((0.7, 0.7, 0.68), 0.3, 0.7); sh = mat((0.75, 0.77, 0.76), 0.9, scale=5, bump=0.5); bl = mat((0.1, 0.22, 0.27), 0.95, scale=30, bump=0.4)
    for i in range(6):
        for s in (-1, 1):
            y = -4.6 + i * 2.2; x = s * 2.0; box((x, y, 0.5), (1.9, 0.85, 0.16), sh, bevel=0.05); box((x - s * 0.3, y, 0.55), (1.2, 0.88, 0.14), bl, bevel=0.05); box((x + s * 0.72, y, 0.65), (0.35, 0.6, 0.12), sh, bevel=0.05); box((x + s * 0.97, y, 0.65), (0.04, 0.9, 0.7), me)
            for a in (-0.9, 0.9):
                for b in (-0.4, 0.4): cyl((x + a, y + b, 0.22), 0.02, 0.44, me, v=8)
            box((s * 2.93, y, 1.75), (0.16, 0.36, 0.36), mat((0.06, 0.06, 0.06), 0.5), bevel=0.02); cyl((s * 2.845, y, 1.75), 0.13, 0.02, mat((0.02, 0.02, 0.02), 0.7), rot=(0, D(90), 0)); text(str(i * 2 + (1 if s < 0 else 2)), (s * 2.98, y, 2.2), 0.2, mat((0.1, 0.12, 0.12), var=0), (D(90), 0, D(-90 * s)))
    for i in range(4): box((0, -4 + i * 3.4, 2.97), (0.3, 1.4, 0.05), mat((1, 1, 1), emit=(0.8, 1, 0.92), es=7 if i != 2 else 0.6))
    cyl((0, 7.93, 2.3), 0.25, 0.04, mat((0.85, 0.85, 0.8), 0.5, var=0), rot=(D(90), 0, 0)); box((0.04, 7.9, 2.27), (0.13, 0.01, 0.02), mat((0, 0, 0), var=0), (0, D(23), 0)); box((-0.09, 7.9, 2.32), (0.18, 0.01, 0.015), mat((0, 0, 0), var=0), (0, D(12), 0))
    cam((0.15, -7.2, 1.6), (0, 4, 1.05), 26, 0)

def sc_office():
    reset(1600, 1200, 64); world((0.05, 0.05, 0.06), 0.4); room(4.6, 4, 2.7, (0.16, 0.2, 0.17)); wd = planks((0.22, 0.09, 0.04), (0.18, 0.075, 0.035), 1, 0.25, bw=3, rh=0.4)
    box((0, 0.7, 0.75), (2.1, 0.95, 0.06), wd, bevel=0.01); box((0, 0.35, 0.37), (2.0, 0.05, 0.74), wd); gold = mat((0.8, 0.55, 0.18), 0.25, 0.9, var=0)
    box((0.35, 0.34, 0.83), (0.5, 0.05, 0.09), wd, (D(-15), 0, 0)); text('DR. L. PRUITT', (0.35, 0.308, 0.832), 0.055, gold, (D(75), 0, 0), extrude=0.002)
    box((0.35, 1.95, 1.7), (1.25, 0.05, 0.9), gold, bevel=0.02); box((0.35, 1.92, 1.7), (1.12, 0.02, 0.77), mat((0.12, 0.24, 0.3), 0.6, scale=3, var=0.5)); sl = mat((0.85, 0.82, 0.72), 0.7, var=0.05)
    bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.24, depth=0.01, location=(0.3, 1.905, 1.75), rotation=(D(90), 0, 0)); put(sl); box((0.35, 1.9, 1.52), (0.42, 0.01, 0.07), mat((0.3, 0.08, 0.05), 0.6)); box((0.35, 1.93, 1.18), (0.72, 0.02, 0.1), gold); text('"SANDPIPER" 1961', (0.35, 1.915, 1.18), 0.07, mat((0.05, 0.03, 0.01), var=0), extrude=0.001)
    box((-1.75, 1.6, 0.45), (0.7, 0.65, 0.9), mat((0.08, 0.1, 0.09), 0.4, 0.5), bevel=0.02); cyl((-1.75, 1.26, 0.55), 0.08, 0.04, mat((0.7, 0.7, 0.7), 0.2, 1, var=0), rot=(D(90), 0, 0)); box((-1.55, 1.26, 0.55), (0.03, 0.05, 0.2), mat((0.7, 0.7, 0.7), 0.2, 1, var=0))
    for j in range(3):
        box((1.75, 1.8, 0.9 + j * 0.42), (0.95, 0.3, 0.03), wd); x = 1.32
        while x < 2.15: w = 0.03 + random.random() * 0.03; box((x + w / 2, 1.78, 1.04 + j * 0.42), (w - 0.003, 0.2, 0.22 + random.random() * 0.07), mat(random.choice([(0.25, 0.05, 0.04), (0.05, 0.12, 0.14), (0.3, 0.22, 0.08), (0.06, 0.06, 0.07)]), 0.6)); x += w
    cyl((-0.75, 0.75, 0.8), 0.09, 0.03, gold); cyl((-0.75, 0.75, 0.98), 0.012, 0.35, gold); cyl((-0.75, 0.75, 1.17), 0.17, 0.13, mat((0.02, 0.15, 0.08), 0.2, emit=(0.05, 0.5, 0.2), es=0.5), 0.08); light('POINT', (-0.75, 0.75, 1.06), 14, (1, 0.72, 0.4), 0.05)
    monitor(-0.15, 0.95, 0.78, (0.25, 0.6, 0.5), 2, 0.85); light('AREA', (1, -1.2, 2.5), 34, (1, 0.8, 0.6), 0.6, (0.3, 1.5, 1)); cam((0.0, -1.75, 1.5), (0.02, 1.3, 1.15), 24, 0.5)

def sc_memorial():
    reset(1280, 960, 64); world([(0.55, 0.3, 0.22), (0.2, 0.18, 0.26), (0.04, 0.07, 0.14)], 0.45); water(wave=0.4, y=205); harbor(0.4, lhx=6, town=False)
    rk = mat((0.1, 0.095, 0.09), 0.9, scale=2, var=0.4); box((0, 0, -0.25), (30, 9, 0.6), mat((0.16, 0.14, 0.11), 0.95, scale=8, bump=0.8))
    for i in range(14): rock((-9 + i * 1.5 + random.random(), 3.6 + random.random(), 0.0), 0.5 + random.random() * 0.4, rk, (1.2, 1, 0.6))
    for i in range(7):
        x = -2.7 + i * 0.9; cyl((x, 1.2 + 0.1 * (i % 2), 0.3), 0.035, 0.7, mat((0.2, 0.13, 0.08), 0.8), v=10); on = i != 6 or True
        g = mat((1, 1, 1), emit=(1, 0.5, 0.15), es=16); cyl((x, 1.2 + 0.1 * (i % 2), 0.78), 0.085, 0.2, g); k = mat((0.03, 0.03, 0.03), 0.4)
        cyl((x, 1.2 + 0.1 * (i % 2), 0.67), 0.11, 0.03, k); cyl((x, 1.2 + 0.1 * (i % 2), 0.93), 0.12, 0.1, k, 0.03); light('POINT', (x, 1.0, 0.8), 3.2, (1, 0.55, 0.2), 0.06)
    cam((-0.9, -3.4, 1.35), (0.2, 6, 1.1), 28, 0)

def corridor(fig=False, door=False):
    reset(960, 720, 56); world((0.05, 0.05, 0.05), 0.3); w = mat((0.4, 0.4, 0.38), 0.8); box((0, 0, -0.05), (2.4, 14, 0.1), planks((0.35, 0.35, 0.35), (0.25, 0.25, 0.25), 1, 0.2, bw=0.4, rh=0.4)); box((0, 0, 2.65), (2.4, 14, 0.1), w)
    for s in (-1.25, 1.25): box((s, 0, 1.3), (0.1, 14, 2.6), w)
    box((0, 7, 1.3), (2.4, 0.1, 2.6), w); d = mat((0.12, 0.1, 0.08), 0.5)
    for i in range(3):
        for s in (-1, 1): box((s * 1.19, -3 + i * 3, 1.02), (0.04, 0.9, 2.05), d); box((s * 1.16, -2.65 + i * 3, 1.0), (0.05, 0.04, 0.04), mat((0.7, 0.7, 0.7), 0.2, 1, var=0))
    box((0, 6.93, 1.02), (0.95, 0.04, 2.05), d); text('STUDIO B', (0, 6.88, 1.6), 0.16, mat((0.8, 0.8, 0.75), var=0)); box((0, 6.9, 2.3), (0.55, 0.06, 0.2), mat((0.3, 0, 0), emit=(1, 1, 1), es=4)); text('ON AIR', (0, 6.86, 2.3), 0.13, mat((0, 0, 0), var=0))
    for i in range(3): box((0, -4 + i * 4, 2.58), (0.25, 1.1, 0.04), mat((1, 1, 1), emit=(1, 1, 1), es=5 if i != 1 else 0.3))
    if fig: person((0.25, 4.3, 0), 0.25, (0.05, 0.05, 0.05), 1.03); 
    cam((-1.0, -5.2, 2.45), (0.25, 5, 0.75), 22, 0)
def sc_cctv_hall(): corridor()
def sc_cctv_hall_fig(): corridor(True)

def lot(van=True, fig=False):
    reset(960, 720, 56); world((0.03, 0.03, 0.035), 0.4); box((0, 6, -0.05), (30, 34, 0.1), mat((0.07, 0.07, 0.07), 0.55, scale=3, var=0.4)); wl = mat((0.6, 0.6, 0.6), 0.8, var=0.1)
    for i in range(7): box((-7.5 + i * 2.6, 6, 0.006), (0.1, 5, 0.01), wl)
    box((0, 15, 2.6), (30, 1, 5.2), planks((0.25, 0.2, 0.18), (0.18, 0.15, 0.13), 1, 0.9, bw=0.6, rh=0.2, axis='XZ')); box((4, 14.45, 1.1), (1.1, 0.1, 2.2), mat((0.1, 0.1, 0.1))); text('WHLN', (-2, 14.4, 3.6), 1.6, mat((0.8, 0.8, 0.8), emit=(1, 1, 1), es=0.6)); box((4, 14.35, 2.6), (0.5, 0.15, 0.15), mat((1, 1, 1), emit=(1, 0.9, 0.7), es=30))
    light('POINT', (4, 13.9, 2.5), 160, (1, 0.9, 0.7), 0.1); light('SPOT', (-8, 0, 8), 2600, (1, 0.85, 0.6), 0.2, (-3, 6, 0), 95)
    if van:
        v = mat((0.8, 0.8, 0.78), 0.35); dk = mat((0.01, 0.01, 0.01), 0.15, var=0); x, y = -2.4, 6.2
        box((x, y, 1.25), (1.9, 4.6, 1.6), v, bevel=0.15); box((x, y - 2.6, 0.95), (1.85, 1.0, 0.85), v, bevel=0.15); box((x, y - 2.28, 1.72), (1.6, 0.12, 0.62), dk, (D(-20), 0, 0)); box((x, y - 3.12, 0.62), (0.55, 0.03, 0.16), wl); text('4GR 817', (x, y - 3.14, 0.62), 0.12, dk, extrude=0.002); text('HALCYON', (x + 0.96, y + 0.4, 1.4), 0.5, mat((0.05, 0.3, 0.33), var=0), (D(90), 0, D(90)))
        for a in (-1.7, 1.7):
            for s in (-0.95, 0.95): cyl((x + s, y + a, 0.38), 0.38, 0.22, dk, rot=(0, D(90), 0))
    if fig: person((3.1, 12.2, 0), 0.4, (0.04, 0.04, 0.04))
    cam((6.8, -5.8, 6.4), (-0.6, 8, 0.4), 27, 0)
def sc_cctv_lot(): lot(False)
def sc_cctv_lot_van(): lot(True)
def sc_cctv_lot_fig(): lot(False, True)

def dock(fig=False):
    reset(960, 720, 56); world((0.03, 0.035, 0.04), 0.4); water(wave=0.4); pier(26, -8, 0, 3.4); cyl((1.4, 7, 3), 0.07, 4, mat((0.1, 0.1, 0.1))); light('POINT', (1.2, 7, 4.9), 350, (1, 0.8, 0.5), 0.1); ball((1.4, 7, 5.0), 0.15, mat((1, 1, 1), emit=(1, 0.8, 0.5), es=40))
    if not fig: boat(-4.8, 7, 0, D(82))
    else: person((-0.5, 5.6, 1.07), 0.1, (0.12, 0.12, 0.12)); person((0.5, 6.0, 1.07), -0.2, (0.03, 0.03, 0.03), 1.05)
    cam((3.2, -7.5, 5.6), (-1.1, 9, 0.9), 26, 0)
def sc_cctv_dock(): dock()
def sc_cctv_dock_fig(): dock(True)

def sc_wallpaper():
    reset(1480, 820, 96); world([(0.06, 0.15, 0.17), (0.025, 0.07, 0.085), (0.006, 0.02, 0.03)], 1.0); water((0.004, 0.02, 0.022), 0.12, wave=0.45); harbor(0.42, lhx=22)
    boat(-9, 22, 0, D(20)); light('SPOT', (22, 73, 18), 90000, (1, 0.7, 0.35), 0.3, (-30, 40, 13), 12, 0.7); light('SPOT', (22, 73, 18), 60000, (1, 0.7, 0.35), 0.3, (90, 95, 21), 12, 0.7)
    fogbox(0.0045, (0.75, 0.95, 1), (260, 130, 60), (0, 66, 29)); ball((-46, 175, 66), 5, mat((1, 1, 1), emit=(0.85, 0.95, 0.9), es=2.2)); light('SUN', (0, 0, 9), 0.25, (0.6, 0.9, 1), 0.1, (6, -12, -8)); cam((-1, -9, 4.4), (0, 50, 9.5), 27, 0)

def sc_dawn():
    reset(1280, 720, 72); world([(1.0, 0.55, 0.25), (0.75, 0.45, 0.35), (0.2, 0.32, 0.45)], 0.9); water((0.02, 0.05, 0.06), 0.1, wave=0.35); harbor(0.12, lhx=10); pier(20, -9, 4.4); boat(-3.2, 9, 0, D(14)); person((4.0, 5.2, 1.07), 0.2, (0.05, 0.12, 0.14)); person((4.85, 5.6, 1.07), -0.1, (0.25, 0.1, 0.06)); light('SUN', (0, 0, 9), 2.4, (1, 0.6, 0.35), 0.03, (-6, -9, -3)); cam((1.4, -7.5, 2.6), (1.5, 20, 3.3), 27, 0)

def desk(on=True, wide=True):
    room(5, 4, 2.7, (0.1, 0.13, 0.14)); wd = planks((0.22, 0.12, 0.06), (0.17, 0.09, 0.045), 1, 0.3, bw=3, rh=0.3); box((0, 1.35, 0.74), (2.4, 0.9, 0.05), wd)
    monitor(0, 1.35, 0.77, (0.08, 0.42, 0.42), 1.7 if on else 0, 1.15); p = mat((0.5, 0.45, 0.35), 0.5, scale=1.2, var=0.08, bump=0.03); box((0, 0.98, 0.785), (0.5, 0.18, 0.03), p, (D(4), 0, 0), 0.008)
    for r in range(4):
        for c in range(14): box((-0.222 + c * 0.034, 0.92 + r * 0.038, 0.803 + r * 0.0026), (0.029, 0.031, 0.014), p, (D(4), 0, 0), 0.004)
    box((0.42, 0.98, 0.785), (0.065, 0.1, 0.035), p, bevel=0.015); box((-0.72, 1.4, 0.98), (0.2, 0.45, 0.43), p, bevel=0.01); box((-0.72, 1.17, 1.12), (0.15, 0.01, 0.03), mat((0.1, 0.1, 0.1), var=0)); cyl((0.62, 1.1, 0.815), 0.04, 0.095, mat((0.45, 0.08, 0.04), 0.3, var=0))
    glb('boombox', (0.78, 1.45, 0.92), 13, D(180 - 14)); box((-0.31, 1.282, 1.22), (0.075, 0.002, 0.075), mat((0.85, 0.68, 0.15), 0.9, var=0), (0, D(5), 0)); k = mat((0.03, 0.035, 0.04), 0.6)
    box((1.55, 1.97, 1.65), (1.2, 0.06, 1.3), k); box((1.55, 1.93, 1.65), (1.1, 0.02, 1.2), mat((0.01, 0.03, 0.04), 0.05, emit=(0.03, 0.1, 0.13), es=0.8)); box((1.55, 1.91, 1.65), (0.04, 0.03, 1.2), k)
    for i in range(110): ball((1.02 + random.random() * 1.06, 1.918, 1.08 + random.random() * 1.14), 0.004 + random.random() * 0.007, mat((0.7, 0.8, 0.85), 0.05, trans=0.8, var=0), (1, 0.5, 1.2 + random.random()))
def sc_desk():
    reset(1600, 900, 80); world((0.02, 0.04, 0.05), 0.25); desk(); light('AREA', (0, 0.6, 1.25), 7, (0.35, 1, 0.95), 0.4, (0, -1, 1.0)); light('AREA', (1.5, 1.7, 1.7), 9, (0.35, 0.65, 0.8), 0.8, (0, 0.5, 0.8)); light('AREA', (-1.6, 0.6, 2.2), 5, (1, 0.6, 0.3), 0.3, (-0.4, 1.3, 0.8)); cam((0.3, -0.65, 1.45), (0.12, 1.4, 1.08), 27, 0)
def sc_desk_off():
    reset(1280, 720, 80); world((0.5, 0.6, 0.65), 0.2); desk(False); light('AREA', (1.5, 1.7, 1.7), 45, (0.75, 0.88, 1), 0.9, (0, 0.5, 0.8)); cam((0.3, -0.65, 1.45), (0.12, 1.4, 1.08), 27, 0)

def sc_bezel():
    s = reset(2400, 1350, 96); s.render.film_transparent = True; world((0.25, 0.3, 0.32), 0.35)
    # рамка монитора 1600x900, вырез 1488x812 со скруглением; 1 ед. = 100 px
    c = bpy.data.curves.new('b', 'CURVE'); c.dimensions = '2D'; c.fill_mode = 'BOTH'; c.extrude = 0.1; c.bevel_depth = 0.16; c.bevel_resolution = 6
    def rr(w, h, r, cx=0, cy=0, n=12):
        sp = c.splines.new('POLY'); pts = []
        for (sx, sy, a0) in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            for i in range(n + 1): a = D(a0 + 90 * i / n); pts.append((cx + sx * (w / 2 - r) + math.cos(a) * r, cy + sy * (h / 2 - r) + math.sin(a) * r))
        sp.points.add(len(pts) - 1)
        for q, p in zip(sp.points, pts): q.co = (p[0], p[1], 0, 1)
        sp.use_cyclic_u = True
    rr(17.2, 10.2, 0.5); rr(15.2, 8.44, 0.42, 0, 0.12)
    o = bpy.data.objects.new('b', c); bpy.context.collection.objects.link(o); pl = mat((0.42, 0.38, 0.3), 0.42, scale=1.0, var=0.07, bump=0.04); c.materials.append(pl)
    dk = mat((0.02, 0.02, 0.02), 0.4, var=0); text('NIGHTOWL', (-6.9, -4.33, 0.262), 0.17, dk, (0, 0, 0), 'mono_bold', 0.002, 'LEFT')
    for i in range(4): cyl((5.6 + i * 0.32, -4.33, 0.27), 0.085, 0.05, pl, v=24)
    cyl((7.1, -4.33, 0.27), 0.05, 0.05, mat((0, 0, 0), emit=(1, 0.5, 0.05), es=8)); light('AREA', (-4, 7, 6), 420, (1, 0.93, 0.82), 3, (0, 0, 0)); light('AREA', (0, 0, -1.2), 160, (0.3, 0.9, 0.85), 8, (0, 0, 3)); light('AREA', (6, -6, 5), 60, (0.5, 0.8, 0.9), 3, (3, -2, 0))
    ca = cam((0, 0, 12), (0, 0, 0)); ca.data.type = 'ORTHO'; ca.data.ortho_scale = 16; ca.rotation_euler = (0, 0, 0)

def sc_board():
    reset(1280, 960, 64); world((0.06, 0.06, 0.06), 0.5); box((0, 0.05, 0), (3, 0.05, 2.2), mat((0.35, 0.2, 0.09), 0.95, scale=45, var=0.45, bump=0.4))
    for s in (-1, 1): box((1.5 * s, 0.02, 0), (0.07, 0.1, 2.27), mat((0.15, 0.08, 0.04), 0.4)); box((0, 0.02, 1.1 * s), (3.07, 0.1, 0.07), mat((0.15, 0.08, 0.04), 0.4))
    pa = mat((0.8, 0.78, 0.68), 0.85, var=0.05); ye = mat((0.85, 0.7, 0.2), 0.85, var=0.05); ink = mat((0.03, 0.03, 0.12), 0.8, var=0); rd = mat((0.6, 0.03, 0.02), 0.5, var=0)
    def note(t, x, z, w, h, m, sz, r=0, f='hand', im=ink): box((x, 0.018, z), (w, 0.004, h), m, (0, D(r), 0)); text(t, (x, 0.013, z), sz, im, (D(90), D(r), 0), f, 0.001); ball((x, 0.0, z + h / 2 - 0.04), 0.022, rd)
    note('ROOM 6\n03:47\nTHEY ALL WALK', 0, 0.06, 0.95, 0.72, pa, 0.17, 2); note('who pays\nfor the tone?', -1.02, 0.62, 0.6, 0.45, ye, 0.12, -4); note('7 names\n1 clinic', 1.02, 0.65, 0.55, 0.42, ye, 0.14, 5); note('tide table\nNOV 14', -1.0, -0.55, 0.62, 0.5, pa, 0.13, 3); note('W.B. SAW THE VAN', 0.95, -0.58, 0.85, 0.36, pa, 0.125, -3, im=rd)
    for a, b in (((0, 0.4), (-1.02, 0.8)), ((0, 0.4), (1.02, 0.82)), ((0, 0.4), (-1.0, -0.34)), ((0, 0.4), (0.95, -0.44))):
        v = Vector((b[0] - a[0], 0, b[1] - a[1])); m = Vector(((a[0] + b[0]) / 2, -0.012, (a[1] + b[1]) / 2)); q = cyl(m, 0.006, v.length, rd, v=8); q.rotation_euler = v.to_track_quat('Z', 'Y').to_euler()
    light('AREA', (-0.8, -1.8, 1.6), 55, (1, 0.85, 0.65), 0.5, (0, 0, 0)); cam((0.05, -2.75, 0.05), (0, 0, 0), 36, 0.6)

for n in sys.argv[3:]:
    globals()['sc_' + n]()
    bpy.context.scene.render.filepath = os.path.join(OUT, n + '.png'); t0 = time.time(); bpy.ops.render.render(write_still=True); print('DONE', n, round(time.time() - t0, 1), flush=True)
