"""Build a creature Golden Master from an anatomy spec (JSON) in Blender 5.x.

Structure is deterministic: one spine chain = one tail, mirrored parts = exact pairs,
every count and size comes from the spec. Nothing is guessed by an AI.

Headless:
  blender -b --factory-startup -P build_from_spec.py -- --spec creature.spec.json --out OUT_DIR [--rig] [--bake 1024]
Live (MCP execute_blender_code):
  import sys; sys.argv = ["x", "--", "--spec", r"...", "--out", r"..."]; exec(open(r".../build_from_spec.py").read())

Writes OUT_DIR/<name>.blend, OUT_DIR/<name>.glb and, with --bake, <name>_color.png / <name>_emissive.png.
Then run anatomy_qa.py on the .blend.
"""
import argparse, json, math, os, random, sys

import bmesh, bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

MIRROR = Matrix.Scale(-1, 4, (1, 0, 0))


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--spec", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--rig", action="store_true", help="armature from the chains + weights")
    p.add_argument("--bake", type=int, default=0, help="bake a single ColorMap of this size (Roblox needs one texture)")
    p.add_argument("--voxel", type=float, default=0.14, help="body remesh voxel size in studs")
    return p.parse_args(argv)


# ---------------------------------------------------------------- helpers
def link(obj, role):
    bpy.context.scene.collection.objects.link(obj)
    obj["role"] = role
    return obj


