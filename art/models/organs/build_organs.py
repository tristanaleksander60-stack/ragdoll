"""Cartoon organ meshes for the Ragdoll Havoc X-ray view.
blender -b --factory-startup --python build_organs.py
Metaball blobs -> mesh -> voxel remesh -> smooth -> QuadriFlow -> (symmetric: bisect + mirror) -> exact size.
Blender: front = -Y, up = +Z, character's left = +X."""
import sys, os, json, math
sys.path.append(r"C:\Users\tristan\LihFolk-Vault-V2\skills\roblox-blender-modeling\scripts")
import bpy, bmesh
from mathutils import Vector
import lihfolk_bpy as lf

OUT = r"C:\Users\tristan\Documents\RagdollLab\art\models\organs"
REV = os.path.join(OUT, "review")
lf.setup_scene()
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)


def blobs(name, elems, res=0.006, thresh=0.6):
    mb = bpy.data.metaballs.new(name + "_mb")
    mb.resolution = res; mb.render_resolution = res; mb.threshold = thresh
    for e in elems:
        el = mb.elements.new()
        el.type = e.get("type", "BALL")
        el.co = e["co"]; el.radius = e["r"]; el.stiffness = e.get("s", 2.0)
        if "size" in e:
            el.size_x, el.size_y, el.size_z = e["size"]
        if e.get("neg"):
            el.use_negative = True
    mo = bpy.data.objects.new(name + "_mbo", mb)
    bpy.context.scene.collection.objects.link(mo)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(mo.evaluated_get(dg))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.data.objects.remove(mo, do_unlink=True)
    return ob


def act(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob


def mod(ob, kind, **kw):
    m = ob.modifiers.new(kind, kind)
    for k, v in kw.items():
        setattr(m, k, v)
    act(ob); bpy.ops.object.modifier_apply(modifier=m.name)


def fit(ob, dims):
    """Scale to exact dims (x, y=depth, z=height) and centre on the origin."""
    bpy.context.view_layer.update()
    d = ob.dimensions
    ob.scale = (dims[0] / d.x, dims[1] / d.y, dims[2] / d.z)
    act(ob); bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    lf.set_origin(ob, "center")


def retopo(ob, faces):
    mod(ob, "REMESH", mode="VOXEL", voxel_size=0.012)
    mod(ob, "SMOOTH", factor=0.5, iterations=12)
    act(ob)
    try:
        bpy.ops.object.quadriflow_remesh(target_faces=faces, use_mesh_symmetry=False, use_preserve_sharp=False,
                                         use_preserve_boundary=False, smooth_normals=False, seed=3)
    except Exception as ex:
        print("quadriflow failed", ex)
        mod(ob, "DECIMATE", ratio=0.05)
    mod(ob, "SMOOTH", factor=0.5, iterations=6)


def mirror_half(ob):
    """Keep +X half, mirror it: exact X symmetry."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0),
                           plane_no=(1, 0, 0), clear_inner=True)
    for v in bm.verts:
        if abs(v.co.x) < 1e-4:
            v.co.x = 0
    bm.to_mesh(ob.data); bm.free()
    m = ob.modifiers.new("M", "MIRROR"); m.use_axis[0] = True; m.use_clip = True; m.use_mirror_merge = True
    m.merge_threshold = 1e-3
    act(ob); bpy.ops.object.modifier_apply(modifier=m.name)


def tidy(ob):
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.to_mesh(ob.data); bm.free()
    lf.cleanup(ob)


def material(ob):
    mat = bpy.data.materials.get("Organ") or bpy.data.materials.new("Organ")
    mat.diffuse_color = (0.85, 0.35, 0.45, 1)
    ob.data.materials.clear(); ob.data.materials.append(mat)


# ---------------------------------------------------------------- shapes (raw, then fit() to size)

def heart():
    E = []
    # two plump lobes
    for sx in (1, -1):
        E.append({"co": (sx * 0.16, 0, 0.10), "r": 0.24})
        E.append({"co": (sx * 0.10, 0, -0.04), "r": 0.20})
        E.append({"co": (sx * 0.05, 0, -0.16), "r": 0.14})
    E.append({"co": (0, 0, -0.27), "r": 0.11, "s": 2.5})   # soft rounded tip
    E.append({"co": (0, 0, 0.25), "r": 0.15, "s": 2.0, "neg": True})  # notch between lobes
    return E


def lung():
    """Left lung (+X side of body); medial (inner) side faces -X and is gently concave."""
    return [
        {"co": (-0.01, 0, 0.24), "r": 0.21},
        {"co": (0.01, 0, 0.06), "r": 0.26},
        {"co": (0.03, 0, -0.14), "r": 0.28},
        {"co": (0.02, 0, -0.28), "r": 0.24},
        {"co": (-0.25, 0, -0.08), "r": 0.17, "s": 2.0, "neg": True},  # medial scoop -> bean
    ]


def stomach():
    """J/bean: big rounded fundus top-left (+X, body's left), curving down and to the right into a narrow end."""
    pts = [((0.17, 0.0, 0.12), 0.22), ((0.12, 0.0, -0.02), 0.24), ((0.02, 0.0, -0.11), 0.22),
           ((-0.10, 0.0, -0.12), 0.19), ((-0.20, 0.0, -0.06), 0.15), ((-0.25, 0.0, 0.03), 0.12)]
    E = [{"co": c, "r": r} for c, r in pts]
    E.append({"co": (-0.05, 0, 0.14), "r": 0.17, "s": 2.0, "neg": True})  # inner curve of the J
    return E


def build(name, elems, dims, faces, symmetric):
    ob = blobs(name, elems)
    fit(ob, dims)  # pre-fit so the voxel size is relative to the final size
    retopo(ob, faces)
    if symmetric:
        mirror_half(ob)
        mod(ob, "SMOOTH", factor=0.5, iterations=4)
    tidy(ob)
    fit(ob, dims)
    material(ob)
    lf.finish(ob, style="smooth", smooth_angle=180)
    return ob


def gate_render_export(ob, sym):
    passed, fails, rep = lf.gate(ob, "small", symmetric=sym)
    imgs = lf.render_review(ob, REV)
    glb = lf.export_glb(ob, os.path.join(OUT, ob.name + ".glb"))
    return {"name": ob.name, "passed": passed, "fails": fails, "tris": rep["tris"], "dims": rep["dimensions"],
            "sym": rep.get("symmetry_error"), "budget": rep["budget_note"], "glb": glb, "imgs": imgs}


results = []
h = build("Heart", heart(), (0.55, 0.35, 0.5), 600, True)
results.append(gate_render_export(h, "X"))
h.location.x = 3

ll = build("LungLeft", lung(), (0.45, 0.35, 0.8), 650, False)
# right lung = exact mirror of the left
lr = bpy.data.objects.new("LungRight", ll.data.copy())
bpy.context.scene.collection.objects.link(lr)
bm = bmesh.new(); bm.from_mesh(lr.data)
for v in bm.verts:
    v.co.x = -v.co.x
bmesh.ops.reverse_faces(bm, faces=bm.faces)
bm.to_mesh(lr.data); bm.free(); lr.data.update()
results.append(gate_render_export(ll, None)); ll.location.x = 5
results.append(gate_render_export(lr, None)); lr.location.x = 7

st = build("Stomach", stomach(), (0.6, 0.35, 0.45), 450, False)
results.append(gate_render_export(st, None))
st.location.x = 9

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "organs.blend"))
with open(os.path.join(OUT, "review", "results.json"), "w") as f:
    json.dump(results, f, indent=1, default=str)
print("RESULTS", json.dumps(results, indent=1, default=str))
