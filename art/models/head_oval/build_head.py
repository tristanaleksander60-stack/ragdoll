import sys, math, json, os
sys.path.append(r"C:/Users/tristan/LihFolk-Vault-V2/skills/roblox-blender-modeling/scripts")
import bpy, bmesh
from mathutils import Vector
import importlib, lihfolk_bpy as lf; importlib.reload(lf)

OUT = r"C:/Users/tristan/Documents/RagdollLab/art/models/head_oval"
P = dict(k=11, n1=3.4, n2_top=2.3, n2_bot=3.0, taper=0.12, taper_y=0.05, front_flat=0.0)
if len(sys.argv) > sys.argv.index("--") + 1 if "--" in sys.argv else False:
    P.update(json.loads(sys.argv[sys.argv.index("--") + 1]))
W, H, D = 1.08, 1.08, 1.0

for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
lf.setup_scene()

def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0))); return t * t * (3 - 2 * t)

bm = bmesh.new()
bmesh.ops.create_cube(bm, size=2.0)
bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=P["k"] - 1, use_grid_fill=True)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
a, b, c = 0.5, 0.5, 0.5
for v in bm.verts:
    # tangent warp on cube for more even spacing
    q = Vector([math.tan(x * math.pi / 4) for x in v.co])
    d = q.normalized()
    n1 = P["n1"]; n2 = P["n2_top"] if d.z > 0 else P["n2_bot"]
    h = (abs(d.x / a) ** n1 + abs(d.y / b) ** n1)
    f = (h ** (n2 / n1) if h > 0 else 0.0) + abs(d.z / c) ** n2
    t = f ** (-1.0 / n2)
    p = d * t
    # jaw taper in lower third (z from 0 down to -0.5)
    s = smooth(P.get("taper_z0", -0.08), -0.5, p.z)
    p.x *= 1 - P["taper"] * s
    p.y *= 1 - P["taper_y"] * s
    v.co = p
me = bpy.data.meshes.new("HeadOval"); bm.to_mesh(me); bm.free()
ob = bpy.data.objects.new("HeadOval", me); bpy.context.scene.collection.objects.link(ob)
# scale to exact size
bpy.context.view_layer.update()
dims = ob.dimensions.copy()
for vv in me.vertices:
    vv.co.x *= W / dims.x; vv.co.y *= D / dims.y; vv.co.z *= H / dims.z
me.update()
mat = bpy.data.materials.new("HeadMat"); mat.diffuse_color = (0.92, 0.92, 0.92, 1)
me.materials.append(mat)
lf.finish(ob, style="smooth", smooth_angle=60)
lf.set_origin(ob, "center")
lf.apply_transforms(ob)
passed, fails, rep = lf.gate(ob, "small", symmetric="X")
bpy.context.view_layer.update()
print("GATE", passed, fails)
print("TRIS", rep["tris"], "DIMS", tuple(round(x, 4) for x in ob.dimensions))
print("REPORT", {k: rep[k] for k in rep if k in ("tris","boundary_edges","non_manifold_edges","symmetry_error","self_intersections","flipped_faces","budget_note")})
# front flat area: fraction of verts in middle third of front whose normal is within 15 deg of -Y
cnt = tot = 0
for vv in me.vertices:
    if vv.co.y < 0 and abs(vv.co.x) < W / 6 and abs(vv.co.z) < H / 6:
        tot += 1; cnt += vv.normal.dot(Vector((0, -1, 0))) > math.cos(math.radians(15))
print("FRONT_FLAT", cnt, "/", tot)
r = lf.render_review(ob, os.path.join(OUT, "review"))
print("RENDERS", r)
side = ob.copy(); side.data = ob.data.copy(); side.name = "HeadOvalSide"
bpy.context.scene.collection.objects.link(side); side.rotation_euler.z = math.radians(90)
bpy.context.view_layer.update(); lf._render_views(side, os.path.join(OUT, "review", "side"))
bpy.data.objects.remove(side, do_unlink=True)
lf.export_glb(ob,os.path.join(OUT, "HeadOval.glb"))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "head_oval.blend"))
