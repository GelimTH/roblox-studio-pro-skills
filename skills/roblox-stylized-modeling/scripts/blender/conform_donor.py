"""Stage 2: take surface detail (and optionally texture) from an AI-generated "donor" mesh
onto the spec-built Golden Master, WITHOUT taking its anatomy.

The master's body is projected along its own normals onto the donor, but only where the donor
surface is within --limit studs. Anything the donor invented (a second tail, a duplicated horn,
a fused cheek) is too far from the master to be picked up, so it is ignored. Then +X is
mirrored onto -X, so a lopsided AI face cannot survive either.

  blender -b MASTER.blend -P conform_donor.py -- --donor ai_mesh.glb --out OUT_DIR
        [--limit 0.6] [--rotate-z 0] [--bake 1024] [--donor-texture]

Prints coverage = share of body vertices that found donor surface. Below ~0.6 the donor does
not match the master's pose/proportions: regenerate it from master renders (see SKILL.md).
"""
import argparse, json, math, os, sys

import bmesh, bpy, numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_from_spec as B  # noqa: E402  (bake, symmetrize, tris)


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--donor", required=True); p.add_argument("--out", required=True)
    p.add_argument("--limit", type=float, default=0.6, help="max studs the master surface may move")
    p.add_argument("--rotate-z", type=float, default=0.0, help="degrees, if the donor does not face -Y")
    p.add_argument("--bake", type=int, default=1024)
    p.add_argument("--donor-texture", action="store_true", help="bake the donor's colours where it matches")
    return p.parse_args(argv)


def bbox(points):
    a = np.array(points)
    return Vector(a.min(0)), Vector(a.max(0))


def import_donor(path, rot_z):
    before = set(bpy.data.objects)
    ext = os.path.splitext(path)[1].lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.wm.obj_import(filepath=path)
    meshes = [o for o in set(bpy.data.objects) - before if o.type == "MESH"]
    for o in set(bpy.data.objects) - before:
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    for o in meshes:
        o.parent = None
        o.data.transform(o.matrix_world); o.matrix_world = Matrix.Identity(4)
    if len(meshes) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.join()
    donor = meshes[0]; donor.name = "Donor"
    donor.data.transform(Matrix.Rotation(math.radians(rot_z), 4, "Z"))
    return donor


