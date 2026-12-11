"""Anatomy QA gate for a creature/asset in Blender 5.x: numbers first, then a 6-view sheet.

  blender -b FILE.blend -P anatomy_qa.py -- --spec creature.spec.json --out OUT_DIR
        [--object NAME] [--ref left=side.png --ref top=master_qa/view_top.png ...]
Also works on an imported AI mesh (.glb/.fbx): --import path.glb (no .blend needed).

Checks (any FAIL = not a Golden Master):
  counts      loose islands per role material == spec "expect"   (catches double tails/horns)
  symmetry    every vertex has a mirror twin across X=0           (catches lopsided faces/horns)
  bbox        world size within 8% of spec "expect_bbox"          (catches size drift)
  tris        <= spec tri_budget and <= 20,000 (Roblox MeshPart)
  silhouette  IoU vs reference masks per view, >= --min-iou     (catches proportions, extra tails)
              refs: ortho concept views on a flat background, or the MASTER's own view_*.png
Writes OUT_DIR/qa.json and OUT_DIR/qa_sheet.png (front, back, left, top, 3/4 front, 3/4 rear).
"""
import argparse, json, math, os, sys

import bmesh, bpy, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

VIEWS = {  # direction from the target to the eye; creature faces -Y
    "front": (0, -1, 0), "back": (0, 1, 0), "left": (-1, 0, 0), "top": (0, 0, 1),
    "34_front": (0.75, -1, 0.45), "34_rear": (-0.75, 1, 0.45),
}


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--spec"); p.add_argument("--out", required=True)
    p.add_argument("--object"); p.add_argument("--import", dest="imp")
    p.add_argument("--ref", action="append", default=[], help="VIEW=image, VIEW in " + ",".join(VIEWS))
    p.add_argument("--min-iou", type=float, default=0.85)
    p.add_argument("--sym-tol", type=float, default=0.012, help="fraction of bbox diagonal")
    return p.parse_args(argv)


def target_object(a):
    if a.imp:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        ext = os.path.splitext(a.imp)[1].lower()
        (bpy.ops.import_scene.gltf(filepath=a.imp) if ext in (".glb", ".gltf")
         else bpy.ops.import_scene.fbx(filepath=a.imp))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if a.object:
        return bpy.data.objects[a.object]
    tagged = [o for o in meshes if "role_counts" in o]  # the spec-built master, not a donor
    return (tagged or [max(meshes, key=lambda o: len(o.data.polygons))])[0]


