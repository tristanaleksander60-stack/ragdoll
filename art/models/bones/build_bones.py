# Ragdoll Havoc X-ray bones (owner 28 Nov: "every bone a mesh, like cracking chalk").
# Headless: blender -b --factory-startup --python build_bones.py
# Five smooth ivory bones made from metaballs, decimated, smooth shaded, exported as FBX (1 unit = 1 stud).
# Each bone's long axis is Blender +Z (Roblox +Y); the front of the chest and pelvis is Blender -Y.
import bpy, bmesh, math, os, sys, json
from mathutils import Vector, Quaternion

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(r"C:\Users\tristan\LihFolk-Vault-V2\skills\roblox-blender-modeling\scripts")
import lihfolk_bpy as lf

lf.setup_scene()
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)


def quat_to(direction: Vector) -> Quaternion:
    # metaball capsules lie along their local X
    return Vector((1, 0, 0)).rotation_difference(direction.normalized())


def build(name, elems, res=0.035, tris=900):
    mb = bpy.data.metaballs.new(name + "_mb")
    mb.resolution = res
    mb.render_resolution = res
    mb.threshold = 0.6
    for kind, a, b, r in elems:
        if kind == "ball":
            e = mb.elements.new(type="BALL")
            e.co = Vector(a)
            e.radius = r
        else:  # capsule from a to b
            a, b = Vector(a), Vector(b)
            e = mb.elements.new(type="CAPSULE")
            e.co = (a + b) / 2
            e.radius = r
            e.size_x = max((b - a).length / 2, 1e-3)
            e.rotation = quat_to(b - a)
        e.stiffness = 2.0
    mob = bpy.data.objects.new(name + "_mbobj", mb)
    bpy.context.collection.objects.link(mob)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(mob.evaluated_get(dg))
    bpy.data.objects.remove(mob, do_unlink=True)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    lf.cleanup(ob)
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if n > tris:
        d = ob.modifiers.new("dec", "DECIMATE")
        d.ratio = tris / n
        lf._activate(ob)
        bpy.ops.object.modifier_apply(modifier="dec")
    lf.finish(ob, style="smooth", smooth_angle=60)
    lf.set_origin(ob, "center")
    return ob


def capsule(a, b, r):
    return ("cap", a, b, r)


def ball(c, r):
    return ("ball", c, None, r)


out = {}
# 1. LONG BONE (femur / humerus look): 2.0 long, a round head offset at the top, two knuckles at the foot
L = 1.0
long_bone = [
    capsule((0, 0, -0.78), (0, 0, 0.78), 0.11),  # the shaft
    capsule((0, 0, 0.62), (0.1, 0, 0.86), 0.14),  # the neck
    ball((0.16, 0, 0.9), 0.2),  # the head
    ball((-0.08, 0, 0.82), 0.15),  # the other bump at the top
    ball((-0.11, 0.0, -0.86), 0.17),  # knuckle
    ball((0.11, 0.0, -0.86), 0.17),  # knuckle
    capsule((0, 0, -0.75), (0, 0, -0.55), 0.15),  # flare to the knuckles
]
out["XLongBone"] = build("XLongBone", long_bone, res=0.03, tris=700)

# 2. HAND: a wrist block, 4 fingers (a palm bone and 3 joints each) and a thumb, fingers down (-Z)
hand = [ball((0, 0, 0.44), 0.15), ball((-0.13, 0, 0.42), 0.13), ball((0.13, 0, 0.42), 0.13)]
for i, x in enumerate((-0.18, -0.06, 0.06, 0.18)):
    z = 0.42
    seg = [0.3, 0.15, 0.11, 0.08]
    for k, s_ in enumerate(seg):
        r = 0.058 - k * 0.007
        hand.append(capsule((x * (0.6 if k == 0 else 1), 0, z), (x, 0, z - s_), r))
        hand.append(ball((x, 0, z - s_), r + 0.012))
        z -= s_
hand += [capsule((0.16, 0, 0.4), (0.3, -0.05, 0.22), 0.055), ball((0.3, -0.05, 0.22), 0.065), capsule((0.3, -0.05, 0.22), (0.36, -0.07, 0.06), 0.05)]
out["XHand"] = build("XHand", hand, res=0.02, tris=1000)

