import bpy, math, mathutils
D="/Users/linar/Documents/roblox_projects/clean_the_ocean/assets/compass"
o=bpy.data.objects["Mesh_0"]
sc=bpy.context.scene
sc.render.engine="BLENDER_EEVEE"; sc.render.resolution_x=500; sc.render.resolution_y=600
cam=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera=cam
cam.location=(0,-6,0); cam.rotation_euler=(math.pi/2,0,0); cam.data.lens=60
l=bpy.data.objects.new("l",bpy.data.lights.new("l","SUN")); sc.collection.objects.link(l); l.rotation_euler=(1,0,.5); l.data.energy=4
w=bpy.data.worlds.new("w"); w.use_nodes=True; w.node_tree.nodes["Background"].inputs[1].default_value=1; sc.world=w
tex=[n for n in o.data.materials[0].node_tree.nodes if n.name=="Image Texture"][0]
for i in range(1,6):
    tex.image=bpy.data.images.load(f"{D}/Image_Q{i}.png")
    sc.render.filepath=f"{D}/prev_Q{i}.png"; bpy.ops.render.render(write_still=True)
