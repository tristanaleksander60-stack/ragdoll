import bpy, os, sys
sys.path.append(r"C:\Users\tristan\LihFolk-Vault-V2\skills\roblox-blender-modeling\scripts")
import lihfolk_bpy as lf
HERE = os.path.dirname(os.path.abspath(__file__))
for name in ["XLongBone","XHand","XFoot","XRibcage","XPelvis"]:
    ob = bpy.data.objects[name]
    for o2 in bpy.data.objects:
        o2.hide_render = o2 != ob
    lf.render_review(ob, os.path.join(HERE, "review", name), size=320)
print("RENDERED")
