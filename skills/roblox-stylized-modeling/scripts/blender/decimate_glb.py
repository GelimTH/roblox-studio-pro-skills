"""Bring an AI-generated GLB under the Roblox per-mesh budget, keeping UVs and texture.

  blender -b --factory-startup -P decimate_glb.py -- IN.glb OUT.glb [19500]
Joins all meshes, symmetric collapse-decimate on X, exports GLB + a .blend for anatomy_qa.py.
"""
import sys

import bpy

a = sys.argv[sys.argv.index("--") + 1:]
src, dst = a[0], a[1]
target = int(a[2]) if len(a) > 2 else 19500
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
if tris > target:
    d = o.modifiers.new("Dec", "DECIMATE"); d.ratio = target / tris * 0.98
    d.use_symmetry = True; d.symmetry_axis = "X"
    bpy.ops.object.modifier_apply(modifier="Dec")
after = sum(len(p.vertices) - 2 for p in o.data.polygons)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=True)
bpy.ops.wm.save_as_mainfile(filepath=dst.rsplit(".", 1)[0] + ".blend")
print(f'{{"ok": true, "tris_in": {tris}, "tris_out": {after}}}')
