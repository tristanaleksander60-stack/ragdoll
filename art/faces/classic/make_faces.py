# ANATOMY_PLAN A3: our own faces in the classic flat Roblox style (black oval eyes, thick simple mouth).
# 256x256, transparent, flat black, drawn at 4x and scaled down for smooth edges.
import math, os
from PIL import Image, ImageDraw
S = 4; N = 256 * S; K = (0, 0, 0, 255); OUT = os.path.dirname(os.path.abspath(__file__))
def P(x, y): return (x * S, y * S)
def canvas(): im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); return im, ImageDraw.Draw(im)
# (00e: bolder for phones: eyes 16x27, every stroke 1.5x)
def eye(d, cx, cy, w=16, h=27): d.ellipse([P(cx - w, cy - h), P(cx + w, cy + h)], fill=K)
def eyes(d, **k): eye(d, 98, 108, **k); eye(d, 158, 108, **k)
def arc(d, cx, cy, rx, ry, a0, a1, w=14):
    pts = [P(cx + rx * math.cos(math.radians(a)), cy + ry * math.sin(math.radians(a))) for a in range(a0, a1 + 1, 3)]
    d.line(pts, fill=K, width=w * S, joint="curve")
    for p in (pts[0], pts[-1]): d.ellipse([p[0] - w * S / 2, p[1] - w * S / 2, p[0] + w * S / 2, p[1] + w * S / 2], fill=K)
def line(d, a, b, w=14):
    d.line([P(*a), P(*b)], fill=K, width=w * S)
    for p in (a, b): d.ellipse([P(p[0] - w / 2, p[1] - w / 2), P(p[0] + w / 2, p[1] + w / 2)], fill=K)
def wavy(d, x0, x1, y, amp=7, w=12):
    pts = [P(x, y + amp * math.sin((x - x0) / (x1 - x0) * 3 * math.pi)) for x in range(x0, x1 + 1, 2)]
    d.line(pts, fill=K, width=w * S, joint="curve")
# (score round 4: the faces read as tiny dots at phone distance: the drawing is cropped to its middle and scaled up 1.33x)
def save(im, name): im.crop((32 * S, 32 * S, 224 * S, 224 * S)).resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))
# Smirk (default)
im, d = canvas(); eyes(d); arc(d, 136, 140, 34, 18, 10, 100); save(im, "smirk")
# Smile
im, d = canvas(); eyes(d); arc(d, 128, 138, 40, 24, 20, 160); save(im, "smile")
# Worried: eyes, brows slanting up in the middle, small wavy mouth
im, d = canvas(); eyes(d); line(d, (84, 78), (110, 70), 7); line(d, (146, 70), (172, 78), 7); wavy(d, 108, 148, 168); save(im, "worried")
# Scared: tall eyes, raised brows, round open mouth
im, d = canvas(); eyes(d, w=14, h=26); line(d, (82, 70), (112, 62), 7); line(d, (144, 62), (174, 70), 7); d.ellipse([P(116, 152), P(140, 184)], fill=K); save(im, "scared")
# Angry: brows down to the middle, flat frown
im, d = canvas(); eyes(d, h=18); line(d, (80, 78), (112, 92), 9); line(d, (144, 92), (176, 78), 9); arc(d, 128, 182, 30, 14, 200, 340); save(im, "angry")
# Hurt: one eye shut, wavy mouth
im, d = canvas(); eye(d, 98, 108); line(d, (144, 108), (172, 108), 9); wavy(d, 104, 152, 166); save(im, "hurt")
# KO: X eyes, wavy mouth
im, d = canvas()
for cx in (98, 158): line(d, (cx - 14, 94), (cx + 14, 122), 8); line(d, (cx - 14, 122), (cx + 14, 94), 8)
wavy(d, 104, 152, 166); save(im, "ko")
# Dizzy: spiral eyes, small open mouth
im, d = canvas()
for cx in (98, 158):
    pts = [P(cx + (a / 720) * 18 * math.cos(math.radians(a)), 108 + (a / 720) * 18 * math.sin(math.radians(a))) for a in range(0, 721, 8)]
    d.line(pts, fill=K, width=6 * S, joint="curve")
d.ellipse([P(118, 154), P(138, 174)], fill=K); save(im, "dizzy")
