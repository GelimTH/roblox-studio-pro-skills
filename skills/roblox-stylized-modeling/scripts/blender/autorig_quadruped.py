"""
Portable Quadruped Auto-Rig & Roblox Skinning Exporter (Blender 4.x / 5.x)
---------------------------------------------------------------------------
Takes any static quadruped creature/boss/mount/pet (.glb or .blend, facing -Y in Blender
or standard Hunyuan3D 2.1 orientation), grounds paws cleanly to Z=0, fits a symmetric
20-bone quadruped skeleton proportionally to the mesh bounding box, solves Bone Heat
weights (with smooth anatomical capsule fallback), applies angle-based smooth shading
(42 deg default) + 3-pass Laplacian weight smoothing + Roblox max-4-bone limit, optionally
renders a 3-pose Workbench deformation QA check, and exports a clean Roblox-ready skinned GLB.

Usage:
  blender -b --factory-startup -P scripts/blender/autorig_quadruped.py -- \
    --input path/to/creature_roblox.glb \
    --out path/to/creature_rigged.glb \
    [--save-blend path/to/creature_rigged.blend] \
    [--qa-dir path/to/rig_qa] \
    [--smooth-angle 42] \
    [--smooth-passes 3]
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Auto-rig a quadruped mesh for Roblox Studio")
    ap.add_argument("--input", required=True, help="Input .glb, .gltf, .fbx, or .blend")
    ap.add_argument("--out", required=True, help="Output rigged .glb path")
    ap.add_argument("--save-blend", default="", help="Optional .blend copy output path")
    ap.add_argument("--qa-dir", default="", help="Optional folder to render 3-pose deformation QA PNGs")
    ap.add_argument("--smooth-angle", type=float, default=42.0, help="Auto-smooth crease angle in degrees (default 42)")
    ap.add_argument("--smooth-passes", type=int, default=3, help="Laplacian weight smoothing passes (default 3)")
    return ap.parse_args(argv)


def load_mesh(input_path: Path) -> bpy.types.Object:
    ext = input_path.suffix.lower()
    if ext == ".blend":
        bpy.ops.wm.open_mainfile(filepath=str(input_path))
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        if ext in (".glb", ".gltf"):
            bpy.ops.import_scene.gltf(filepath=str(input_path))
        elif ext == ".fbx":
            bpy.ops.import_scene.fbx(filepath=str(input_path))
        elif ext == ".obj":
            bpy.ops.wm.obj_import(filepath=str(input_path))
        else:
            raise ValueError(f"Unsupported input format: {ext}")

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"No mesh objects found in {input_path}")

    # Join multiple mesh parts into one clean skinned MeshPart if needed
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()

    mesh_obj = bpy.context.view_layer.objects.active
    mesh_obj.name = "Creature_Mesh"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return mesh_obj


def main() -> None:
    args = parse_args()
    in_path = Path(args.input).resolve()
    out_glb = Path(args.out).resolve()
    out_glb.parent.mkdir(parents=True, exist_ok=True)

    mesh_obj = load_mesh(in_path)

    # 1. Center X, ground lowest vertices cleanly at Z = 0, and light vertex cleanup
    verts = mesh_obj.data.vertices
    xs = [v.co.x for v in verts]
    ys = [v.co.y for v in verts]
    zs = [v.co.z for v in verts]
    x_mid = 0.5 * (min(xs) + max(xs))
    y_mid = 0.5 * (min(ys) + max(ys))
    z_min = min(zs)
    for v in verts:
        v.co.x -= x_mid
        v.co.y -= y_mid
        v.co.z -= z_min
    mesh_obj.data.update()

    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0003)
    bpy.ops.mesh.delete_loose()
    bpy.ops.object.mode_set(mode="OBJECT")

    # Re-measure normalized bounding box (assumes creature faces -Y, tail toward +Y, +Z up)
    xs = [v.co.x for v in mesh_obj.data.vertices]
    ys = [v.co.y for v in mesh_obj.data.vertices]
    zs = [v.co.z for v in mesh_obj.data.vertices]
    half_w = max(abs(min(xs)), abs(max(xs)), 1e-4)
    half_l = max(abs(min(ys)), abs(max(ys)), 1e-4)
    height = max(max(zs) - min(zs), 1e-4)
    print(f"Prepared mesh: verts={len(mesh_obj.data.vertices)}, polys={len(mesh_obj.data.polygons)}, "
          f"dims=({half_w*2:.3f}, {half_l*2:.3f}, {height:.3f})")

    # 2. Proportional 20-bone Quadruped Armature (normalized coordinates -> mesh dimensions)
    # nx in [-1..1] * half_w, ny in [-1..1] * half_l (-1 = snout, +1 = tail tip), nz in [0..1] * height
    def P(nx: float, ny: float, nz: float) -> Vector:
        return Vector((nx * half_w, ny * half_l, nz * height))

    bone_specs = [
        ("Root",         None,           P( 0.00,  0.18, 0.41), P( 0.00,  0.04, 0.49)),
        ("Spine_1",      "Root",         P( 0.00,  0.04, 0.49), P( 0.00, -0.18, 0.56)),
        ("Spine_2",      "Spine_1",      P( 0.00, -0.18, 0.56), P( 0.00, -0.48, 0.60)),
        ("Neck",         "Spine_2",      P( 0.00, -0.48, 0.60), P( 0.00, -0.68, 0.58)),
        ("Head",         "Neck",         P( 0.00, -0.68, 0.58), P( 0.00, -0.95, 0.54)),
        # Single centered 3-segment tail
        ("Tail_1",       "Root",         P( 0.00,  0.30, 0.39), P( 0.00,  0.54, 0.31)),
        ("Tail_2",       "Tail_1",       P( 0.00,  0.54, 0.31), P( 0.00,  0.76, 0.28)),
        ("Tail_3",       "Tail_2",       P( 0.00,  0.76, 0.28), P( 0.00,  0.98, 0.35)),
        # Front Legs
        ("FrontUpper_L", "Spine_2",      P(-0.56, -0.37, 0.54), P(-0.65, -0.36, 0.27)),
        ("FrontLower_L", "FrontUpper_L", P(-0.65, -0.36, 0.27), P(-0.68, -0.49, 0.09)),
        ("FrontPaw_L",   "FrontLower_L", P(-0.68, -0.49, 0.09), P(-0.68, -0.58, 0.02)),
        ("FrontUpper_R", "Spine_2",      P( 0.56, -0.37, 0.54), P( 0.65, -0.36, 0.27)),
        ("FrontLower_R", "FrontUpper_R", P( 0.65, -0.36, 0.27), P( 0.68, -0.49, 0.09)),
        ("FrontPaw_R",   "FrontLower_R", P( 0.68, -0.49, 0.09), P( 0.68, -0.58, 0.02)),
        # Back Legs
        ("BackUpper_L",  "Root",         P(-0.44,  0.17, 0.45), P(-0.53,  0.26, 0.23)),
        ("BackLower_L",  "BackUpper_L",  P(-0.53,  0.26, 0.23), P(-0.56,  0.24, 0.07)),
        ("BackPaw_L",    "BackLower_L",  P(-0.56,  0.24, 0.07), P(-0.56,  0.15, 0.02)),
        ("BackUpper_R",  "Root",         P( 0.44,  0.17, 0.45), P( 0.53,  0.26, 0.23)),
        ("BackLower_R",  "BackUpper_R",  P( 0.53,  0.26, 0.23), P( 0.56,  0.24, 0.07)),
        ("BackPaw_R",    "BackLower_R",  P( 0.56,  0.24, 0.07), P( 0.56,  0.15, 0.02)),
    ]

    arm_data = bpy.data.armatures.new("CreatureRig_Data")
    arm_obj = bpy.data.objects.new("CreatureRig", arm_data)
    bpy.context.collection.objects.link(arm_obj)

    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    edit_bones = {}
    for name, parent_name, head, tail in bone_specs:
        eb = arm_data.edit_bones.new(name)
        eb.head = head
        eb.tail = tail
        eb.use_deform = True
        if parent_name:
            eb.parent = edit_bones[parent_name]
            eb.use_connect = (eb.head - eb.parent.tail).length < 0.01 * height
        edit_bones[name] = eb
    bpy.ops.object.mode_set(mode="OBJECT")

    # 3. Bone Heat Skinning + Automatic Capsule Fallback
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
        print("ARMATURE_AUTO succeeded!")
    except Exception as exc:
        print("ARMATURE_AUTO fallback:", exc)
        bpy.ops.object.parent_set(type="ARMATURE_NAME")

    def count_unweighted() -> int:
        return sum(1 for v in mesh_obj.data.vertices if sum(g.weight for g in v.groups) < 0.01)

    unweighted = count_unweighted()
    print(f"Post-AUTO unweighted vertices: {unweighted}/{len(mesh_obj.data.vertices)}")

    if unweighted > 0:
        print("Filling unweighted vertices via anatomical capsule solver...")
        bone_segs = []
        for name, _, head, tail in bone_specs:
            vg = mesh_obj.vertex_groups.get(name) or mesh_obj.vertex_groups.new(name=name)
            is_limb = ("Front" in name or "Back" in name or "Tail" in name)
            sigma = (0.09 if is_limb else 0.16) * height
            bone_segs.append((vg, head, tail, sigma, name))

        def pt_seg_dist(pt: Vector, a: Vector, b: Vector) -> float:
            ab = b - a
            t = max(0.0, min(1.0, (pt - a).dot(ab) / max(ab.length_squared, 1e-8)))
            return (pt - (a + ab * t)).length

        for v in mesh_obj.data.vertices:
            if sum(g.weight for g in v.groups) >= 0.01:
                continue
            p = v.co
            scored = []
            for vg, a, b, sigma, bname in bone_segs:
                d = pt_seg_dist(p, a, b)
                if bname.endswith("_L") and p.x > 0.03 * half_w:
                    d += 0.5 * height
                elif bname.endswith("_R") and p.x < -0.03 * half_w:
                    d += 0.5 * height
                scored.append((math.exp(-((d / sigma) ** 2.2)), vg))
            scored.sort(key=lambda item: item[0], reverse=True)
            top = scored[:4]
            s = sum(w for w, _ in top)
            if s > 1e-9:
                for w, vg in top:
                    if w / s > 0.01:
                        vg.add([v.index], w / s, "REPLACE")
        print(f"Post-capsule unweighted: {count_unweighted()}")

    # 4. Angle-based Smooth Shading (muscles smooth, crystals/armor crisp!)
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    try:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(args.smooth_angle))
    except Exception:
        bpy.ops.object.shade_smooth()

    # 5. Laplacian Weight Smoothing + Roblox Strict Max-4-Bone Influences
    if args.smooth_passes > 0:
        bm = bmesh.new()
        bm.from_mesh(mesh_obj.data)
        bm.verts.ensure_lookup_table()
        neighbors = [[e.other_vert(v).index for e in v.link_edges] for v in bm.verts]
        bm.free()

        n_verts = len(mesh_obj.data.vertices)
        wmap = [{g.group: g.weight for g in v.groups if g.weight > 1e-5} for v in mesh_obj.data.vertices]
        for _ in range(args.smooth_passes):
            nxt = []
            for i in range(n_verts):
                nbs = neighbors[i]
                if not nbs:
                    nxt.append(dict(wmap[i]))
                    continue
                acc = {g: w * 0.65 for g, w in wmap[i].items()}
                nb_s = 0.35 / len(nbs)
                for nb in nbs:
                    for g, w in wmap[nb].items():
                        acc[g] = acc.get(g, 0.0) + w * nb_s
                top = sorted(acc.items(), key=lambda kv: kv[1], reverse=True)[:4]
                tot = sum(w for _, w in top)
                nxt.append({g: w / tot for g, w in top if w / tot > 0.005} if tot > 1e-9 else dict(wmap[i]))
            wmap = nxt

        for vg in mesh_obj.vertex_groups:
            vg.remove(list(range(n_verts)))
        for i, wm in enumerate(wmap):
            for g_idx, w in wm.items():
                mesh_obj.vertex_groups[g_idx].add([i], w, "REPLACE")

    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

    # 6. Optional 3-Pose Workbench Deformation QA Renders
    if args.qa_dir:
        qa_dir = Path(args.qa_dir).resolve()
        qa_dir.mkdir(parents=True, exist_ok=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.display.shading.light = "STUDIO"
        scene.display.shading.color_type = "TEXTURE"
        scene.render.resolution_x = 640
        scene.render.resolution_y = 480
        scene.render.image_settings.file_format = "PNG"

        cam_data = bpy.data.cameras.new("QACam")
        cam_obj = bpy.data.objects.new("QACam", cam_data)
        bpy.context.collection.objects.link(cam_obj)
        scene.camera = cam_obj

        def aim_cam(pos: tuple[float, float, float], tgt: tuple[float, float, float]) -> None:
            cam_obj.location = Vector(pos)
            cam_obj.rotation_euler = (Vector(tgt) - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

        def reset_pose() -> None:
            for pb in arm_obj.pose.bones:
                pb.rotation_mode = "XYZ"
                pb.rotation_euler = (0, 0, 0)
                pb.location = (0, 0, 0)
            bpy.context.view_layer.update()

        def set_rot(bname: str, rx: float = 0, ry: float = 0, rz: float = 0) -> None:
            pb = arm_obj.pose.bones[bname]
            pb.rotation_mode = "XYZ"
            pb.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))

        d = max(half_l * 2.2, height * 2.0)
        reset_pose()
        aim_cam((d, -d * 0.72, height * 0.88), (0, 0, height * 0.46))
        scene.render.filepath = str(qa_dir / "pose1_neutral.png")
        bpy.ops.render.render(write_still=True)

        reset_pose()
        set_rot("FrontUpper_L", rx=26); set_rot("FrontLower_L", rx=-32)
        set_rot("FrontUpper_R", rx=-18)
        set_rot("BackUpper_R", rx=22); set_rot("BackLower_R", rx=-24)
        set_rot("BackUpper_L", rx=-18)
        set_rot("Head", rx=-8, rz=12)
        set_rot("Tail_1", rz=18); set_rot("Tail_2", rz=22); set_rot("Tail_3", rz=18)
        bpy.context.view_layer.update()
        scene.render.filepath = str(qa_dir / "pose2_walk.png")
        bpy.ops.render.render(write_still=True)

        reset_pose()
        set_rot("Spine_1", rx=-16); set_rot("Spine_2", rx=-18)
        set_rot("Neck", rx=-18); set_rot("Head", rx=-16, rz=-10)
        set_rot("FrontUpper_L", rx=38); set_rot("FrontLower_L", rx=-42)
        set_rot("FrontUpper_R", rx=38); set_rot("FrontLower_R", rx=-42)
        set_rot("Tail_1", rx=-12, rz=-28); set_rot("Tail_2", rx=-14, rz=-34); set_rot("Tail_3", rx=-10, rz=-26)
        bpy.context.view_layer.update()
        aim_cam((d * 0.95, -d * 0.78, height * 0.98), (0, -half_l * 0.05, height * 0.56))
        scene.render.filepath = str(qa_dir / "pose3_roar_whip.png")
        bpy.ops.render.render(write_still=True)

        reset_pose()
        bpy.data.objects.remove(cam_obj, do_unlink=True)

    # 7. Save optional .blend copy & Export Clean Skinned GLB for Roblox Studio
    if args.save_blend:
        bpath = Path(args.save_blend).resolve()
        bpath.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(bpath))

    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.export_scene.gltf(
        filepath=str(out_glb),
        export_format="GLB",
        use_selection=True,
        export_skins=True,
        export_all_influences=False,
        export_animations=False,
        export_materials="EXPORT",
        export_yup=True,
    )
    print(f"EXPORTED RIGGED GLB: {out_glb} ({out_glb.stat().st_size / 1048576:.2f} MB)")


if __name__ == "__main__":
    main()
