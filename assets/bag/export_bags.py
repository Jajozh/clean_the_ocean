import bpy
for o in list(bpy.data.objects):
    if o.name.split(".")[0] in ("ShellOpen", "BlackOpen", "ShellTied", "BlackTied", "tmp1", "tmp2", "tmp3", "tmp4"):
        bpy.data.objects.remove(o, do_unlink=True)
print("left", [o.name for o in bpy.data.objects if not o.name.startswith(("Trash_", "Master_"))])
import bmesh, json, os, re, math
from mathutils import Matrix, Vector
OUT = "/Users/linar/Documents/roblox_projects/clean_the_ocean/assets/bag/export"
os.makedirs(OUT, exist_ok=True)
B = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))  # оси Blender (z вверх) -> Roblox (y вверх)
def rv(v): return [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]

import numpy as np
img0 = bpy.data.images["Image_0"]
px = np.array(img0.pixels[:], dtype=np.float32).reshape(img0.size[1], img0.size[0], 4)
S = 64; blocks = px[:, :, :3].mean(axis=2)[: img0.size[1] // S * S, : img0.size[0] // S * S].reshape(img0.size[1] // S, S, img0.size[0] // S, S).mean(axis=(1, 3))
by, bx = np.unravel_index(np.argmin(blocks), blocks.shape)
DARK_UV = ((bx + 0.5) * S / img0.size[0], (by + 0.5) * S / img0.size[1])  # самый тёмный участок текстуры сетки: чёрное дно и верёвка берут цвет оттуда
print("dark uv", DARK_UV, float(blocks.min()))

def merged(src, extra, name, shift_x=0.0):
    """Копия мешка в начале координат + доп. детали; чёрные грани получают UV тёмного пятна текстуры -> один материал, один меш."""
    o = src.copy(); o.data = src.data.copy(); o.name = name; o.location = (0, 0, 0)
    bpy.context.scene.collection.objects.link(o)
    parts = []
    for r in extra:
        c = r.copy(); c.data = r.data.copy(); c.location.x -= shift_x; bpy.context.scene.collection.objects.link(c); parts.append(c)
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts: p.select_set(True)
    o.select_set(True); bpy.context.view_layer.objects.active = o
    if parts: bpy.ops.object.join(); o = bpy.context.object
    me = o.data
    names = [m.name if m else "" for m in me.materials]
    black = {i for i, n in enumerate(names) if n == "NetBlack"}
    keep = names.index("Material_0")
    bm = bmesh.new(); bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        if f.material_index in black:
            for l in f.loops: l[uv].uv = DARK_UV
        f.material_index = 0
    bm.to_mesh(me); bm.free()
    mat0 = me.materials[keep]; me.materials.clear(); me.materials.append(mat0)
    return o

def export_part(o, name, tex):
    o.name = name; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = o.data; xs = [v.co for v in me.vertices]
    mn = Vector((min(c.x for c in xs), min(c.y for c in xs), min(c.z for c in xs))); mx = Vector((max(c.x for c in xs), max(c.y for c in xs), max(c.z for c in xs)))
    c = (mn + mx) / 2; me.transform(Matrix.Translation(-c))
    dims = mx - mn
    path = f"{OUT}/{name}.fbx"
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, apply_unit_scale=True, mesh_smooth_type="FACE")
    print("exported", name, len(me.polygons), "tris-ish", dims)
    return {"file": f"{name}.fbx", "tex": tex, "size": [round(dims.x, 4), round(dims.z, 4), round(dims.y, 4)], "center": rv(c)}

empty, tied, full = bpy.data.objects["Bag_Empty"], bpy.data.objects["Bag_FullTied"], bpy.data.objects["Bag_Full"]
ropes = [o for o in bpy.data.objects if o.name.startswith("Rope_")]
data = {"parts": {}, "states": {}}
parts = data["parts"]
parts["shellOpen"] = export_part(merged(empty, [], "ShellOpen"), "ShellOpen", "Image_0")
parts["shellTied"] = export_part(merged(tied, ropes, "ShellTied", tied.location.x), "ShellTied", "Image_0")

def items(bag):
    out = []
    for o in bag.children:
        m = re.match(r"^Trash_(.*?)(\.\d+)?$", o.name)
        if not m: continue
        R = B @ o.rotation_euler.to_matrix() @ B.transposed()
        out.append({"name": m.group(1), "pos": rv(o.location), "rot": [round(R[i][j], 4) for i in range(3) for j in range(3)]})
    return out
data["states"] = {"empty": {"parts": ["shellOpen"], "items": []},
                  "full": {"parts": ["shellOpen"], "items": items(full)},
                  "tied": {"parts": ["shellTied"], "items": items(tied)}}
# текстура сетки
img = bpy.data.images["Image_0"]; img.filepath_raw = f"{OUT}/Image_0.png"; img.file_format = "PNG"; img.save()
# проверка осей: банан в Blender vs размер в игре
mb = bpy.data.objects.get("Master_BananaPeel_Voxel")
if mb: data["check_banana"] = [round(x, 3) for x in mb.dimensions]
json.dump(data, open(f"{OUT}/bagdata.json", "w"))
print("DONE", {k: len(v["items"]) for k, v in data["states"].items()}, data.get("check_banana"), img.size[:])
for o in list(bpy.data.objects):  # экспортные копии больше не нужны: в сцене остаются только три мешка
    if o.name.split(".")[0] in ("ShellOpen", "ShellTied"):
        bpy.data.objects.remove(o, do_unlink=True)
print("clean", [o.name for o in bpy.data.objects if not o.name.startswith(("Trash_", "Master_"))])
