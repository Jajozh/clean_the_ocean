# blender -b -P make_bags.py : мешок-сетка в трёх состояниях (BagEmpty/BagHalf/BagFull) по референсу: чёрная ромбовидная сетка,
# внутри разноцветный мусор, две ручки по бокам, полный мешок завязан оранжевой плетёной верёвкой, сверху собранная рюшами чёрная ткань.
# Экспорт FBX рядом со скриптом. Единицы: 1 = 1 метр, z вверх.
import bpy, bmesh, math, os, random
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
out = os.path.dirname(os.path.abspath(__file__))

def mat(name, rgb, rough=0.5, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    return m
BLACK, ROPE = mat("NetBlack", (0.015, 0.015, 0.02), 0.25), mat("Rope", (0.62, 0.30, 0.07), 0.6)
TRASH = {k: mat(k, c, r, m) for k, c, r, m in [
    ("Clear", (0.85, 0.9, 0.95), 0.15, 0), ("Green", (0.1, 0.55, 0.15), 0.25, 0), ("Red", (0.8, 0.06, 0.05), 0.3, 0.3),
    ("Yellow", (0.95, 0.65, 0.08), 0.4, 0), ("Blue", (0.1, 0.2, 0.9), 0.4, 0), ("White", (0.92, 0.92, 0.9), 0.6, 0), ("Silver", (0.7, 0.7, 0.72), 0.3, 0.8)]}

def smooth(a, b, t): return a + (b - a) * (1 - math.cos(math.pi * t)) / 2

def profile(ctrl, per=5):
    """ctrl: [(z, r)] снизу вверх -> плавный список колец (cosine-интерполяция)."""
    out_ = []
    for (z0, r0), (z1, r1) in zip(ctrl, ctrl[1:]):
        for k in range(per):
            t = k / per; out_.append((smooth(z0, z1, t), smooth(r0, r1, t)))
    out_.append(ctrl[-1]); return out_

def new_obj(name, bm, material):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    me.materials.append(material); return o

def net(name, ctrl, seg=52, squash=0.8, thick=0.006):
    """Ромбовидная сетка: рёбра только по диагоналям решётки (кольцо i, высота j), потом Wireframe даёт нити."""
    rings = profile(ctrl); bm = bmesh.new(); vs = {}
    for j, (z, r) in enumerate(rings):
        for i in range(seg):
            if (i + j) % 2 == 0:
                a = 2 * math.pi * i / seg
                vs[(i, j)] = bm.verts.new((r * math.cos(a), r * squash * math.sin(a), z))
    for (i, j), v in vs.items():
        for dj in (1,):
            for di in (1, -1):
                w = vs.get(((i + di) % seg, j + dj))
                if w and w is not v and (w.co - v.co).length > 1e-5 and not bm.edges.get((v, w)): bm.edges.new((v, w))
    o = new_obj(name, bm, BLACK)  # у Wireframe нужны грани, поэтому рёбра -> кривая с толщиной -> меш
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="CURVE"); c = bpy.context.object
    c.data.bevel_depth = thick / 2; c.data.bevel_resolution = 0; c.data.fill_mode = "FULL"
    bpy.ops.object.convert(target="MESH"); o = bpy.context.object; o.name = name
    o.data.materials.clear(); o.data.materials.append(BLACK)
    for p in o.data.polygons: p.use_smooth = True
    return o

def ruffle(name, z0, r0, r1, h, seed=3):
    """Собранная рюшами чёрная ткань над завязкой: воронка с волнистым краем."""
    random.seed(seed); bm = bmesh.new(); N, M = 48, 8; g = []
    for j in range(M + 1):
        t = j / M; row = []
        for i in range(N):
            a = 2 * math.pi * i / N
            wave = 1 + t * (0.16 * math.sin(7 * a + 1) + 0.08 * math.sin(13 * a) + random.uniform(-0.05, 0.05))
            r = smooth(r0, r1, t) * wave
            row.append(bm.verts.new((r * math.cos(a), r * 0.8 * math.sin(a), z0 + h * t ** 0.8 + 0.02 * t * math.sin(9 * a))))
        g.append(row)
    for j in range(M):
        for i in range(N): bm.faces.new((g[j][i], g[j][(i + 1) % N], g[j + 1][(i + 1) % N], g[j + 1][i]))
    o = new_obj(name, bm, BLACK)
    s = o.modifiers.new("Sol", "SOLIDIFY"); s.thickness = 0.006
    bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="Sol")
    for p in o.data.polygons: p.use_smooth = True
    return o

def torus(name, loc, rot, major, minor, material, seg=24):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=seg, minor_segments=8, location=loc, rotation=rot)
    o = bpy.context.object; o.name = name; o.data.materials.append(material); return o

