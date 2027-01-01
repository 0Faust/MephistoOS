# The Classic live scene's room, built and rendered at 640x360: one render pass per light.
#   blender -b --factory-startup -P studio.py -- <out dir> <what: room|curtain|cat> [samples]
import bpy, math, sys, os, random
from mathutils import Vector
argv = sys.argv[sys.argv.index("--") + 1:]
OUT, WHAT, SPP = argv[0], argv[1], int(argv[2]) if len(argv) > 2 else 256
ONLY = [int(i) for i in argv[3].split(',')] if len(argv) > 3 else None          # some of the curtains' frames, for a look
W, H = 640, 360
F, D, CH, CY = 1230.0, 5.0, 1.6, -80.0      # px focal, camera distance, camera height, horizon row
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
vl = sc.view_layers[0]
GROUPS = ["sky", "sun", "set", "fill", "lamp", "crt", "pvm", "neon", "air", "fairy"]
for g in GROUPS:
    vl.lightgroups.add(name=g)
random.seed(7)

# ---------- ids: what the pointer can hit ----------
ID = dict(none=0, lamp=1, crt=2, pvm=3, clock=4, radio=5, notes=6, mug=7, neon=8, poster=9, keys=10, air=11, cassettes=12, plant=13,
          crtglass=20, pvmglass=21, clockglass=22, neontube=23, airglass=24, bulb=25, fairybulb=26, radioglass=27, curtain=14, cat=15)

def srgb(h):
    h = h.lstrip("#")
    return tuple(((int(h[i:i+2], 16) / 255) ** 2.2) for i in (0, 2, 4)) + (1.0,)

mats = {}
def mat(name, col, rough=0.6, metal=0.0, spec=0.35, grain=None, emit=None, trans=0.0, strength=1.0):
    if name in mats:
        return mats[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = srgb(col)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Specular IOR Level"].default_value = spec
    if emit:
        b.inputs["Emission Color"].default_value = srgb(emit)
        b.inputs["Emission Strength"].default_value = strength
    if trans:
        # cloth: a part of the light goes through
        t = nt.nodes.new("ShaderNodeBsdfTranslucent"); t.inputs[0].default_value = srgb(col)
        mix = nt.nodes.new("ShaderNodeMixShader"); mix.inputs[0].default_value = trans
        nt.links.new(b.outputs[0], mix.inputs[1]); nt.links.new(t.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], nt.nodes["Material Output"].inputs[0])
    if grain:
        # a stepped noise: bands of a few art pixels, as a pixel artist lays wood or plaster
        (c2, scale, detail, lo, hi) = grain
        tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale
        n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 1.0; n.inputs["Detail"].default_value = detail
        r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.interpolation = "CONSTANT"
        e = r.color_ramp.elements
        e[0].position = 0; e[0].color = srgb(col); e[1].position = lo
        mid = [(a + b2) / 2 for a, b2 in zip(srgb(col), srgb(c2))]; e[1].color = mid
        x = e.new(hi); x.color = srgb(c2)
        nt.links.new(tc.outputs["Object"], mp.inputs[0]); nt.links.new(mp.outputs[0], n.inputs["Vector"])
        nt.links.new(n.outputs[0], r.inputs[0]); nt.links.new(r.outputs[0], b.inputs["Base Color"])
    mats[name] = m
    return m

def put(o, m, id_=0, coll=None):
    if m is not None:
        o.data.materials.clear(); o.data.materials.append(m)
    o.pass_index = ID[id_] if isinstance(id_, str) else id_
    return o
def bevel(o, w, seg=2):
    if w > 0:
        b = o.modifiers.new("b", "BEVEL"); b.width = w; b.segments = seg; b.limit_method = "ANGLE"
    return o
def box(x, y, z, w, d, h, m, id_=0, bv=0.004, rz=0, rx=0, ry=0):
    """centre x,y; z is the bottom"""
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z + h / 2), rotation=(rx, ry, rz))
    o = bpy.context.object; o.scale = (w, d, h); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return put(bevel(o, bv), m, id_)
def cyl(x, y, z, r, h, m, id_=0, r2=None, seg=32, rot=(0, 0, 0), bv=0.0):
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r, radius2=r if r2 is None else r2, depth=h, location=(x, y, z + h / 2), rotation=rot)
    o = bpy.context.object
    for p in o.data.polygons: p.use_smooth = len(p.vertices) == 4
    return put(bevel(o, bv), m, id_)
def ball(x, y, z, r, m, id_=0, s=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=(x, y, z), rotation=rot)
    o = bpy.context.object; o.scale = s; bpy.ops.object.shade_smooth()
    return put(o, m, id_)
def lathe(x, y, z, prof, m, id_=0, seg=40):
    vs, fs = [], []
    for r, h in prof:
        for i in range(seg):
            a = 2 * math.pi * i / seg; vs.append((r * math.cos(a), r * math.sin(a), h))
    for k in range(len(prof) - 1):
        for i in range(seg):
            j = (i + 1) % seg; fs.append((k * seg + i, k * seg + j, (k + 1) * seg + j, (k + 1) * seg + i))
    me = bpy.data.meshes.new("l"); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new("l", me); sc.collection.objects.link(o); o.location = (x, y, z)
    for p in me.polygons: p.use_smooth = True
    return put(o, m, id_)