def main():
    a = args()
    os.makedirs(a.out, exist_ok=True)
    master = max((o for o in bpy.context.scene.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons))
    name = master.name
    mats = [m.name.split(".")[0] for m in master.data.materials]
    if "body" not in mats:
        raise SystemExit("run this on the pre-bake master .blend (needs the per-role 'body' material)")
    body_idx = mats.index("body")
    body_v = sorted({v for p in master.data.polygons if p.material_index == body_idx for v in p.vertices})

    donor = import_donor(a.donor, a.rotate_z)
    # align: donor bbox -> master bbox (per axis). AI meshes arrive at arbitrary scale.
    mlo, mhi = bbox([master.matrix_world @ v.co for v in master.data.vertices])
    dlo, dhi = bbox([v.co for v in donor.data.vertices])
    s = [(mhi[i] - mlo[i]) / max(dhi[i] - dlo[i], 1e-6) for i in range(3)]
    donor.data.transform(Matrix.Translation((mlo + mhi) / 2) @ Matrix.Diagonal((*s, 1))
                         @ Matrix.Translation(-(dlo + dhi) / 2))
    print("donor scale per axis", [round(x, 3) for x in s], "(far from equal = different proportions)")

    # shrinkwrap + relax evaluated with the armature off; only vertex positions are taken back,
    # so topology, UV-free layout, materials and skin weights stay exactly the master's
    for m in master.modifiers:
        m.show_viewport = False
    vg = master.vertex_groups.new(name="conform_body")
    vg.add(body_v, 1.0, "REPLACE")
    sw = master.modifiers.new("Conform", "SHRINKWRAP")
    sw.target = donor; sw.wrap_method = "PROJECT"; sw.vertex_group = vg.name
    sw.use_negative_direction = True; sw.use_positive_direction = True
    sw.project_limit = a.limit
    cs = master.modifiers.new("Relax", "CORRECTIVE_SMOOTH")
    cs.vertex_group = vg.name; cs.iterations = 3; cs.factor = 0.4
    dg = bpy.context.evaluated_depsgraph_get()
    ev = master.evaluated_get(dg).data
    n = len(master.data.vertices)
    before = np.empty(n * 3); master.data.vertices.foreach_get("co", before); before = before.reshape(n, 3)
    after = np.empty(n * 3); ev.vertices.foreach_get("co", after); after = after.reshape(n, 3)
    for m in (sw, cs):
        master.modifiers.remove(m)
    master.vertex_groups.remove(vg)
    for m in master.modifiers:
        m.show_viewport = True
    moved = np.linalg.norm(after - before, axis=1)[body_v]
    coverage = float((moved > 1e-4).mean())
    # exact symmetry without touching weights: every -X vertex copies its +X twin's displacement
    kd = KDTree(n)
    for i, c in enumerate(before):
        kd.insert(c, i)
    kd.balance()
    for i in np.nonzero(before[:, 0] < -1e-5)[0]:
        c = before[i]
        _, j, d = kd.find((-c[0], c[1], c[2]))
        if d < 1e-3:
            after[i] = after[j] * (-1, 1, 1)
    master.data.vertices.foreach_set("co", after.ravel())
    master.data.update()

    out_blend = os.path.join(a.out, f"{name}_conformed.blend")
    donor.hide_render = True
    bpy.ops.wm.save_as_mainfile(filepath=out_blend)  # still per-role materials: run anatomy_qa.py on this

    if a.bake:
        if a.donor_texture:
            donor_color = bake_donor(master, donor, a)
        B.bake(master, a.out, a.bake, name)
        if a.donor_texture:
            merge_donor(os.path.join(a.out, f"{name}_color.png"), donor_color)
        bpy.ops.object.select_all(action="DESELECT"); master.select_set(True)
        arm = master.parent
        if arm:
            arm.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(a.out, f"{name}.glb"), export_format="GLB", use_selection=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(a.out, f"{name}_conformed_baked.blend"))
    print(json.dumps({"ok": True, "coverage": round(coverage, 3), "mean_move": round(float(moved.mean()), 3),
                      "blend": out_blend, "tris": B.tris(master)}))


def bake_donor(master, donor, a):
    """Selected-to-active DIFFUSE colour bake from the donor; misses stay black (filled later)."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.samples = 1; sc.cycles.device = "CPU"
    bpy.ops.object.select_all(action="DESELECT"); master.select_set(True)
    bpy.context.view_layer.objects.active = master
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new("donor_color", a.bake, a.bake)
    nodes = []
    for m in master.data.materials:
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img; m.node_tree.nodes.active = t; nodes.append((m, t))
    donor.hide_render = False
    donor.select_set(True); master.select_set(True); bpy.context.view_layer.objects.active = master
    sc.render.bake.use_pass_direct = False; sc.render.bake.use_pass_indirect = False
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = a.limit; sc.render.bake.max_ray_distance = a.limit * 2
    bpy.ops.object.bake(type="DIFFUSE", margin=0)
    sc.render.bake.use_selected_to_active = False
    donor.hide_render = True; donor.select_set(False)
    for m, t in nodes:
        m.node_tree.nodes.remove(t)
    # B.bake re-runs smart_project on the same mesh: same UVs, so this map lines up with its bake
    return np.array(img.pixels[:]).reshape(a.bake, a.bake, 4)


def merge_donor(color_png, donor_px):
    img = bpy.data.images.load(color_png)
    base = np.array(img.pixels[:]).reshape(donor_px.shape)
    hit = donor_px[..., :3].sum(-1) > 0.02
    base[hit, :3] = donor_px[hit, :3]
    img.pixels = base.ravel().tolist(); img.save()
    print(f"donor texture used on {hit.mean():.0%} of the map; the rest keeps the gouache bake")


if __name__ == "__main__":
    main()
