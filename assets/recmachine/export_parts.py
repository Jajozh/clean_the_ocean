# Blender -b -P export_parts.py: статичная машина по частям (Body, Door, Bale) в одном FBX + запечённые движения дверцы и тюка (оси Roblox-импорта, метры) -> export/machineparts.fbx, anim.json.
import bpy, bmesh, json
from mathutils import Vector, Matrix
SRC = "/Users/linar/Downloads/Telegram Desktop/ModelRecMachine/RecMachine.fbx"
OUT = "/Users/linar/Documents/roblox_projects/clean_the_ocean/assets/recmachine/export"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC)
rig = bpy.data.objects["RecycleRig"]; src = bpy.data.objects["RecycleStation"]; sc = bpy.context.scene

def R(v):  # Blender (x,y,z) -> локальные оси импортированного меша в Roblox (лицо к -z, скамья к -x)
    return [round(-v.x, 4), round(v.z, 4), round(v.y, 4)]

def track(bone, action, frames):
    rig.animation_data.action = bpy.data.actions[action]
    out = []
    sc.frame_set(frames[0]); p0 = (rig.matrix_world @ rig.pose.bones[bone].matrix).translation.copy()
    for f in frames:
        sc.frame_set(f); p = (rig.matrix_world @ rig.pose.bones[bone].matrix).translation
        out.append(R(p - p0))
    return out
door = track("Door", "RecycleRig|DoorOC", list(range(1, 75, 2)) + [74])
bale = track("Bale_01", "RecycleRig|VSEanima", list(range(1, 172, 6)))
json.dump({"fps": 24, "door": {"step": 2, "keys": door}, "bale": {"step": 6, "keys": bale}}, open(f"{OUT}/anim.json", "w"))

# поза Static, запекаем скелет в меш
rig.animation_data.action = bpy.data.actions["RecycleRig|Static"]; sc.frame_set(1)
bpy.context.view_layer.objects.active = src
for m in list(src.modifiers):
    if m.type == "ARMATURE": bpy.ops.object.modifier_apply(modifier=m.name)
names = [vg.name for vg in src.vertex_groups]
def dominant(v):
    return names[max(v.groups, key=lambda g: g.weight).group] if v.groups else "Root"
bm = bmesh.new(); bm.from_mesh(src.data)
dl = bm.verts.layers.deform.verify()
def vgroup(v):
    d = dict(v[dl].items()); return names[max(d, key=lambda k: d[k])] if d else "Root"
def part_of(face):
    n = {}
    for v in face.verts:
        g = vgroup(v); k = "Door" if g == "Door" else ("Bale" if g.startswith("Bale_") else "Body"); n[k] = n.get(k, 0) + 1
    return max(n, key=n.get)
parts = {"Body": [], "Door": [], "Bale": []}
for f in bm.faces: parts[part_of(f)].append(f.index)
print("FACES", {k: len(v) for k, v in parts.items()})
bm.free()
bpy.data.objects.remove(rig)
center = None
objs = []
for name in parts:
    o = src.copy(); o.data = src.data.copy(); o.name = name; o.parent = None; bpy.context.scene.collection.objects.link(o)
    b = bmesh.new(); b.from_mesh(o.data); b.faces.ensure_lookup_table()
    keep = set(parts[name]); b.faces.ensure_lookup_table()
    dead = [f for f in b.faces if f.index not in keep]
    bmesh.ops.delete(b, geom=dead, context="FACES"); 
    # тюк: оставляем один из десяти (все лежат в одной точке в позе Static)
    if name == "Bale":
        b.faces.ensure_lookup_table(); b.verts.ensure_lookup_table()
        import collections
        # разбиваем на связные куски и берём первый
        seen, comps = set(), []
        for v in b.verts:
            if v.index in seen: continue
            stack, comp = [v], []
            while stack:
                x = stack.pop()
                if x.index in seen: continue
                seen.add(x.index); comp.append(x)
                for e in x.link_edges: stack.append(e.other_vert(x))
            comps.append(comp)
        print("BALE components", len(comps), [len(c) for c in comps])
        extra = [v for c in comps[1:] for v in c]
        bmesh.ops.delete(b, geom=extra, context="VERTS")
    bmesh.ops.delete(b, geom=[v for v in b.verts if not v.link_faces], context="VERTS")
    b.to_mesh(o.data); b.free()
    o.vertex_groups.clear(); o.modifiers.clear(); objs.append(o)
bpy.data.objects.remove(src)
# общий центр = bbox всех частей вместе
allv = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
mn = Vector((min(v.x for v in allv), min(v.y for v in allv), min(v.z for v in allv))); mx = Vector((max(v.x for v in allv), max(v.y for v in allv), max(v.z for v in allv)))
c = (mn + mx) / 2
for o in objs: o.data.transform(Matrix.Translation(-c)); print("PART", o.name, len(o.data.polygons), "tris", sum(len(p.vertices)-2 for p in o.data.polygons))
bpy.ops.object.select_all(action="DESELECT")
for o in objs: o.select_set(True)
bpy.ops.export_scene.fbx(filepath=f"{OUT}/MachineParts.fbx", use_selection=True, object_types={"MESH"}, apply_unit_scale=True, mesh_smooth_type="FACE")
print("DONE", [round(x, 4) for x in (mx - mn)])