def tube(pts, r, m, id_=0, cyclic=False, smooth=True):
    c = bpy.data.curves.new("t", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 3
    s = c.splines.new("NURBS" if smooth else "POLY"); s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    s.use_cyclic_u = cyclic
    if smooth: s.use_endpoint_u = True; s.order_u = 3
    o = bpy.data.objects.new("t", c); sc.collection.objects.link(o)
    return put(o, m, id_)
def quad(vs, m, id_=0):
    me = bpy.data.meshes.new("q"); me.from_pydata(vs, [], [tuple(range(len(vs)))]); me.update()
    o = bpy.data.objects.new("q", me); sc.collection.objects.link(o)
    return put(o, m, id_)
def group(objs, loc=(0, 0, 0), rz=0.0):
    e = bpy.data.objects.new("e", None); sc.collection.objects.link(e)
    for o in objs:
        o.parent = e
    e.location = loc; e.rotation_euler = (0, 0, rz)
    return e
def light(kind, loc, energy, grp, col="#ffffff", size=0.1, rot=(0, 0, 0), size_y=None, angle=0.01):
    l = bpy.data.lights.new("L", kind); l.energy = energy; l.color = srgb(col)[:3]
    if kind == "AREA":
        l.size = size
        if size_y: l.shape = "RECTANGLE"; l.size_y = size_y
    elif kind == "SUN": l.angle = angle
    else: l.shadow_soft_size = size
    o = bpy.data.objects.new("L", l); sc.collection.objects.link(o); o.location = loc; o.rotation_euler = rot
    o.lightgroup = grp
    return o

# ---------- materials ----------
WALL = mat("wall", "#8a6f86", .95, grain=("#7f6580", (9, 9, 9), 2, .47, .6))
WOOD = mat("wood", "#9a5f3a", .5, grain=("#7c4729", (2.2, 30, 30), 3, .45, .58))
WOODV = mat("woodv", "#925836", .5, grain=("#784428", (34, 30, 2.2), 3, .45, .58))
DESK = mat("desk", "#a9683f", .38, spec=.5, grain=("#874d2d", (1.6, 26, 26), 4, .44, .57))
DARKW = mat("darkw", "#5d3423", .55)
BEIGE = mat("beige", "#cdbfa4", .55); BEIGE2 = mat("beige2", "#a4947c", .6)
GREY = mat("grey", "#5f6275", .5); GREY2 = mat("grey2", "#3e4052", .55); BLACK = mat("black", "#1d1a26", .45)
GLASS = mat("glass", "#12141d", .18, spec=.6)
BRASS = mat("brass", "#d8a24a", .28, metal=.85)
GREEN = mat("green", "#1f8a5c", .22, spec=.7); SHADE = mat("shade", "#2aa06a", .25, spec=.7, trans=.3)
CREAM = mat("cream", "#efe4cc", .6); PAPER = mat("paper", "#f3ead4", .8); INK = mat("ink", "#5b5f86", .8)
TERRA = mat("terra", "#b9603f", .8); LEAF = mat("leaf", "#4f9a55", .6); LEAF2 = mat("leaf2", "#2f7350", .6)
COFFEE = mat("coffee", "#3a1f16", .25)
RED = mat("red", "#c2453f", .5); BLUE = mat("blue", "#3f6ea8", .5); MUST = mat("must", "#d9a441", .55); TEAL = mat("teal", "#2f8c8c", .55); PLUM = mat("plum", "#7a4a86", .55); PINK = mat("pink", "#e07a9a", .55)

def emitm(name, col, s): return mat(name, "#000000", emit=col, strength=s)

ROD = []; CY_ = .915; TIE_Z = .615          # the curtains: their rod's depth, the height of a tie-back
def room():
    # ----- shell: a closed box with a hole for the window -----
    y = 1.0; wx0, wx1, wz0, wz1 = -.84, .84, .26, 1.13
    box(-2.0 + (wx0 - -2.0) / 2, y + .06, -1.2, wx0 + 2.0, .12, 3.6, WALL, bv=0)
    box(wx1 + (2.0 - wx1) / 2, y + .06, -1.2, 2.0 - wx1, .12, 3.6, WALL, bv=0)
    box(0, y + .06, -1.2, wx1 - wx0, .12, wz0 + 1.2, WALL, bv=0)
    box(0, y + .06, wz1, wx1 - wx0, .12, 2.4 - wz1, WALL, bv=0)
    box(-2.05, -2, -1.2, .1, 6.2, 3.6, WALL, bv=0); box(2.05, -2, -1.2, .1, 6.2, 3.6, WALL, bv=0)
    c = box(0, -2, 2.4, 4.2, 6.2, .1, WALL, bv=0); f = box(0, -2, -1.3, 4.2, 6.2, .1, DARKW, bv=0)
    k = box(0, -5.15, -1.2, 4.2, .1, 3.6, WALL, bv=0); k.visible_camera = False
    # ----- window: casing, sill, a fixed middle light and two side sashes -----
    cw = .07
    box(0, y - .01, wz1, wx1 - wx0 + cw * 2 + .04, .06, .085, WOOD); box(0, y - .02, wz1 + .085, wx1 - wx0 + cw * 2 + .1, .09, .022, WOOD)
    for s in (-1, 1): box(s * (wx1 + cw / 2), y - .01, wz0, cw, .05, wz1 - wz0, WOODV)
    box(0, y - .085, wz0 - .035, wx1 - wx0 + cw * 2 + .12, .25, .035, WOOD, bv=.006); box(0, y - .01, wz0 - .1, wx1 - wx0 + cw * 2, .04, .065, WOOD)
    fr = .034
    def frame(x0, x1, z0, z1, yy, bars=()):
        box((x0 + x1) / 2, yy, z0, x1 - x0, .04, fr, WOOD, bv=.005); box((x0 + x1) / 2, yy, z1 - fr, x1 - x0, .04, fr, WOOD, bv=.005)
        for xx in (x0 + fr / 2, x1 - fr / 2): box(xx, yy, z0, fr, .04, z1 - z0, WOODV, bv=.005)
        for b in bars:
            if b[0] == "h": box((x0 + x1) / 2, yy, b[1] - .009, x1 - x0 - fr, .024, .018, WOOD, bv=.003)
            else: box(b[1], yy, z0, .018, .024, z1 - z0, WOODV, bv=.003)
    mx = .43
    frame(wx0, -mx, wz0, wz1, y + .03, (("h", .84), ("v", -(mx + wx1) / 2)))
    frame(mx, wx1, wz0, wz1, y + .03, (("h", .84), ("v", (mx + wx1) / 2)))
    frame(-mx, mx, wz0, wz1, y + .03, (("h", .84),))
    for s in (-1, 1): box(s * mx, y + .01, wz0, .05, .07, wz1 - wz0, WOODV, bv=.006)
    # curtain rod
    ROD.append(cyl(0, 0, 0, .011, 2.24, BRASS, rot=(0, math.pi / 2, 0))); ROD[-1].location = (0, CY_, 1.168)
    for s in (-1, 1):
        ROD.append(ball(s * 1.13, CY_, 1.168, .022, BRASS)); ROD.append(box(s * 1.095, CY_ + .045, 1.158, .016, .09, .02, BRASS))
        ball(s * 1.092, .985, TIE_Z + .03, .012, BRASS, 0, (1, 1.6, 1))          # the hook of a tie-back
    # fairy lights along the casing
    n = 15; pts = []
    for i in range(61):
        u = i / 60 * 4; a = u % 1
        pts.append((-.9 + 1.8 * i / 60, y - .065, 1.115 - .045 * 4 * a * (1 - a)))
    tube(pts, .0022, BLACK, smooth=False)
    for i in range(1, n - 1):                # (the ends are behind the curtains)
        p = pts[int((i + .5) / n * 60)]
        b = ball(p[0], p[1], p[2] - .014, .0095, emitm("fairy%d" % (i % 3), ["#ffcf7a", "#ff9d7a", "#ffe2a8"][i % 3], 9), "fairybulb"); b.lightgroup = "fairy"

    # ----- desk -----
    box(0, .2, -.05, 3.3, 1.14, .05, DESK, bv=.008)
    box(0, -.345, -.42, 3.2, .03, .37, WOOD, bv=.004)
    for x in (-.95, .0, .95):
        box(x, -.365, -.3, .84, .012, .21, WOOD, bv=.006); cyl(x, -.38, -.2, .016, .02, BRASS, rot=(math.pi / 2, 0, 0))

    # ----- lamp: an architect's, on two arms, over the notebook -----
    lx, ly = -1.0, .33
    ENAMEL = mat("enamel", "#2b6f74", .62, spec=.25); IRON = mat("iron", "#3a3446", .6); STEEL = mat("arm", "#8d8796", .5, metal=.35)
    lathe(lx, ly, 0, [(0, 0), (.088, 0), (.09, .006), (.088, .018), (.074, .026), (.03, .03), (.022, .04), (.022, .06), (0, .06)], ENAMEL, "lamp")
    A, B, C = (lx, ly, .055), (lx - .075, ly - .01, .285), (lx + .155, ly - .09, .455)
    def joint(q, r): cyl(0, 0, 0, r, .036, IRON, "lamp", rot=(math.pi / 2, 0, 0), bv=.003).location = q; cyl(0, 0, 0, r * .45, .044, BRASS, "lamp", rot=(math.pi / 2, 0, 0)).location = q
    def arm(a, b, d=.0095):
        # two rods side by side, and a spring by the lower end
        u = (Vector(b) - Vector(a)).normalized(); n_ = Vector((-u.z, 0, u.x)) * d
        for k in (-1, 1): tube([tuple(Vector(a) + n_ * k), tuple(Vector(b) + n_ * k)], .0052, STEEL, "lamp", smooth=False)
        m_ = Vector(a).lerp(Vector(b), .5); tube([tuple(Vector(a).lerp(Vector(b), .14)), tuple(m_)], .0062, IRON, "lamp", smooth=False)
    arm(A, B); arm(B, C); joint(A, .017); joint(B, .021); joint(C, .017)
    # the head: an enamel cone, white inside, its mouth down on the page
    tl = (math.radians(-33), math.radians(-12), 0); hd = Vector((C[0] + .022, C[1] - .02, C[2] - .012))
    import mathutils
    rm = mathutils.Euler(tl).to_matrix()
    def head(prof, m_, id_):
        q = lathe(0, 0, 0, prof, m_, id_); q.location = hd; q.rotation_euler = tl; return q
    head([(0, .052), (.02, .052), (.027, .046), (.029, .012), (.034, .0), (.052, -.022), (.084, -.078), (.088, -.09), (.0885, -.096), (.085, -.096)], ENAMEL, "lamp")
    head([(.085, -.096), (.081, -.082), (.05, -.026), (.03, -.006), (0, -.004)], mat("inside", "#efe2c6", .7), "lamp")
    head([(.0865, -.0885), (.0905, -.090), (.0905, -.097), (.0865, -.098)], BRASS, "lamp")
    head([(0, .064), (.008, .062), (.01, .052)], BRASS, "lamp")
    at = lambda h: tuple(hd + rm @ Vector((0, 0, h)))
    b = ball(*at(-.072), .029, mat("bulb", "#efe6d2", .4, emit="#ffd79a", strength=4), "bulb"); b.lightgroup = "lamp"
    q = light("SPOT", at(-.1), 15, "lamp", "#ffc983", .05, tl); q.data.spot_size = math.radians(128); q.data.spot_blend = .55
    light("POINT", at(-.108), 1.5, "lamp", "#ffc983", .045)
    # what the page and the desk throw back up
    light("AREA", (-.72, .0, .05), 2.6, "lamp", "#ffbe7a", .5, (math.pi, 0, 0), .35).visible_camera = False
    # its cord goes over the far edge of the desk
    tube([(lx - .08, ly + .01, .01), (lx - .14, ly + .06, .005), (lx - .1, ly + .2, .005), (lx - .16, ly + .42, .005)], .0035, IRON)

    # ----- the big monitor -----
    cx, cy = .40, .30
    box(cx, cy + .02, 0, .30, .26, .035, BEIGE2, "crt", bv=.012)
    cyl(cx, cy + .02, .03, .09, .04, BEIGE2, "crt", r2=.07)
    box(cx, cy, .07, .54, .09, .46, BEIGE, "crt", bv=.018)
    o = box(cx, cy + .2, .09, .49, .32, .41, BEIGE, "crt", bv=.05)
    # a recess around the glass
    fw, fh, fz = .462, .352, .135
    yy = cy - .047
    def bez(x0, x1, z0, z1, d, mm, idn):
        a = [(x0, yy, z0), (x1, yy, z0), (x1, yy, z1), (x0, yy, z1)]; i = [(x0 + d, yy + .022, z0 + d), (x1 - d, yy + .022, z0 + d), (x1 - d, yy + .022, z1 - d), (x0 + d, yy + .022, z1 - d)]
        for k in range(4): quad([a[k], a[(k + 1) % 4], i[(k + 1) % 4], i[k]], mm, idn)
    box(cx, cy - .045, fz - .006, fw + .012, .006, fh + .012, GREY, "crt", bv=.006)
    g = box(cx, cy - .05, fz + .006, fw - .012, .006, fh - .012, emitm("crtg", "#9fe8c4", 1.0), "crtglass", bv=0); g.lightgroup = "crt"
    light("AREA", (cx, cy - .06, fz + fh / 2), 1.5, "crt", "#ffffff", .4, (math.pi / 2, 0, 0), .3).data.spread = math.radians(170)
    for i in range(5): box(cx + .08 + i * .022, cy - .047, .096, .013, .006, .008, BEIGE2, "crt", bv=.001)
    cyl(cx + .225, cy - .05, .1, .012, .01, GREY, "crt", rot=(math.pi / 2, 0, 0)).location.z = .1
    box(cx - .2, cy - .047, .094, .075, .004, .012, GREY2, "crt", bv=.001)
    # a sticky note and a little duck on top
    box(cx - .2, cy - .052, .42 + .075, .0, .0, .0, MUST, "crt", bv=0)
    # ----- the studio monitor (PVM) -----
    px, py = .985, .30
    box(px, py + .12, .012, .41, .34, .36, GREY, "pvm", bv=.012)
    box(px, py - .05, .012, .42, .03, .365, GREY2, "pvm", bv=.008)
    for s in (-1, 1): box(px + s * .15, py + .05, 0, .05, .2, .014, BLACK, "pvm")
    box(px, py - .066, .105, .342, .006, .258, BLACK, "pvm", bv=.006)
    g = box(px, py - .071, .114, .322, .006, .24, emitm("pvmg", "#ffd9a8", 1.0), "pvmglass", bv=0); g.lightgroup = "pvm"
    light("AREA", (px, py - .08, .23), .8, "pvm", "#ffffff", .3, (math.pi / 2, 0, 0), .22).data.spread = math.radians(170)
    for i in range(6): cyl(px - .15 + i * .038, py - .068, .055, .0115, .012, BEIGE2 if i < 4 else RED, "pvm", rot=(math.pi / 2, 0, 0)).location.z = .062
    for i in range(3): box(px + .09 + i * .032, py - .067, .052, .022, .008, .016, BEIGE, "pvm", bv=.002)
    tube([(px - .1, py + .1, .37), (px - .1, py + .1, .4), (px + .1, py + .1, .4), (px + .1, py + .1, .37)], .008, BLACK, "pvm", smooth=False)
    # the ON AIR box on top of it
    box(px + .03, py + .06, .372, .25, .075, .012, BLACK, "air"); box(px + .03, py + .06, .382, .24, .065, .088, GREY2, "air", bv=.006)
    g = box(px + .03, py + .024, .392, .216, .006, .068, emitm("airg", "#ff5a4a", 2.2), "airglass", bv=0); g.lightgroup = "air"
    light("AREA", (px + .03, py + .01, .426), .35, "air", "#ff4a3a", .2, (math.pi / 2, 0, 0), .06)

    # ----- desk clock -----
    kx, ky = -.13, .22
    box(kx, ky, .008, .27, .1, .118, WOODV, "clock", bv=.014)
    for s in (-1, 1): box(kx + s * .09, ky, 0, .03, .07, .012, BLACK, "clock")
    box(kx, ky - .051, .024, .236, .006, .084, BLACK, "clock", bv=.004)
    g = box(kx, ky - .056, .03, .224, .004, .072, GLASS, "clockglass", bv=0)
    for i in range(3): box(kx - .05 + i * .05, ky, .124, .028, .03, .008, BRASS, "clock", bv=.002)

    # ----- keyboard, mouse -----
    kbx, kby = .36, -.10
    box(kbx, kby, 0, .46, .165, .016, BEIGE2, "keys", bv=.006, rx=math.radians(3))
    KA, KB = mat("ka", "#ded2b8", .5), mat("kb", "#8f86a0", .5)
    for r in range(5):
        xs = -.215; row = [1] * 15
        if r == 4: row = [1.3, 1.2, 1.2, 6.2, 1.2, 1.2, 1.4, 1.3]
        if r == 2: row = [1.6] + [1] * 11 + [2.4]
        tot = sum(row); u = .43 / tot
        for i, w_ in enumerate(row):
            ww = w_ * u; sp = (i == 0 or i >= len(row) - 1 or (r == 4 and w_ < 5) or w_ > 1.3 and w_ < 5)
            mm = KB if sp else KA
            if r == 0 and i == 0: mm = RED
            box(kbx + xs + ww / 2, kby + .062 - r * .031, .016 + (4 - r) * .0024, ww - .005, .025, .011, mm, "keys", bv=.0025)
            xs += ww
    tube([(kbx + .05, kby + .08, .012), (kbx + .05, .12, .006), (kbx + .1, .2, .006)], .0035, GREY2)
    box(.77, -.09, 0, .2, .175, .005, mat("pad", "#4a3f72", .9), 0, bv=.002, rz=-.05)
    ball(.77, -.085, .012, .032, BEIGE, 0, (1, 1.5, .62)); box(.77, -.118, .022, .003, .04, .006, GREY, 0, bv=0)
    tube([(.77, -.045, .016), (.775, -.005, .007), (.79, .06, .006), (.725, .15, .006), (.715, .28, .006), (.70, .42, .006), (.60, .56, .006), (.50, .62, .006)], .0034, GREY2)

    # ----- mug on a coaster -----
    mx_, my = -.42, .02
    cyl(mx_, my, 0, .062, .006, mat("cork", "#b98a5a", .9), "mug")
    lathe(mx_, my, .006, [(0, 0), (.036, 0), (.042, .006), (.045, .05), (.045, .098), (.041, .1), (.040, .094), (.040, .05), (.03, .012), (0, .01)], mat("mug", "#e9dcc6", .35), "mug")
    cyl(mx_, my, .09, .0405, .003, COFFEE, "mug")
    lathe(mx_, my, .03, [(.0456, 0), (.0462, .004), (.0462, .016), (.0456, .02)], PINK, "mug")
    tube([(mx_ + .043, my, .088), (mx_ + .078, my, .088), (mx_ + .08, my, .05), (mx_ + .064, my, .03), (mx_ + .041, my, .03)], .007, mats["mug"], "mug")

    # ----- notebook and pen -----
    nx, ny = -.84, -.11
    o = [box(nx - .077, ny, .0, .15, .2, .012, PLUM, "notes", bv=.003), box(nx + .077, ny, .0, .15, .2, .012, PLUM, "notes", bv=.003),
         box(nx - .074, ny, .010, .138, .186, .010, PAPER, "notes", bv=.003), box(nx + .074, ny, .010, .138, .186, .010, PAPER, "notes", bv=.003)]
    for i in range(6):
        w_ = [.1, .085, .104, .07, .096, .05][i]
        o.append(box(nx - .125 + w_ / 2, ny + .062 - i * .024, .0202, w_, .0045, .0006, INK, "notes", bv=0))
    for i in range(4):
        o.append(box(nx + .025, ny + .06 - i * .034, .0202, .014, .016, .0006, INK, "notes", bv=0)); w_ = [.07, .05, .08, .06][i]
        o.append(box(nx + .045 + w_ / 2, ny + .06 - i * .034, .0202, w_, .0045, .0006, INK, "notes", bv=0))
    o.append(cyl(nx + .075, ny - .055, .026, .005, .15, RED, "notes", rot=(math.pi / 2, 0, .6))); o[-1].location.z = .027
    for q in o: q.location.x -= nx; q.location.y -= ny
    group(o, (nx, ny, 0), .12)

    # ----- cassettes, floppy, pencils -----
    def cassette(x, y_, z, rz, c): 
        o = [box(0, 0, 0, .104, .066, .013, BLACK, "cassettes", bv=.002), box(0, .004, .013, .088, .04, .001, c, "cassettes", bv=0), box(0, .004, .0136, .046, .014, .001, GREY2, "cassettes", bv=0),
             cyl(-.016, .004, .0142, .006, .001, CREAM, "cassettes"), cyl(.016, .004, .0142, .006, .001, CREAM, "cassettes")]
        group(o, (x, y_, z), rz)
    cassette(-.56, -.14, 0, .3, MUST); cassette(-.545, -.125, .014, -.15, PINK); cassette(-.33, -.17, 0, -.35, TEAL)
    def floppy(x, y_, z, rz, c):
        o = [box(0, 0, 0, .09, .092, .004, c, 0, bv=.001), box(0, -.018, .004, .066, .046, .0008, CREAM, 0, bv=0), box(.008, .034, .004, .04, .024, .0012, mat("steel", "#b9bccb", .3, metal=.6), 0, bv=0)]
        group(o, (x, y_, z), rz)
    floppy(-.14, -.12, 0, .25, BLUE); floppy(-.1, -.1, .004, -.2, GREY2)
    jx, jy = -1.14, .24
    lathe(jx, jy, 0, [(0, 0), (.045, 0), (.05, .01), (.05, .12), (.045, .12), (.045, .02), (0, .02)], TEAL)
    for i, (dx, dy, a, c) in enumerate([(-.02, 0, -.14, MUST), (.01, .012, .06, RED), (.022, -.01, .2, CREAM), (-.005, -.018, -.03, BLUE), (.0, .02, .12, PINK)]):
        cyl(jx + dx, jy + dy, .03, .006, .19 + .015 * (i % 3), c, rot=(0, a, 0))
    # tapes at the right
    for i, c in enumerate([RED, CREAM, TEAL]):
        box(1.125 + [.0, .012, -.008][i], -.13, i * .03, .2, .115, .028, BLACK, 0, bv=.003, rz=[.05, -.04, .1][i]); q = box(1.125 + [.0, .012, -.008][i], -.13, i * .03 + .005, .15, .1185, .018, c, 0, bv=0, rz=[.05, -.04, .1][i])

    # ----- shelves, left wall part -----
    sx = -1.345
    for z in (.33, .74):
        box(sx, .87, z, .50, .25, .025, WOOD, bv=.005)
        for s in (-.17, .17): box(sx + s, .9, z - .07, .018, .16, .07, BRASS, bv=.003)
    # radio: a boombox on the lower shelf
    rx_, ry_, rz_ = -1.31, .83, .355
    box(rx_, ry_, rz_, .42, .13, .21, mat("boom", "#b8434a", .4), "radio", bv=.014)
    box(rx_, ry_ - .064, rz_ + .15, .385, .006, .042, GREY2, "radio", bv=.002)
    g = box(rx_ - .06, ry_ - .068, rz_ + .156, .23, .004, .03, GLASS, "radioglass", bv=0)
    for i in range(3): cyl(rx_ + .09 + i * .032, ry_ - .07, rz_ + .17, .0105, .012, CREAM, "radio", rot=(math.pi / 2, 0, 0)).location.z = rz_ + .171
    for s in (-1, 1):
        cyl(rx_ + s * .145, ry_ - .064, 0, .061, .01, GREY2, "radio", rot=(math.pi / 2, 0, 0)).location.z = rz_ + .078
        cyl(rx_ + s * .145, ry_ - .069, 0, .051, .006, BLACK, "radio", rot=(math.pi / 2, 0, 0)).location.z = rz_ + .078
        cyl(rx_ + s * .145, ry_ - .074, 0, .02, .008, mat("cone", "#8c8fa5", .35, metal=.4), "radio", rot=(math.pi / 2, 0, 0)).location.z = rz_ + .078
    box(rx_, ry_ - .066, rz_ + .034, .146, .006, .094, GREY2, "radio", bv=.004)
    box(rx_, ry_ - .070, rz_ + .05, .118, .005, .066, GLASS, "radioglass", bv=.002)
    for i in range(5): box(rx_ - .058 + i * .029, ry_ - .07, rz_ + .012, .023, .012, .014, CREAM if i != 2 else MUST, "radio", bv=.002)
    tube([(rx_ - .2, ry_, rz_ + .2), (rx_ - .2, ry_, rz_ + .262), (rx_ + .2, ry_, rz_ + .262), (rx_ + .2, ry_, rz_ + .2)], .009, GREY2, "radio", smooth=False)
    cyl(0, 0, 0, .0028, .3, mat("steel", "#b9bccb", .3, metal=.6), "radio", rot=(0, .9, 0)).location = (rx_ + .05, ry_ + .03, rz_ + .31)
    # books and a cactus on the upper one
    bx = -1.60
    for i, (w_, h_, c) in enumerate([(.036, .2, TEAL), (.028, .175, MUST), (.042, .215, PLUM), (.03, .19, RED), (.034, .2, BLUE), (.026, .165, CREAM)]):
        q = box(bx + w_ / 2, .86, .765, w_ - .002, .15, h_, c, bv=.004)
        box(bx + w_ / 2, .784, .765 + h_ * .7, w_ - .004, .002, .012, BRASS, bv=0); box(bx + w_ / 2, .784, .765 + h_ * .2, w_ - .004, .002, .006, BRASS, bv=0)
        bx += w_
    box(bx + .034, .86, .765, .03, .15, .2, GREEN, bv=.004, ry=-.2).location.x = bx + .036
    lathe(-1.30, .84, .765, [(0, 0), (.04, 0), (.055, .075), (.06, .078), (.06, .095), (.05, .095), (.048, .08), (0, .078)], TERRA, "plant")
    ball(-1.30, .84, .9, .042, LEAF, "plant", (1, 1, 1.6)); 
    for s, z_, l_ in ((-1, .9, .05), (1, .925, .045)):
        tube([(-1.30 + s * .03, .84, z_), (-1.30 + s * .075, .84, z_), (-1.30 + s * .078, .84, z_ + l_)], .015, LEAF, "plant")
    ball(-1.30, .835, .972, .013, PINK, "plant")
    for i in range(9): ball(-1.30 + .036 * math.cos(i * 2.4) * .9, .84 - .03, .855 + i * .011, .0026, CREAM, "plant")
    # a photo on the same shelf
    box(-1.165, .86, .765, .13, .016, .16, DARKW, "poster", bv=.004, rx=-.12)
    box(-1.165, .848, .778, .108, .004, .134, TEAL, "poster", bv=0, rx=-.12); 
    ball(-1.185, .842, .875, .014, MUST, "poster", (1, .1, 1)); ball(-1.145, .842, .80, .03, LEAF2, "poster", (1, .05, .8)); ball(-1.185, .841, .795, .03, LEAF, "poster", (1, .05, .7))

    # ----- right wall: a picture with light behind its frame, photos -----
    # painting.py's pixels lie on the render's own: PX, PY is its left top corner in the scene's picture
    import numpy as np
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import painting
    PX, PY, pw, ph = 552, 18, painting.W, painting.H
    def at(px, py, y): k = (D + y) / F; return (px - W / 2) * k, y, CH - (py - CY) * k
    def slab(x0, y0, x1, y1, y, d, m, id_="neon", bv=.0015):      # a box over these pixels, its face at depth y
        (ax, _, az), (bx, _, bz) = at(x0, y0, y), at(x1, y1, y); return box((ax + bx) / 2, y + d / 2, bz, bx - ax, d, az - bz, m, id_, bv)
    img = bpy.data.images.new("painting", pw, ph); img.colorspace_settings.name = "sRGB"
    px = np.ones((ph, pw, 4), np.float32); px[..., :3] = painting.im[::-1].clip(0, 255) / 255; img.pixels.foreach_set(px.ravel()); img.pack()
    pm = bpy.data.materials.new("painting"); pm.use_nodes = True; nt = pm.node_tree; bs = nt.nodes["Principled BSDF"]
    tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = img; tx.interpolation = "Closest"
    nt.links.new(tx.outputs[0], bs.inputs["Base Color"]); nt.links.new(tx.outputs[0], bs.inputs["Emission Color"])
    bs.inputs["Emission Strength"].default_value = .5; bs.inputs["Roughness"].default_value = .8; bs.inputs["Specular IOR Level"].default_value = .1
    q = quad([at(PX, PY + ph, .955), at(PX + pw, PY + ph, .955), at(PX + pw, PY, .955), at(PX, PY, .955)], pm, "neon"); q.lightgroup = "neon"
    uv = q.data.uv_layers.new(name="uv")
    for i, t in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))): uv.data[i].uv = t
    gilt, wood_ = mat("gilt", "#c8934a", .35, .6), mat("frame", "#43251c", .45, grain=("#5a3323", (3, 3, 60), 2, .42, .6))
    for m, o_, i_, y, d in ((gilt, 1, 0, .945, .012), (wood_, 5, 1, .935, .03)):
        slab(PX - o_, PY - o_, PX + pw + o_, PY - i_, y, d, m); slab(PX - o_, PY + ph + i_, PX + pw + o_, PY + ph + o_, y, d, m)
        slab(PX - o_, PY - i_, PX - i_, PY + ph + i_, y, d, m); slab(PX + pw + i_, PY - i_, PX + pw + o_, PY + ph + i_, y, d, m)
    slab(PX - 3, PY - 3, PX + pw + 3, PY + ph + 3, .958, .008, BLACK)
    # the strip behind it: rose from the top and the left, violet from the right and below
    for x0, y0, x1, y1, col in ((PX - 2, PY - 2, PX + pw + 2, PY - 1, "#ff5f9e"), (PX - 2, PY, PX - 1, PY + ph, "#ff5f9e"), (PX + pw + 1, PY, PX + pw + 2, PY + ph, "#8f6bff"), (PX - 2, PY + ph + 1, PX + pw + 2, PY + ph + 2, "#a65bff")):
        q = slab(x0, y0, x1, y1, .972, .006, emitm("led" + col, col, 42), bv=0); q.lightgroup = "neon"; q.visible_camera = False
    light("AREA", at(PX + pw / 2, PY + ph / 2, .9), .55, "neon", "#ff7fb0", .36, (math.pi / 2, 0, 0), .4)     # what the picture gives the room
    # socket, and a strip of photos under it
    for i, c in enumerate([TEAL, MUST, PLUM]):
        x_ = 1.16 + i * .13; z_ = .5 + .02 * (i % 2)
        box(x_, .99, z_, .095, .006, .11, CREAM, "poster", bv=.001, ry=[.05, -.04, .03][i]); box(x_, .985, z_ + .026, .078, .004, .072, c, "poster", bv=0, ry=[.05, -.04, .03][i])
        ball(x_, .984, z_ + .104, .006, RED, "poster")

    # ----- a trailing plant, top right on the sill -----
    lathe(.66, .852, .26, [(0, 0), (.045, 0), (.06, .09), (.064, .092), (.064, .105), (.055, .105), (.05, .09), (0, .088)], mat("pot", "#d8cdbb", .6), "plant")
    random.seed(3)
    for i in range(34):
        a = random.uniform(0, 2 * math.pi); r = random.uniform(.0, .055); h_ = random.uniform(.1, .24)
        x_, y_ = .66 + math.cos(a) * (r + .05 * h_ * 4), .845 + math.sin(a) * r * .5
        q = ball(x_, y_, .26 + h_, .021, LEAF if i % 3 else LEAF2, "plant", (1, .35, .62), (random.uniform(-.4, .4), random.uniform(-.7, .7), a))
        tube([(.66, .852, .35), ((.66 + x_) / 2, y_, .26 + h_ * .8), (x_, y_, .26 + h_)], .0022, LEAF2, "plant")

