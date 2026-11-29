# RUN item 2 round 2 (BODY_LEADER): the leader's face is small and plain: thin brows, small dark eyes, a short flat
# mouth, about 35-40 % of the head width, low on the head. 256x256, transparent, drawn at 4x, no crop (full canvas).
import math, os
from PIL import Image, ImageDraw
S = 4; N = 256 * S; K = (24, 24, 28, 255); OUT = os.path.dirname(os.path.abspath(__file__))
def P(x, y): return (x * S, y * S)
def canvas(): im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); return im, ImageDraw.Draw(im)
def eye(d, cx, cy, w=6, h=9): d.ellipse([P(cx - w, cy - h), P(cx + w, cy + h)], fill=K)
def eyes(d, **k): eye(d, 112, 124, **k); eye(d, 144, 124, **k)
def line(d, a, b, w=5): d.line([P(*a), P(*b)], fill=K, width=w * S)
def arc(d, cx, cy, rx, ry, a0, a1, w=5):
    pts = [P(cx + rx * math.cos(math.radians(t)), cy + ry * math.sin(math.radians(t))) for t in range(a0, a1 + 1, 4)]
    d.line(pts, fill=K, width=w * S, joint="curve")
def wavy(d, x0, x1, y, amp=3, w=4):
    pts = [P(x, y + amp * math.sin((x - x0) / 5)) for x in range(x0, x1 + 1)]
    d.line(pts, fill=K, width=w * S, joint="curve")
def brows(d, tilt=0): line(d, (102, 108 - tilt), (120, 108 + tilt), 4); line(d, (136, 108 + tilt), (154, 108 - tilt), 4)
def save(im, name): im.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))
im, d = canvas(); eyes(d); brows(d, 2); arc(d, 132, 146, 12, 5, 10, 120); save(im, "smirk")
im, d = canvas(); eyes(d); brows(d); arc(d, 128, 144, 14, 7, 20, 160); save(im, "smile")
im, d = canvas(); eyes(d); brows(d, -3); wavy(d, 118, 138, 152); save(im, "worried")
im, d = canvas(); eyes(d, w=5, h=10); brows(d, -4); d.ellipse([P(123, 146), P(133, 158)], fill=K); save(im, "scared")
im, d = canvas(); eyes(d, h=6); brows(d, 4); line(d, (118, 152), (138, 152), 4); save(im, "angry")
im, d = canvas(); eye(d, 112, 124); line(d, (138, 124), (150, 124), 4); brows(d, -2); wavy(d, 118, 138, 152); save(im, "hurt")
im, d = canvas()
for cx in (112, 144): line(d, (cx - 6, 118), (cx + 6, 130), 4); line(d, (cx - 6, 130), (cx + 6, 118), 4)
wavy(d, 118, 138, 152); save(im, "ko")
im, d = canvas()
for cx in (112, 144):
    pts = [P(cx + (a / 720) * 8 * math.cos(math.radians(a)), 124 + (a / 720) * 8 * math.sin(math.radians(a))) for a in range(0, 721, 8)]
    d.line(pts, fill=K, width=3 * S, joint="curve")
d.ellipse([P(124, 146), P(132, 154)], fill=K); save(im, "dizzy")
# Round 3: the leader's resting face is deadpan: narrow eyes, flat brows, a short straight mouth, dark grey.
K2 = (40, 40, 46, 255)
im, d = canvas()
for cx in (112, 144): d.ellipse([P(cx - 6, 121), P(cx + 6, 128)], fill=K2)
d.line([P(102, 110), P(120, 112)], fill=K2, width=4 * S); d.line([P(136, 112), P(154, 110)], fill=K2, width=4 * S)
d.line([P(120, 148), P(138, 147)], fill=K2, width=4 * S); save(im, "deadpan")
# Round 4: grumpy-deadpan like the leader: near-black, angled frowning brows over the eyes, a flat mouth, mid-head.
K3 = (14, 14, 18, 255)
im, d = canvas()
for cx in (112, 144): d.ellipse([P(cx - 6, 120), P(cx + 6, 129)], fill=K3)
d.line([P(100, 106), P(121, 113)], fill=K3, width=5 * S); d.line([P(135, 113), P(156, 106)], fill=K3, width=5 * S)
d.line([P(119, 147), P(139, 146)], fill=K3, width=5 * S); save(im, "grumpy")
# Round 5: bored-deadpan (both round 4 reviewers: the steep V read angry): level brows with a slight slant, thin lines.
im, d = canvas()
for cx in (112, 144): d.ellipse([P(cx - 5, 121), P(cx + 5, 128)], fill=K3)
d.line([P(101, 110), P(121, 113)], fill=K3, width=4 * S); d.line([P(135, 113), P(155, 110)], fill=K3, width=4 * S)
d.line([P(120, 147), P(137, 147)], fill=K3, width=4 * S); save(im, "bored")
# Round 8: stern-deadpan, between bored (level) and grumpy (steep): brows angled about 15 degrees toward the middle.
im, d = canvas()
for cx in (112, 144): d.ellipse([P(cx - 5, 121), P(cx + 5, 128)], fill=K3)
d.line([P(101, 108), P(121, 113)], fill=K3, width=5 * S); d.line([P(135, 113), P(155, 108)], fill=K3, width=5 * S)
d.line([P(119, 148), P(138, 148)], fill=K3, width=4 * S); save(im, "stern")
