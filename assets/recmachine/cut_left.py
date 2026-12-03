# Blender -b -P cut_left.py: из export/MachineParts.fbx берёт корпус и убирает всё левее центрального блока (контейнер, переход, левую стойку).
# Куски удаляются целиком (по центру связного куска). Результат: export/MachineBodyCut.fbx, центрированный по своему bbox; печатает числа для Config/Recycler.
import bpy, bmesh, os
from mathutils import Vector, Matrix
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "export")
CUT_X = -1.02  # метры Blender: левее этого центра куска всё удаляется
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f"{OUT}/MachineParts.fbx")
o = next(x for x in bpy.data.objects if x.name.startswith("Body"))
for x in list(bpy.data.objects):
    if x is not o: bpy.data.objects.remove(x)
world = o.matrix_world.copy()
b = bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table(); b.verts.index_update()
parent = list(range(len(b.verts)))
def find(a):
    while parent[a] != a:
        parent[a] = parent[parent[a]]; a = parent[a]
    return a
same = {}
for v in b.verts:
    k = tuple(round(c, 4) for c in v.co)
    if k in same: parent[find(v.index)] = find(same[k])
    else: same[k] = v.index
for e in b.edges:
    parent[find(e.verts[0].index)] = find(e.verts[1].index)
comps = {}
for v in b.verts: comps.setdefault(find(v.index), []).append(v)
dead = [v for c in comps.values() if sum((world @ v.co).x for v in c) / len(c) < CUT_X for v in c]
print("REMOVED verts", len(dead), "of", len(b.verts))
bmesh.ops.delete(b, geom=dead, context="VERTS")
b.to_mesh(o.data); b.free()
pts = [world @ v.co for v in o.data.vertices]
mn = Vector([min(p[i] for p in pts) for i in range(3)]); mx = Vector([max(p[i] for p in pts) for i in range(3)])
shift = (mn + mx) / 2  # новый центр относительно старого, метры Blender
o.data.transform(world.inverted() @ Matrix.Translation(-shift) @ world)
print("SHIFT_M", [round(v, 4) for v in shift])
print("SIZE_UNITS", [round(v * 100, 2) for v in (mx - mn)], "(blender x, y, z)")
bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
bpy.ops.export_scene.fbx(filepath=f"{OUT}/MachineBodyCut.fbx", use_selection=True, object_types={"MESH"}, apply_unit_scale=True, mesh_smooth_type="FACE")
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "SINGLE"; sc.display.shading.show_cavity = True
cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = 5.98
co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
co.location, co.rotation_euler = (0, -20, 0), (1.5708, 0, 0)
sc.render.resolution_x, sc.render.resolution_y = 1400, 800
sc.render.filepath = os.path.join(OUT, "preview_cut.png"); bpy.ops.render.render(write_still=True)