# 3. FOOT: heel, ankle bones, 5 toe rays forward (-Y), lying flat (length along -Y, Z small)
foot = [ball((0, 0.32, 0.02), 0.13), ball((0, 0.16, 0.06), 0.13), ball((0, 0.02, 0.06), 0.11)]
for i, x in enumerate((-0.16, -0.08, 0.0, 0.08, 0.16)):
    foot.append(capsule((x * 0.6, 0.0, 0.04), (x, -0.34, 0.0), 0.04))
    foot.append(capsule((x, -0.36, 0.0), (x, -0.5, -0.01), 0.032))
    foot.append(ball((x, -0.35, 0.0), 0.045))
out["XFoot"] = build("XFoot", foot, res=0.022, tris=900)

# 4. RIBCAGE: spine at the back (+Y), sternum in front (-Y), 6 ribs a side curving round, collarbones on top
cage = [capsule((0, 0.34, -0.55), (0, 0.34, 0.58), 0.07)]
for k in range(8):
    cage.append(ball((0, 0.37, -0.5 + k * 0.15), 0.085))  # vertebrae bumps
cage.append(capsule((0, -0.36, -0.15), (0, -0.37, 0.42), 0.06))  # sternum
for side in (-1, 1):
    for i in range(6):
        z = 0.38 - i * 0.15
        drop = 0.05
        p1 = (side * 0.06, 0.33, z)
        p2 = (side * 0.36, 0.26, z - drop * 0.3)
        p3 = (side * 0.48, -0.02, z - drop * 0.6)
        p4 = (side * (0.08 if i < 4 else 0.26), -0.33, z - drop - (0.04 if i < 4 else 0.12))
        r = 0.035
        cage += [capsule(p1, p2, r), capsule(p2, p3, r), capsule(p3, p4, r * 0.9)]
    cage.append(capsule((side * 0.06, -0.3, 0.52), (side * 0.46, -0.02, 0.58), 0.04))  # collarbone
out["XRibcage"] = build("XRibcage", cage, res=0.025, tris=1600)

# 5. PELVIS: two flat hip wings (a fan of balls), the sacrum at the back, sockets at the sides, the ring in front
pel = [capsule((0, 0.22, 0.28), (0, 0.24, -0.16), 0.1), ball((0, 0.22, -0.18), 0.08)]  # sacrum + tailbone
for side in (-1, 1):
    # the wing: a chain along the crest, and webs from the crest down to the socket (a flat fan)
    crest = []
    for i in range(6):
        t = i / 5
        crest.append(Vector((side * (0.12 + 0.34 * t), 0.2 - 0.24 * t, 0.16 + 0.16 * math.sin(t * math.pi))))
    sock = Vector((side * 0.34, -0.02, -0.06))
    for i in range(5):
        pel.append(capsule(tuple(crest[i]), tuple(crest[i + 1]), 0.075))
    for i in range(6):
        pel.append(capsule(tuple(crest[i]), tuple(crest[i].lerp(sock, 0.9)), 0.07))
    pel.append(ball((side * 0.34, -0.02, -0.08), 0.12))  # hip socket
    pel.append(capsule((side * 0.34, -0.03, -0.1), (side * 0.12, -0.2, -0.2), 0.075))  # to the front
    pel.append(capsule((side * 0.3, 0.02, -0.14), (side * 0.12, -0.12, -0.26), 0.06))  # the lower ring
pel.append(capsule((-0.12, -0.2, -0.2), (0.12, -0.2, -0.2), 0.075))  # the front join
out["XPelvis"] = build("XPelvis", pel, res=0.025, tris=1000)

stats = {}
os.makedirs(os.path.join(HERE, "review"), exist_ok=True)
for name, ob in out.items():
    dims = ob.dimensions
    t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    stats[name] = {"tris": t, "size_xyz": [round(dims.x, 3), round(dims.y, 3), round(dims.z, 3)]}
    for o2 in bpy.data.objects:
        o2.hide_set(o2 != ob)
        o2.hide_render = o2 != ob
    try:
        lf.render_review(ob, os.path.join(HERE, "review", name), size=384, color=(0.92, 0.88, 0.8, 1))
    except Exception as e:
        stats[name]["render_error"] = str(e)
    for o2 in bpy.data.objects:
        o2.hide_set(False)
        o2.hide_render = False
    bpy.ops.object.select_all(action="DESELECT")
    lf.export_fbx(ob, os.path.join(HERE, name + ".fbx"))
json.dump(stats, open(os.path.join(HERE, "bones_stats.json"), "w"), indent=1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "bones.blend"))
print("BONES_DONE", json.dumps(stats))