CURT = mat("curt", "#4877a3", .9, trans=.4); BAND = mat("curtband", "#3a648d", .9, trans=.3)
OX, W0, W1, NP = 1.07, .25, 1.074, 8          # the outer edge, a panel's width gathered and drawn, its pleats
# what a frame is: how tight the tie-back is, how wide the panel. Between two frames the shader blends
FRAMES = [(1, W0), (.5, W0)] + [(0, W0 * (W1 / W0) ** (i / 11)) for i in range(12)]
NT = 12                                    # the tie-back's own frames: round the cloth .. hanging on its hook
def curtain(fr, strap=False):
    tie, wd = fr; top, hem = 1.157, .2675; vt = (top - TIE_Z) / (top - hem); deep = .026 * (1 - (wd - W0) / (W1 - W0)) + .013
    for s in (-1, 1):
        nu, nv = 192, 60; vs = []; fs = []
        for j in range(nv + 1):
            v = j / nv; z = top - v * (top - hem)
            # held at the tie: falls to it in a curve, flares a little under it
            k = tie * (math.exp(-((v - vt) / .30) ** 2) if v < vt else .55 + .45 * math.exp(-((v - vt) / .11) ** 2))
            w_ = wd * (1 - .56 * k)
            for i in range(nu + 1):
                u = i / nu; ph = u * 2 * math.pi * NP
                # a pleat is round in front, and folds lean and open a little downwards
                wav = math.sin(ph + .35 * math.sin(v * 2.6 + u * 5)); y = CY_ - .002 + deep * (.55 + .45 * min(1, v * 5)) * (1 - .35 * k) * (-abs(wav) ** .8 * (1 if wav > 0 else -1))
                vs.append((s * (OX - w_ * u), y - .012 * k, z + .003 * wav * v))
        for j in range(nv):
            for i in range(nu):
                a = j * (nu + 1) + i; fs.append((a, a + 1, a + nu + 2, a + nu + 1))
        me = bpy.data.meshes.new("c"); me.from_pydata(vs, [], fs); me.update()
        o = bpy.data.objects.new("c", me); sc.collection.objects.link(o); put(o, CURT, "curtain"); me.materials.append(BAND)
        for q in me.polygons:
            q.use_smooth = True; j = q.index // nu; q.material_index = 1 if j < 2 or j >= nv - 3 else 0
        for i in range(NP + 1):
            x = OX - wd * min(.995, max(.006, i / NP))
            bpy.ops.mesh.primitive_torus_add(major_radius=.0165, minor_radius=.0032, location=(s * x, CY_, 1.166), rotation=(0, math.pi / 2, s * .35)); put(bpy.context.object, BRASS, "curtain")
        # the tie-back: round the cloth; let go, it hangs on its hook by the wall
        zt = TIE_Z; inn = OX - wd * .44 - .012
        tied = [(1.092, .985, zt + .03), (1.088, .90, zt + .016), (OX - .02, .852, zt), (inn + .03, .85, zt - .008), (inn - .004, .885, zt - .006), (inn + .012, .95, zt), (1.0, .985, zt + .012), (1.092, .987, zt + .03)]
        free = [(1.092, .985, zt + .03), (1.101, .975, zt - .01), (1.105, .972, zt - .07), (1.100, .970, zt - .13), (1.090, .970, zt - .142), (1.083, .972, zt - .12), (1.084, .978, zt - .05), (1.092, .987, zt + .03)]
        g = (1 - tie) ** 1.3
        pts = [[a_ + (b_ - a_) * g for a_, b_ in zip(p_, q_)] for p_, q_ in zip(tied, free)]
        # on its way it passes before the cloth, not through it
        pts = [(s * x, y - (.07 * math.sin(math.pi * g) if 0 < i < 7 else 0), z) for i, (x, y, z) in enumerate(pts)]
        q = tube(pts, .0105 - .003 * g, MUST, "curtain")
        # the cloth and the tie-back are two pictures: each is drawn without the other, in its shade
        if not strap: q.visible_camera = False
    if strap:
        for o in sc.objects:
            if o.pass_index == ID["curtain"] and o.data.materials and o.data.materials[0] is not MUST: o.is_holdout = True

