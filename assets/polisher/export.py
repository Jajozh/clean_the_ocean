# Blender -b -P export.py: статичный меш полировочной машины, origin в центре bbox; размеры [x, z, y] как в Roblox -> export/machinedata.json.
import bpy, json, shutil
from mathutils import Vector, Matrix
SRC = "/Users/linar/Downloads/Telegram Desktop/Polishing 2"
OUT = "/Users/linar/Documents/roblox_projects/clean_the_ocean/assets/polisher/export"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f"{SRC}/Meshy_AI_Record_Press_Machine_20261113_texture.fbx")
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
print("OBJECTS", [(o.name, o.type, len(o.data.vertices) if o.type == "MESH" else 0, [m.type for m in o.modifiers]) for o in bpy.data.objects])
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    o.parent = None
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
if len(meshes) > 1:
    bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
cs = [v.co for v in o.data.vertices]
mn = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs))); mx = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
o.data.transform(Matrix.Translation(-(mn + mx) / 2)); d = mx - mn
o.name = "Polisher"
bpy.ops.export_scene.fbx(filepath=f"{OUT}/Polisher.fbx", use_selection=True, object_types={"MESH"}, apply_unit_scale=True, mesh_smooth_type="FACE")
json.dump({"Polisher": {"size": [round(d.x, 4), round(d.z, 4), round(d.y, 4)]}}, open(f"{OUT}/machinedata.json", "w"))
shutil.copy(f"{SRC}/Meshy_AI_Record_Press_Machine_20261113_texture.png", f"{OUT}/Polisher.png")
print("DIMS", d, "TRIS", sum(len(p.vertices) - 2 for p in o.data.polygons))
