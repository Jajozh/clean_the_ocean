import bpy, numpy as np
D="/Users/linar/Documents/roblox_projects/clean_the_ocean/assets/compass/"
a=[np.array(bpy.data.images.load(f"{D}prev_Q{i}.png").pixels[:],dtype=np.float32).reshape(600,500,4) for i in range(1,6)]
s=np.concatenate(a,1); im=bpy.data.images.new("s",2500,600,alpha=True); im.pixels=s.ravel(); im.filepath_raw=D+"preview_all.png"; im.file_format="PNG"; im.save()