FURM = bpy.data.materials.new("fur"); FURM.use_nodes = True
_a = FURM.node_tree.nodes.new("ShaderNodeVertexColor"); _a.layer_name = "fur"; _b = FURM.node_tree.nodes["Principled BSDF"]
FURM.node_tree.links.new(_a.outputs[0], _b.inputs["Base Color"]); _b.inputs["Roughness"].default_value = .9; _b.inputs["Specular IOR Level"].default_value = .12
GING, DARK, CREAM_, EAR = "#dd9350", "#a85a2c", "#f6e6cb", "#d98a86"
FACE = {}                                  # where the middle of the face is in the picture (bake.py draws the features)
def cat(pose):
    """a ginger one. s0-s2 asleep, breathing; s3 an ear twitches; w the head up, drowsy; a0-a2 sits, the tail swings; ab the eyes shut"""
    X, Y, Z = -.235, .892, .262
    br = {"s1": .5, "s2": 1.0}.get(pose, 0.0); lying = pose[0] in "sw"
    def el(x, y, z, a, b, c, rot=(0, 0, 0)): return ball(x, y, z, 1, None, "cat", (a, b, c), rot)
    def fur(ob, colour, it=8, vox=.004):
        """one skin over the lumps, and its pattern"""
        bpy.ops.object.select_all(action="DESELECT")
        for q in ob: q.select_set(True)
        bpy.context.view_layer.objects.active = ob[0]
        bpy.ops.object.convert(target="MESH"); bpy.ops.object.join() if len(ob) > 1 else None; b = bpy.context.object
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        r = b.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = vox; r.use_smooth_shade = True
        m = b.modifiers.new("s", "SMOOTH"); m.iterations = it; m.factor = .6
        bpy.ops.object.convert(target="MESH"); b = bpy.context.object; me = b.data
        at = me.color_attributes.new("fur", "FLOAT_COLOR", "POINT")
        for i, v in enumerate(me.vertices): at.data[i].color = srgb(colour(v.co.x, v.co.y, v.co.z))
        b.location = (X, Y, Z); return put(b, FURM, "cat")
    def band(q, w): return abs((q % 1) - .5) < w / 2
    def tail(pts, r=.0165, tip=.03):
        # thick at the root, rings of dark fur, a pale tip
        from mathutils.geometry import interpolate_bezier
        P = [Vector(p) for p in pts]; path = []
        for i in range(len(P) - 1):
            a, b = P[i], P[i + 1]; ta = (P[i + 1] - P[max(0, i - 1)]) / 6; tb = (P[min(len(P) - 1, i + 2)] - P[i]) / 6
            path += interpolate_bezier(a, a + ta, b - tb, b, 14)[:-1]
        path.append(P[-1]); n = len(path); L = [0]
        for a, b in zip(path, path[1:]): L.append(L[-1] + (b - a).length)
        o = [el(*p, *(3 * [r * (1.08 - .3 * (k / n))])) for k, p in enumerate(path) if k % 3 == 0 or k == n - 1]
        def col(x, y, z):
            k = min(range(n), key=lambda i: (path[i] - Vector((x, y, z))).length_squared); l = L[k]
            return CREAM_ if L[-1] - l < tip else DARK if band(l / .042, .42) else GING
        fur(o, col, 4)
    def head(hx, hy, hz, roll=0.0, ear=0.0, eyes="shut"):
        import mathutils
        M = mathutils.Matrix.Translation((hx, hy, hz)) @ mathutils.Matrix.Rotation(roll, 4, "Y") @ mathutils.Matrix.Scale(1.2, 4); I = M.inverted()
        def at(x, y, z): return tuple(M @ Vector((x, y, z)))
        K = 1.2; rot = (0, roll, 0); o = [el(*at(0, 0, 0), .060 * K, .050 * K, .0535 * K, rot)]
        for s in (-1, 1):
            o.append(el(*at(s * .026, -.012, -.016), .035 * K, .032 * K, .028 * K, rot)); o.append(el(*at(s * .011, -.040, -.018), .0155 * K, .014 * K, .012 * K, rot))
            tw = ear if s > 0 else 0
            # an ear: a flat cone, its tip a little outwards
            bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=.0285 * K, radius2=.005 * K, depth=.05 * K, location=at(s * (.035 + tw * .006), .004, .050 - tw * .008), rotation=(-.1, roll + s * (.34 + tw * .5), 0))
            c = bpy.context.object; c.scale = (1, .52, 1); o.append(c)
        o.append(el(*at(0, -.02, -.034), .024 * K, .02 * K, .016 * K, rot))
        def col(x, y, z):
            q = I @ Vector((x, y, z)); ax = abs(q.x)
            if q.z > .030 and q.y < .004:
                e = (ax - .0375) / .0135, (q.z - .046) / .021
                if abs(e[0]) + max(0, e[1]) < .9 and q.z > .037: return EAR
            if (ax / .027) ** 2 + ((q.z + .022) / .0165) ** 2 < 1 and q.y < 0: return CREAM_
            if ax < .0045 and -.008 < q.z < .012: return GING
            if q.z > .016 and ax < .024 and band(ax / .0165 + .5, .50): return DARK           # the M
            if ax > .036 and -.022 < q.z < .016 and band((q.z + .003 - ax * .25) / .0175, .38): return DARK
            return GING
        fur(o, col, 4, .0034)
        p = M @ Vector((0, -.05, -.003)); d = D + Y + p.y
        FACE[pose] = (W / 2 + F * (X + p.x) / d, CY + F * (CH - Z - p.z) / d, roll, eyes)
    if lying:
        g = 1 + .05 * br; up = pose == "w"
        # curled on its side: the back an arc, the haunch before it, the nose by the paws
        def col(x, y, z):
            h = math.hypot(x - .135, (z - .055) * 1.05)
            if y < -.02 and h < .072: return DARK if .030 < h < .041 and z > .062 or h > .060 and z > .050 else GING
            if y < -.045 and z < .052 + .2 * max(0, .04 - x): return CREAM_
            k = (x + .32 * (z - .07) + .006 * math.sin(z * 90)) / .0385
            return DARK if band(k, .40 - max(0, .085 - z) * 3.5) and z > .052 else GING
        fur([el(.055, .004, .072 * g, .140, .078, .074 * g), el(.132, -.026, .058, .072, .056, .062), el(-.035, -.01, .062 * g, .070, .064, .060 * g), el(.0, -.03, .035, .09, .05, .035)], col, 12)
        for x, r in ((-.128, .1), (-.078, -.1)): fur([el(x, -.088, .0155, .0235, .026, .0155), el(x + .03, -.07, .018, .035, .02, .017)], lambda x, y, z: CREAM_, 4)
        tail([(.185, .012, .03), (.215, -.035, .024), (.17, -.082, .0185), (.10, -.098, .0175), (.03, -.100, .0175), (-.03, -.096, .0195)])
        if up: fur([el(-.05, -.02, .085, .062, .052, .062), el(-.065, -.03, .05, .055, .05, .045)], lambda x, y, z: CREAM_ if y < -.045 else GING, 4); head(-.078, -.045, .150, -.06, 0, "drowsy")
        else: head(-.100, -.062, .073 + .0025 * br, -.10, 1.0 if pose == "s3" else 0, "shut")
    else:
        sw = {"a0": 0, "ab": 0, "a1": 1, "a2": 2}[pose]
        def col(x, y, z):
            if y < -.018 and ((x + .004) / .030) ** 2 + ((z - .145) / .062) ** 2 < 1: return CREAM_
            if z > .05 and band((z + .35 * abs(x) + .004 * math.sin(x * 120)) / .034, .36) and abs(x + .004) > .028: return DARK
            h = math.hypot(abs(x) - .058, z - .045)
            return DARK if .036 < h < .047 and z > .05 and abs(x) > .05 else GING
        fur([el(0, .012, .058, .088, .070, .060), el(-.002, .004, .12, .058, .052, .085), el(-.004, -.012, .165, .044, .040, .05),
             el(-.056, -.02, .042, .036, .052, .044), el(.056, -.02, .042, .036, .052, .044)], col, 10)
        for x in (-.024, .018):
            fur([el(x, -.052, .05 + .016 * k, .0155, .0165, .02) for k in range(-2, 4)] + [el(x, -.064, .014, .020, .024, .0145)], lambda x, y, z: CREAM_ if z < .04 else DARK if band((z - .01) / .026, .3) else GING, 4)
        for s in (-1, 1): fur([el(s * .060, -.062, .0125, .024, .026, .0135)], lambda x, y, z: CREAM_, 2)
        tail([[(.075, .02, .022), (.125, .0, .017), (.172, -.03, .019), (.205, -.035, .045), (.213, -.03, .078)], [(.075, .02, .022), (.125, .0, .017), (.175, -.03, .022), (.198, -.035, .056), (.186, -.03, .088)],
              [(.075, .02, .022), (.125, .0, .017), (.170, -.03, .017), (.212, -.04, .030), (.240, -.036, .054)]][sw], tip=.024)
        head(-.005, -.038, .240, 0, 0, "shut" if pose == "ab" else "open")
