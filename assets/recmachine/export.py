# Blender -b -P export.py: статичный меш перерабатывающей машины (без скелета, поза Static), origin в центре bbox; размеры [x, z, y] как в Roblox -> machinedata.json.
import bpy, json, shutil
from mathutils import Vector, Matrix
SRC = "/Users/linar/Downloads/Telegram Desktop/ModelRecMachine"
OUT = "/Users/linar/Documents/roblox_projects/clean_the_ocean/assets/recmachine/export"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f"{SRC}/RecMachine.fbx")
o = bpy.data.objects["RecycleStation"]; rig = bpy.data.objects["RecycleRig"]
act = bpy.data.actions.get("RecycleRig|Static")
if act: rig.animation_data.action = act
bpy.context.scene.frame_set(0)
bpy.context.view_layer.objects.active = o
for m in list(o.modifiers):
    if m.type == "ARMATURE": bpy.ops.object.modifier_apply(modifier=m.name)
bpy.data.objects.remove(rig)
o.parent = None
bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
cs = [v.co for v in o.data.vertices]
mn = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs))); mx = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
o.data.transform(Matrix.Translation(-(mn + mx) / 2)); d = mx - mn
o.name = "RecMachine"
bpy.ops.export_scene.fbx(filepath=f"{OUT}/RecMachine.fbx", use_selection=True, object_types={"MESH"}, apply_unit_scale=True, mesh_smooth_type="FACE")
json.dump({"RecMachine": {"size": [round(d.x, 4), round(d.z, 4), round(d.y, 4)]}}, open(f"{OUT}/machinedata.json", "w"))
shutil.copy(f"{SRC}/RecMachine_Color.png", f"{OUT}/RecMachine.png")
print("DIMS", d, "TRIS", sum(len(p.vertices) - 2 for p in o.data.polygons))
