"""Cash pile product icons, bigger per tier. Isometric bill bundles + coins, drawn at 4x and scaled down."""
import sys, math, random
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
S = 4                 # supersample
W = 512 * S

# isometric unit vectors (screen space)
def iso(x, y, z, ox, oy, u):
    # x to the right-down, y to the left-down, z up
    sx = ox + (x - y) * u * 0.866
    sy = oy + (x + y) * u * 0.5 - z * u
    return (sx, sy)

GREEN_TOP = (128, 214, 110)
GREEN_FRONT = (70, 160, 70)
GREEN_SIDE = (52, 128, 56)
EDGE = (24, 60, 30)
BAND = (250, 214, 74)
BAND_D = (200, 160, 40)
PAPER = (230, 248, 214)

def bundle(d, x, y, z, ox, oy, u):
    L, Wd, H = 2.0, 1.0, 0.42   # bill bundle size (length along x, width along y, height)
    p = lambda a, b, c: iso(x + a, y + b, z + c, ox, oy, u)
    top = [p(0, 0, H), p(L, 0, H), p(L, Wd, H), p(0, Wd, H)]
    front = [p(0, Wd, 0), p(L, Wd, 0), p(L, Wd, H), p(0, Wd, H)]
    side = [p(L, 0, 0), p(L, Wd, 0), p(L, Wd, H), p(L, 0, H)]
    lw = max(2, int(u * 0.05))
    d.polygon(front, fill=GREEN_FRONT, outline=EDGE, width=lw)
    d.polygon(side, fill=GREEN_SIDE, outline=EDGE, width=lw)
    d.polygon(top, fill=GREEN_TOP, outline=EDGE, width=lw)
    # paper edge lines on the front and side (the stacked bills)
    for k in (0.33, 0.66):
        d.line([p(0, Wd, H * k), p(L, Wd, H * k)], fill=PAPER, width=max(1, lw // 2))
        d.line([p(L, 0, H * k), p(L, Wd, H * k)], fill=PAPER, width=max(1, lw // 2))
    # inner border on top
    m = 0.12
    d.polygon([p(m, m, H), p(L - m, m, H), p(L - m, Wd - m, H), p(m, Wd - m, H)], outline=(84, 170, 80), width=lw)
    # the gold band across the middle
    b0, b1 = L * 0.42, L * 0.58
    d.polygon([p(b0, 0, H + 0.01), p(b1, 0, H + 0.01), p(b1, Wd, H + 0.01), p(b0, Wd, H + 0.01)], fill=BAND, outline=EDGE, width=lw)
    d.polygon([p(b0, Wd, 0), p(b1, Wd, 0), p(b1, Wd, H), p(b0, Wd, H)], fill=BAND_D, outline=EDGE, width=lw)
    # the $ circle on the band
    cx, cy = p(L / 2, Wd / 2, H + 0.01)
    r = u * 0.26
    d.ellipse([cx - r, cy - r * 0.6, cx + r, cy + r * 0.6], fill=(255, 236, 140), outline=EDGE, width=lw)
    return top

def coin(d, cx, cy, r):
    lw = max(2, int(r * 0.12))
    d.ellipse([cx - r, cy - r * 0.55 + r * 0.25, cx + r, cy + r * 0.55 + r * 0.25], fill=(196, 140, 20), outline=(90, 60, 10), width=lw)
    d.ellipse([cx - r, cy - r * 0.55, cx + r, cy + r * 0.55], fill=(255, 205, 50), outline=(90, 60, 10), width=lw)
    d.ellipse([cx - r * 0.62, cy - r * 0.34, cx + r * 0.62, cy + r * 0.34], outline=(210, 150, 20), width=lw)


def grid_layout(heights):
    out = []
    for j, row in enumerate(heights):
        for i, h in enumerate(row):
            for z in range(h):
                out.append((i * 2.15, j * 1.15, z * 0.42, i, j))
    return out

def pile(heights, ncoins, u):
    layer = Image.new("RGBA", (W * 2, W * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for (x, y, z, i, j) in sorted(grid_layout(heights), key=lambda t: (t[3] + t[4], t[4], t[2])):
        bundle(d, x, y, z, W, W, u)
    box = layer.getbbox()
    layer = layer.crop(box)
    bw, bh = layer.size
    fit = W * 0.80
    k = min(1.0, fit / bw, fit / bh)
    if k < 1:
        layer = layer.resize((int(bw * k), int(bh * k)), Image.LANCZOS)
        bw, bh = layer.size
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gr = min(max(bw, bh) * 0.62, W * 0.42)
    gd.ellipse([W / 2 - gr, W * 0.5 - gr, W / 2 + gr, W * 0.5 + gr], fill=(255, 220, 90, 130))
    glow = glow.filter(ImageFilter.GaussianBlur(W * 0.05))
    img = Image.alpha_composite(img, glow)
    x0, y0 = int(W / 2 - bw / 2), int(W * 0.48 - bh / 2)
    img.alpha_composite(layer, (x0, y0))
    d = ImageDraw.Draw(img)
    r = u * 0.42 * (k if k < 1 else 1)
    spots = [(x0 + bw * 0.98, y0 + bh * 0.96), (x0 + bw * 0.02, y0 + bh * 0.96), (x0 + bw * 1.06, y0 + bh * 0.78), (x0 - bw * 0.06, y0 + bh * 0.78), (x0 + bw * 0.5, y0 + bh * 1.04)]
    for (cx, cy) in spots[:ncoins]:
        coin(d, cx, cy, r)
    return img.resize((512, 512), Image.LANCZOS)

U = W * 0.13
tiers = {
    "cash0": ([[2]], 1),
    "cash1": ([[3, 2]], 2),
    "cash2": ([[4, 3], [3, 2]], 3),
    "cash3": ([[6, 5, 4], [5, 4, 3], [4, 3, 2]], 5),
}
for name, (h, n) in tiers.items():
    pile(h, n, U).save(f"{OUT}/{name}.png")
    print("wrote", name)