def trash_item(kind, loc, rot, s):
    if kind == "bottle":
        bpy.ops.mesh.primitive_cylinder_add(radius=0.03 * s, depth=0.12 * s, vertices=12, location=(0, 0, 0))
        body = bpy.context.object
        bpy.ops.mesh.primitive_cone_add(radius1=0.03 * s, radius2=0.011 * s, depth=0.05 * s, vertices=12, location=(0, 0, 0.085 * s)); neck = bpy.context.object
        bpy.ops.mesh.primitive_cylinder_add(radius=0.013 * s, depth=0.015 * s, vertices=10, location=(0, 0, 0.118 * s)); cap = bpy.context.object
        body.data.materials.append(TRASH[random.choice(["Clear", "Clear", "Green"])]); neck.data.materials.append(body.data.materials[0])
        cap.data.materials.append(TRASH[random.choice(["Blue", "Red", "Yellow"])]); parts = [body, neck, cap]
    elif kind == "can":
        bpy.ops.mesh.primitive_cylinder_add(radius=0.032 * s, depth=0.095 * s, vertices=14); b = bpy.context.object
        b.data.materials.append(TRASH[random.choice(["Red", "Yellow", "Silver", "Green"])]); parts = [b]
    else:  # пакет/плёнка
        bpy.ops.mesh.primitive_ico_sphere_add(radius=0.055 * s, subdivisions=2); b = bpy.context.object
        b.scale = (1.3, 1, 0.55); b.data.materials.append(TRASH[random.choice(["White", "White", "Yellow"])]); parts = [b]
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join(); o = bpy.context.object
    o.location, o.rotation_euler = loc, rot; return o

def trash(name, n, zmax, ctrl, seed=11):
    seed = sum(map(ord, name))  # свой хаос у каждого состояния
    """Мусор плотно внутри оболочки профиля (минус запас на нить), z до zmax."""
    random.seed(seed); items = []; tries = 0
    rings = profile(ctrl)
    def rad(z):
        for (za, ra), (zb, rb) in zip(rings, rings[1:]):
            if za <= z <= zb: return ra + (rb - ra) * (z - za) / max(zb - za, 1e-6)
        return 0
    while len(items) < n and tries < 4000:
        tries += 1
        z = random.uniform(rings[0][0] + 0.06, zmax + 0.03); r = rad(z) - 0.095
        if r < 0.03: continue
        a = random.uniform(0, 2 * math.pi); d = r * math.sqrt(random.random())
        loc = (d * math.cos(a), d * 0.8 * math.sin(a), z)
        if any((Vector(loc) - Vector(o.location)).length < 0.05 for o in items): continue
        items.append(trash_item(random.choice(["bottle", "bottle", "can", "can", "bag"]), loc, (random.uniform(0, 6.28), random.uniform(0, 6.28), random.uniform(0, 6.28)), random.uniform(0.6, 1.1)))
    bpy.ops.object.select_all(action="DESELECT")
    for o in items: o.select_set(True)
    if not items: return None
    bpy.context.view_layer.objects.active = items[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = name; return o

STATES = {
    # (z, r) снизу вверх; полный: выпуклый мешок, суживается в горловину под завязкой z=0.30
    "BagFull": dict(ctrl=[(-0.27, 0.02), (-0.25, 0.09), (-0.19, 0.18), (-0.08, 0.255), (0.05, 0.27), (0.15, 0.22), (0.23, 0.12), (0.29, 0.04)], items=70, zmax=0.19, tie=True),
    # половина: мешок висит, горловина открыта, мусор на дне
    "BagHalf": dict(ctrl=[(-0.2, 0.02), (-0.18, 0.08), (-0.12, 0.15), (-0.02, 0.2), (0.1, 0.22), (0.2, 0.22)], items=26, zmax=-0.05, tie=False),
    # пустой: сдутый, лежит плоской чашей, горловина открыта
    "BagEmpty": dict(ctrl=[(-0.09, 0.02), (-0.08, 0.1), (-0.04, 0.18), (0.04, 0.23), (0.11, 0.24)], items=0, zmax=0, tie=False),
}
for name, s in STATES.items():
    ctrl = s["ctrl"]; top_z, top_r = ctrl[-1]; objs = [net(name + "_Net", ctrl)]
    if s["tie"]:
        objs.append(ruffle(name + "_Top", top_z - 0.01, 0.04, 0.15, 0.15))
        objs.append(torus(name + "_Rope", (0, 0, top_z + 0.005), (0, 0, 0), 0.052, 0.018, ROPE))
        objs.append(torus(name + "_Rope2", (0, 0, top_z + 0.022), (0.1, 0.1, 0.6), 0.05, 0.016, ROPE))
        objs.append(torus(name + "_Knot", (0.05, -0.02, top_z - 0.01), (1.2, 0.3, 0.2), 0.035, 0.016, ROPE))
    else:
        objs.append(torus(name + "_Mouth", (0, 0, top_z), (0, 0, 0), top_r, 0.011, BLACK, 28)); objs[-1].scale.y = 0.8
    hz = top_z - (0.14 if s["tie"] else 0.0)
    rg = profile(ctrl); hr = min(rg, key=lambda p: abs(p[0] - hz))[1] + 0.012
    for sx in (-1, 1):  # ручки по бокам: вертикальные петли, за которые держат руки
        objs.append(torus(name + f"_Handle{sx}", (sx * hr, 0, hz + 0.02), (math.pi / 2, 0, math.pi / 2), 0.06, 0.02, BLACK))
    if s["items"]:
        t = trash(name + "_Trash", s["items"], s["zmax"], ctrl)
        if t: objs.append(t)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(out, name + ".fbx"), use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL")
    print(name, "tris", sum(len(o.data.polygons) for o in objs if o.type == "MESH"))
    bpy.ops.object.delete()
print("OK")