def obj_from_bm(name, bm, role, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for f in me.polygons:
        f.use_smooth = smooth
    return link(bpy.data.objects.new(name, me), role)


def mirrored(obj):
    """Exact mirror copy across X=0 (mesh data, normals fixed). Never let an AI do this."""
    me = obj.data.copy()
    me.transform(obj.matrix_world)
    me.transform(MIRROR)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(obj.name + "_L", me)
    obj.name += "_R"
    return link(o, obj["role"])


def basis(direction):
    z = Vector(direction).normalized()
    return z.to_track_quat("Z", "Y").to_matrix().to_4x4()


def cone_bm(length, radius, sides, mid=None, sink=0.0):
    """Faceted spike (mid=None) or crystal (prism up to `mid`, then a point)."""
    bm = bmesh.new()
    def ring(z, r):
        return [bm.verts.new((r * math.cos(a), r * math.sin(a), z))
                for a in (2 * math.pi * i / sides + 0.3 for i in range(sides))]
    base = ring(-sink, radius)
    rings = [base]
    if mid:
        rings.append(ring(mid * length, radius * 1.05))
    tip = bm.verts.new((0, 0, length))
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
    top = rings[-1]
    for i in range(sides):
        bm.faces.new((top[i], top[(i + 1) % sides], tip))
    bm.faces.new(list(reversed(base)))
    return bm



# ---------------------------------------------------------------- body
def chain_vertices(spec):
    """Expand chains (mirror -> +X and -X copies). Returns verts [(co, r)], edges, bone list."""
    verts, edges, bones, index = [], [], [], {}
    for cname, ch in spec["chains"].items():
        sides = [("", 1)] if not ch.get("mirror") else [("_R", 1), ("_L", -1)]
        for suffix, sx in sides:
            ids = []
            for x, y, z, r in ch["points"]:
                ids.append(len(verts))
                verts.append(((x * sx, y, z), r))
            index[cname + suffix] = ids
            edges += list(zip(ids, ids[1:]))
            if ch.get("parent"):
                edges.append((index[ch["parent"]][ch["parent_index"]], ids[0]))
            for i, (a, b) in enumerate(zip(ids, ids[1:])):
                parent = (f"{cname}{suffix}_{i - 1}" if i else
                          (f"{ch['parent']}_{max(ch['parent_index'] - 1, 0)}" if ch.get("parent") else None))
                bones.append((f"{cname}{suffix}_{i}", verts[a][0], verts[b][0], parent))
    return verts, edges, bones


def add_shape(bm, matrix, kind="sphere", r2=1.0):
    """Append a unit sphere or a tapered capsule body (cone r=1 -> r2 along +Z, depth 1) to bm."""
    tmp = bmesh.new()
    if kind == "sphere":
        bmesh.ops.create_uvsphere(tmp, u_segments=24, v_segments=16, radius=1)
    else:
        bmesh.ops.create_cone(tmp, cap_ends=True, segments=24, radius1=1, radius2=r2, depth=1,
                              matrix=Matrix.Translation((0, 0, 0.5)))
    bmesh.ops.transform(tmp, matrix=matrix, verts=tmp.verts)
    me_t = bpy.data.meshes.new("t"); tmp.to_mesh(me_t); tmp.free()
    bm.from_mesh(me_t); bpy.data.meshes.remove(me_t)


def build_body(spec, voxel):
    """Chains -> spheres at joints + tapered cones per segment; masses -> ellipsoids.
    All overlapping volumes are fused by one voxel remesh. (No Skin modifier: it drops
    branches non-deterministically - it lost a hind leg in testing.)"""
    verts, edges, bones = chain_vertices(spec)
    bm = bmesh.new()
    for co, r in verts:
        add_shape(bm, Matrix.Translation(co) @ Matrix.Scale(r, 4))
    for a, b in edges:
        (ca, ra), (cb, rb) = verts[a], verts[b]
        d = Vector(cb) - Vector(ca)
        add_shape(bm, Matrix.Translation(ca) @ basis(d) @ Matrix.Diagonal((ra, ra, d.length, 1)), "cone", rb / ra)
    for m in spec.get("masses", []):
        for sx in ((1, -1) if m.get("mirror") else (1,)):
            x, y, z = m["at"]
            add_shape(bm, Matrix.Translation((x * sx, y, z)) @ Matrix.Rotation(math.radians(m.get("tilt", 0)), 4, "X")
                      @ Matrix.Diagonal((*m["radii"], 1)))
    me = bpy.data.meshes.new("Body"); bm.to_mesh(me); bm.free()
    obj = link(bpy.data.objects.new("Body", me), "body")
    rem = obj.modifiers.new("Remesh", "REMESH"); rem.mode = "VOXEL"; rem.voxel_size = voxel
    sm = obj.modifiers.new("Smooth", "CORRECTIVE_SMOOTH"); sm.iterations = 6; sm.use_only_smooth = True
    apply_all(obj)
    symmetrize(obj)
    return obj, bones


def symmetrize(obj):
    """Copy +X onto -X exactly. Run after anything non-symmetric (remesh grid, decimate)."""
    bm = bmesh.new(); bm.from_mesh(obj.data)
    bmesh.ops.symmetrize(bm, input=bm.verts[:] + bm.edges[:] + bm.faces[:], direction="-X", dist=1e-4)
    bm.to_mesh(obj.data); bm.free()
    for f in obj.data.polygons:
        f.use_smooth = True


def apply_all(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.clear()
    obj.data = new
    bpy.data.meshes.remove(old)


# ---------------------------------------------------------------- parts
def build_parts(spec, body):
    dg = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(body, dg)
    made = []
    for pi, part in enumerate(spec["parts"]):
        role, kind = part["role"], part["type"]
        objs = []
        if kind == "tube":
            objs.append(tube(f"{role}{pi}", part["points"], role))
        elif kind in ("spike", "crystal", "sphere"):
            for i, at in enumerate(part["at"]):
                d = part["dir"][i] if isinstance(part.get("dir", [0, 0, 1])[0], list) else part.get("dir", [0, 0, 1])
                L = part["length"][i] if isinstance(part.get("length"), list) else part.get("length", 1)
                r = part["radius"][i] if isinstance(part.get("radius"), list) else part.get("radius", 0.3)
                if kind == "sphere":
                    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=r)
                    o = obj_from_bm(f"{role}{pi}_{i}", bm, role, smooth=True)
                    o.matrix_world = Matrix.Translation(at)
                else:
                    bm = cone_bm(L, r, part.get("sides", 6), mid=0.62 if kind == "crystal" else None, sink=0.35 * L)
                    o = obj_from_bm(f"{role}{pi}_{i}", bm, role)
                    o.matrix_world = Matrix.Translation(at) @ basis(d)
                objs.append(o)
        elif kind == "scatter_plates":
            objs += scatter_plates(f"{role}{pi}", part, tree, role)
        else:
            raise ValueError(f"unknown part type {kind}")
        for o in objs:
            if part.get("mirror") and not o.get("centered"):
                made.append(mirrored(o))
        made += objs
    return made


def tube(name, points, role):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"; cu.bevel_depth = 1.0; cu.bevel_resolution = 3
    cu.use_fill_caps = True; cu.resolution_u = 8
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(points) - 1)
    for bp, (x, y, z, r) in zip(sp.bezier_points, points):
        bp.co = (x, y, z); bp.radius = r
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    tmp = bpy.data.objects.new(name + "_crv", cu)
    bpy.context.scene.collection.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp); bpy.data.curves.remove(cu)
    bm = bmesh.new(); bm.from_mesh(me)  # weld caps to the tube: one island per horn
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); bm.to_mesh(me); bm.free()
    for f in me.polygons:
        f.use_smooth = True
    return link(bpy.data.objects.new(name, me), role)