CATS = ("s0", "s1", "s2", "s3", "w", "a0", "ab", "a1", "a2")

def hold(objs):
    for o in objs: o.is_holdout = True

# ---------- lights ----------
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 2.2
w.lightgroup = "sky"
def sunrot(az, el):  # az: 0 = straight from the window, + from the right; el up
    v = Vector((math.sin(az) * math.cos(el), math.cos(az) * math.cos(el), math.sin(el)))
    return v.to_track_quat("Z", "Y").to_euler()
light("SUN", (0, 0, 3), 5.5, "sun", "#ffffff", rot=sunrot(math.radians(-32), math.radians(33)))
light("SUN", (0, 0, 3), 5.5, "set", "#ffffff", rot=sunrot(math.radians(38), math.radians(13)))
light("AREA", (-.9, -3.4, 2.1), 105, "fill", "#ffffff", 1.5, (math.radians(60), 0, math.radians(-16)), 1.0)

room(); base = list(sc.objects)
# ---------- camera: level, the lens shifted down, so uprights stay upright and flats stay square ----------
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
co.location = (0, -D, CH); co.rotation_euler = (math.pi / 2, 0, 0); cam.sensor_width = 36; cam.lens = F * 36 / W
cam.shift_y = -(H / 2 - CY) / W; cam.clip_start = .1