def world_bm(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new(); bm.from_object(obj, dg); bm.transform(obj.matrix_world)
    return bm


def islands_per_material(bm, obj):
    seen, out = set(), {}
    names = [m.name.split(".")[0] if m else "?" for m in obj.data.materials] or ["?"]
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, mat = [f], names[f.material_index] if f.material_index < len(names) else "?"
        seen.add(f.index)
        while stack:
            g = stack.pop()
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen and h.material_index == f.material_index:
                        seen.add(h.index); stack.append(h)
        out[mat] = out.get(mat, 0) + 1
    return out


def symmetry(bm, tol_frac):
    co = [v.co.copy() for v in bm.verts]
    kd = KDTree(len(co))
    for i, c in enumerate(co):
        kd.insert(c, i)
    kd.balance()
    lo = Vector([min(c[i] for c in co) for i in range(3)]); hi = Vector([max(c[i] for c in co) for i in range(3)])
    diag = (hi - lo).length
    d = np.array([kd.find(Vector((-c.x, c.y, c.z)))[2] for c in co])
    bad = float((d > tol_frac * diag).mean())
    return {"max": round(float(d.max() / diag), 4), "p95": round(float(np.percentile(d, 95) / diag), 4),
            "verts_off": round(bad, 4), "pass": bad < 0.02}, (lo, hi)


def render(obj, out, views):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    textured = any(n.type == "TEX_IMAGE" for m in obj.data.materials if m for n in m.node_tree.nodes)
    sh.light = "FLAT" if textured else "STUDIO"  # baked maps already hold the painted light
    sh.color_type = "TEXTURE" if textured else "MATERIAL"
    sh.show_cavity = not textured; sh.show_object_outline = True
    sc.render.resolution_x = sc.render.resolution_y = 640
    sc.render.film_transparent = False
    sc.world = sc.world or bpy.data.worlds.new("W")
    for m in obj.data.materials:  # workbench shows diffuse_color
        if m and "rgb" in m:
            m.diffuse_color = (*m["rgb"], 1)
    lo, hi = bbox(obj); c = (lo + hi) / 2; r = (hi - lo).length / 2
    cam = bpy.data.objects.new("QACam", bpy.data.cameras.new("QACam"))
    sc.collection.objects.link(cam); sc.camera = cam
    paths = {}
    for name, d in views.items():
        d = Vector(d).normalized()
        ortho = name in ("front", "back", "left", "top")
        cam.data.type = "ORTHO" if ortho else "PERSP"
        cam.data.ortho_scale = r * 2.1
        cam.data.lens = 50
        cam.location = c + d * (r * 3.2)
        cam.rotation_euler = (0, 0, math.pi) if name == "top" else (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(out, f"view_{name}.png")
        bpy.ops.render.render(write_still=True)
        paths[name] = sc.render.filepath
    return paths


def bbox(obj):
    bm = world_bm(obj)
    lo = Vector([min(v.co[i] for v in bm.verts) for i in range(3)])
    hi = Vector([max(v.co[i] for v in bm.verts) for i in range(3)])
    bm.free()
    return lo, hi


def load_rgb(path):
    img = bpy.data.images.load(path)
    a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
    bpy.data.images.remove(img)
    return a


def mask_from(a, bg=None):
    rgb = a[..., :3]
    bg = rgb[:8, :8].reshape(-1, 3).mean(0) if bg is None else bg
    return np.abs(rgb - bg).sum(-1) > 0.12


def crop_resize(m, n=256):
    ys, xs = np.nonzero(m)
    if not len(ys):
        return np.zeros((n, n), bool)
    m = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = m.shape; s = max(h, w)
    pad = np.zeros((s, s), bool); pad[(s - h) // 2:(s - h) // 2 + h, (s - w) // 2:(s - w) // 2 + w] = m
    idx = (np.arange(n) * s / n).astype(int)
    return pad[np.ix_(idx, idx)]


def iou(render_png, ref_png):
    a = crop_resize(mask_from(load_rgb(render_png))); b = crop_resize(mask_from(load_rgb(ref_png)))
    return round(float((a & b).sum() / max((a | b).sum(), 1)), 3)


def sheet(paths, out):
    tiles = [np.flipud(load_rgb(paths[k])) for k in VIEWS]
    rows = [np.concatenate(tiles[i:i + 3], 1) for i in (0, 3)]
    full = np.flipud(np.concatenate(rows, 0))
    h, w = full.shape[:2]
    img = bpy.data.images.new("qa_sheet", w, h)
    img.pixels = full.ravel().tolist()
    img.filepath_raw = os.path.join(out, "qa_sheet.png"); img.file_format = "PNG"; img.save()
    return img.filepath_raw


def main():
    a = args()
    os.makedirs(a.out, exist_ok=True)
    spec = json.load(open(a.spec, encoding="utf-8")) if a.spec else {}
    obj = target_object(a)
    bm = world_bm(obj)
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    report = {"object": obj.name, "tris": tris}
    report["islands"] = islands_per_material(bm, obj)
    report["symmetry"], (lo, hi) = symmetry(bm, a.sym_tol)
    bm.free()
    size = [round(v, 2) for v in (hi - lo)]
    report["bbox"] = {"size": size}
    fails = []
    if spec.get("expect_bbox"):
        err = [abs(s - e) / e for s, e in zip(size, spec["expect_bbox"])]
        report["bbox"].update(expect=spec["expect_bbox"], err=[round(e, 3) for e in err])
        if max(err) > 0.08:
            fails.append("bbox")
    for role, n in spec.get("expect", {}).items():
        got = report["islands"].get(role, 0)
        if got != n:
            fails.append(f"count:{role}={got}!={n}")
    if not report["symmetry"]["pass"]:
        fails.append("symmetry")
    if tris > min(spec.get("tri_budget", 20000), 20000):
        fails.append("tris")
    paths = render(obj, a.out, VIEWS)
    report["silhouette_iou"] = {}
    for view, ref in (r.split("=", 1) for r in a.ref):
        if ref:
            v = iou(paths[view], ref)
            report["silhouette_iou"][view] = v
            if v < a.min_iou:
                fails.append(f"silhouette:{view}={v}")
    report["sheet"] = sheet(paths, a.out)
    report["fails"] = fails
    report["pass"] = not fails
    json.dump(report, open(os.path.join(a.out, "qa.json"), "w"), indent=1)
    print("QA " + json.dumps(report))


main()