def scatter_plates(name, part, tree, role):
    rng = random.Random(part.get("seed", 1))
    smin, smax = part["size"]
    t = part["thickness"]
    out, placed = [], []
    tries = 0
    while len(out) < part["count"] and tries < part["count"] * 40:
        tries += 1
        x = rng.uniform(*part["x"]); y = rng.uniform(*part["y"])
        s = rng.uniform(smin, smax)
        centered = x < s * 0.45
        if centered:
            x = 0.0
        hit = tree.ray_cast(Vector((x, y, 60)), Vector((0, 0, -1)))
        if hit[0] is None:
            continue
        co, n = hit[0], hit[1]
        if n.z < 0.15 or co.z < part.get("z_min", -1e9) or any((co - p).length < s * part.get("spacing", 0.7) for p in placed):
            continue
        placed.append(co)
        sides = rng.choice((5, 6))
        bm = bmesh.new()
        ring_b, ring_t = [], []
        for k in range(sides):
            a = 2 * math.pi * k / sides + rng.uniform(-0.25, 0.25)
            rr = s * 0.5 * rng.uniform(0.8, 1.1)
            ring_b.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a) * 1.25, -t * 0.6)))
            ring_t.append(bm.verts.new((rr * 0.7 * math.cos(a), rr * 0.7 * math.sin(a) * 1.25, t * 0.5)))
        apex = bm.verts.new((0, s * 0.12, t * 0.75))
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((ring_b[k], ring_b[j], ring_t[j], ring_t[k]))
            bm.faces.new((ring_t[k], ring_t[j], apex))
        bm.faces.new(list(reversed(ring_b)))
        o = obj_from_bm(f"{name}_{len(out)}", bm, role)
        # local +Y points toward the tail so plates overlap like scales
        z = n.normalized(); yv = (Vector((0, 1, 0)) - z * z.y).normalized(); xv = yv.cross(z)
        m = Matrix((xv, yv, z)).transposed().to_4x4()
        o.matrix_world = Matrix.Translation(co) @ m
        o["centered"] = centered
        out.append(o)
    return out


# ---------------------------------------------------------------- budget, materials, rig, bake, export
def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def fit_budget(body, parts, budget):
    used = sum(tris(o) for o in parts)
    room = budget - used
    if room < 2000:
        raise SystemExit(f"parts alone use {used} tris of {budget}: lower plate count or sides")
    if tris(body) > room:
        d = body.modifiers.new("Dec", "DECIMATE"); d.ratio = room / tris(body) * 0.97
        d.use_symmetry = True; d.symmetry_axis = "X"
        apply_all(body)
        symmetrize(body)