r = sc.render; r.engine = "CYCLES"; r.resolution_x, r.resolution_y = W, H; r.film_transparent = True
p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "OPTIX"; p.get_devices()
for d in p.devices: d.use = d.type == "OPTIX"
c = sc.cycles; c.device = "GPU"; c.samples = SPP; c.use_denoising = False; c.pixel_filter_type = "BOX"; c.filter_width = .01; c.max_bounces = 7; c.sample_clamp_indirect = 3; c.use_adaptive_sampling = False
c.film_transparent_glass = False
vl.use_pass_object_index = True; vl.use_pass_normal = True; vl.use_pass_z = True; vl.use_pass_diffuse_color = True
sc.view_settings.view_transform = "Raw"
im = r.image_settings
try: im.media_type = "MULTI_LAYER_IMAGE"
except Exception: pass
im.file_format = "OPEN_EXR_MULTILAYER"; im.color_depth = "16"; im.exr_codec = "ZIP"
def shoot(name):
    r.filepath = os.path.join(OUT, name); bpy.ops.render.render(write_still=True)
def wipe(before):
    for o in [o for o in sc.objects if o not in before]: bpy.data.objects.remove(o, do_unlink=True)

if WHAT == "room":
    shoot("room")
else:
    def solo(make, names):
        keep = list(sc.objects)
        for n_, a in names:
            make(a)
            for o in keep:
                if o.type not in ("MESH", "CURVE"): continue
                # the curtains are drawn whole: what stands before them is laid over them in the picture
                if WHAT in ("curtain", "tie") and o not in ROD: o.visible_camera = False
                else: o.is_holdout = True
            shoot(n_); wipe(keep)
    if WHAT == "curtain": solo(curtain, [("curt%d" % i, f) for i, f in enumerate(FRAMES) if ONLY is None or i in ONLY])
    if WHAT == "tie": solo(lambda t: curtain((t, W0), True), [("tie%d" % i, 1 - i / (NT - 1)) for i in range(NT) if ONLY is None or i in ONLY])
    if WHAT == "cat":
        solo(cat, [("cat_" + q, q) for i, q in enumerate(CATS) if ONLY is None or i in ONLY])
        import json; f = os.path.join(OUT, "cat.json"); was = json.load(open(f)) if os.path.exists(f) else {}; json.dump({**was, **FACE}, open(f, "w"))
