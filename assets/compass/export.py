# Blender -b -P export.py: экспорт меша компаса и подиума (origin в центре bbox) + размеры в showcasedata.json (метры Blender, [x, z, y] как в Roblox).
import bpy, json, shutil
from mathutils import Vector, Matrix
OUT = "/Users/linar/Documents/roblox_projects/clean_the_ocean/assets/compass/export"
SRC = "/Users/linar/Downloads/Telegram Desktop/Meshy_AI_Golden_Compass_20261122_texture.blend"
with bpy.data.libraries.load(SRC) as (s, d):
    d.objects = ["Mesh_0"]
comp = d.objects[0]; bpy.context.scene.collection.objects.link(comp)
bpy.ops.import_scene.fbx(filepath="/Users/linar/Downloads/Telegram Desktop/Showcase/showcase.fbx")
pod = bpy.data.objects["Showcase"]
data = {}
def export(o, name):
    o.name = name; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = o.data; cs = [v.co for v in me.vertices]
    mn = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs))); mx = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
    c = (mn + mx) / 2; me.transform(Matrix.Translation(-c)); dims = mx - mn
    bpy.ops.export_scene.fbx(filepath=f"{OUT}/{name}.fbx", use_selection=True, object_types={"MESH"}, apply_unit_scale=True, mesh_smooth_type="FACE")
    data[name] = {"file": f"{name}.fbx", "size": [round(dims.x, 4), round(dims.z, 4), round(dims.y, 4)]}
    print("exported", name, len(me.polygons), dims)
export(comp, "Compass"); export(pod, "Podium")
json.dump(data, open(f"{OUT}/showcasedata.json", "w"), indent=1)
for i in range(1, 6): shutil.copy(f"{OUT}/../Image_Q{i}.png", f"{OUT}/Compass_Q{i}.png")
shutil.copy("/Users/linar/Downloads/Telegram Desktop/Showcase/Showcase_BaseColor.png", f"{OUT}/Podium.png")