def gouache_material(role, rgb, emissive):
    m = bpy.data.materials.new(role)
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.35 if emissive else 0.8
    if emissive:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = 1.5
    m["rgb"] = list(rgb); m["emissive"] = emissive
    return m


def assign_materials(spec, objs):
    mats = {r: gouache_material(r, c, r in spec.get("emissive", [])) for r, c in spec["palette"].items()}
    for o in objs:
        o.data.materials.clear()
        o.data.materials.append(mats[o["role"]])


def build_rig(bones, body, parts):
    arm_data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    root = arm_data.edit_bones.new("Root"); root.head = (0, 0, 0); root.tail = (0, 0, 1); root.use_deform = False
    for name, h, t, parent in bones:
        b = arm_data.edit_bones.new(name); b.head = h; b.tail = t
        b.parent = arm_data.edit_bones.get(parent) if parent else root
    bpy.ops.object.mode_set(mode="OBJECT")
    # body: automatic (heat) weights
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    # rigid parts: 100% to the nearest bone segment, so they never bend
    segs = [(n, Vector(h), Vector(t)) for n, h, t, _ in bones]
    for o in parts:
        c = o.matrix_world.translation
        def dist(s):
            _, h, t = s; d = t - h
            k = max(0.0, min(1.0, (c - h).dot(d) / d.length_squared))
            return (h + d * k - c).length
        name = min(segs, key=dist)[0]
        vg = o.vertex_groups.new(name=name)
        vg.add(range(len(o.data.vertices)), 1.0, "REPLACE")
    return arm


def join(objs, name):
    for o in objs:  # bake transforms so the join is exact
        o.data.transform(o.matrix_world); o.matrix_world = Matrix.Identity(4)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = name; objs[0].data.name = name
    return objs[0]


def bake(mesh, out, size, name):
    """Gouache bake: base colour, warm top / cool underside, AO in the creases -> one ColorMap."""
    sc = bpy.context.scene
    try:
        sc.render.engine = "CYCLES"
    except TypeError as e:
        raise SystemExit(f"Cycles needed for bake: {e}")
    sc.cycles.samples = 32; sc.cycles.device = "CPU"
    bpy.ops.object.select_all(action="DESELECT"); mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    imgs = {}
    for kind in ("color", "emissive"):
        img = bpy.data.images.new(f"{name}_{kind}", size, size)
        imgs[kind] = img
        for m in mesh.data.materials:
            nt = m.node_tree; L = nt.links
            for n in [n for n in nt.nodes if n.get("bake")]:
                nt.nodes.remove(n)
            out_node = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
            emit = nt.nodes.new("ShaderNodeEmission"); emit["bake"] = 1
            if kind == "color":
                rgb = Vector(m["rgb"])
                geo = nt.nodes.new("ShaderNodeNewGeometry"); geo["bake"] = 1
                sep = nt.nodes.new("ShaderNodeSeparateXYZ"); sep["bake"] = 1
                ramp = nt.nodes.new("ShaderNodeValToRGB"); ramp["bake"] = 1
                ramp.color_ramp.elements[0].color = (*(rgb * 0.62) * Vector((0.95, 0.95, 1.25)), 1)  # cool shadow
                ramp.color_ramp.elements[1].color = (*(rgb * 1.08) * Vector((1.08, 1.0, 0.88)), 1)   # warm light
                ramp.color_ramp.elements[0].position = 0.2
                mr = nt.nodes.new("ShaderNodeMapRange"); mr["bake"] = 1
                mr.inputs["From Min"].default_value = -1
                ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao["bake"] = 1
                ao.inputs["Distance"].default_value = 1.2
                aor = nt.nodes.new("ShaderNodeMapRange"); aor["bake"] = 1
                aor.inputs["To Min"].default_value = 0.55 if not m["emissive"] else 0.9
                mix = nt.nodes.new("ShaderNodeMix"); mix["bake"] = 1
                mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"
                mix.inputs["Factor"].default_value = 1.0
                L.new(geo.outputs["Normal"], sep.inputs[0])
                L.new(sep.outputs["Z"], mr.inputs["Value"])
                L.new(mr.outputs["Result"], ramp.inputs["Fac"])
                L.new(ao.outputs["AO"], aor.inputs["Value"])
                L.new(ramp.outputs["Color"], mix.inputs[6])
                L.new(aor.outputs["Result"], mix.inputs[7])
                L.new(mix.outputs[2], emit.inputs["Color"])
            else:
                emit.inputs["Color"].default_value = (1, 1, 1, 1) if m["emissive"] else (0, 0, 0, 1)
            L.new(emit.outputs[0], out_node.inputs["Surface"])
            tex = nt.nodes.new("ShaderNodeTexImage"); tex["bake"] = 1
            tex.image = img; nt.nodes.active = tex
        bpy.ops.object.bake(type="EMIT", margin=8)
        img.filepath_raw = os.path.join(out, f"{name}_{kind}.png"); img.file_format = "PNG"; img.save()
    # final single material for export: baked colour, emissive mask drives emission
    final = bpy.data.materials.new(f"{name}_Mat")
    nt = final.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = imgs["color"]
    te = nt.nodes.new("ShaderNodeTexImage"); te.image = imgs["emissive"]
    te.image.colorspace_settings.name = "Non-Color"
    nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tc.outputs["Color"], bsdf.inputs["Emission Color"])
    nt.links.new(te.outputs["Color"], bsdf.inputs["Emission Strength"])
    bsdf.inputs["Roughness"].default_value = 0.8
    mesh.data.materials.clear(); mesh.data.materials.append(final)


def main():
    a = args()
    spec = json.load(open(a.spec, encoding="utf-8"))
    os.makedirs(a.out, exist_ok=True)
    name = spec["name"]
    bpy.ops.wm.read_factory_settings(use_empty=True)

    body, bones = build_body(spec, a.voxel)
    parts = build_parts(spec, body)
    fit_budget(body, parts, spec.get("tri_budget", 19000))
    assign_materials(spec, [body] + parts)

    counts = {}
    for o in parts:
        counts[o["role"]] = counts.get(o["role"], 0) + 1
    bad = {r: (counts.get(r, 0), n) for r, n in spec.get("expect", {}).items() if counts.get(r, 0) != n}
    if bad:
        raise SystemExit(f"COUNT MISMATCH built vs expect: {bad}")

    arm = build_rig(bones, body, parts) if a.rig else None
    mesh = join([body] + parts, name)
    if arm:
        for m in [m for m in mesh.modifiers if m.type == "ARMATURE"][1:]:
            mesh.modifiers.remove(m)
        if not any(m.type == "ARMATURE" for m in mesh.modifiers):
            mesh.modifiers.new("Armature", "ARMATURE").object = arm
        mesh.parent = arm
    mesh["role_counts"] = json.dumps(counts)
    mesh["spec"] = os.path.abspath(a.spec)
    blend = os.path.join(a.out, f"{name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)  # per-role materials kept here for QA

    if a.bake:
        bake(mesh, a.out, a.bake, name)
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    if arm:
        arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(a.out, f"{name}.glb"), export_format="GLB",
                              use_selection=True, export_apply=False)
    if a.bake:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(a.out, f"{name}_baked.blend"))
    print(json.dumps({"ok": True, "blend": blend, "tris": tris(mesh), "counts": counts,
                      "bones": len(bones) if arm else 0}))


if __name__ == "__main__":
    main()
