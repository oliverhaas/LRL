#!/usr/bin/env python3
"""Makes the tileable ground and leaf textures in assets/textures (numpy, scipy and Pillow).

Ground textures hold a value map in R (0.5 = the plain colour), a second mask in G and height in B; the
normal maps come from the height. Usage: tools/make_textures.py [name ...]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

OUT = Path(__file__).resolve().parent.parent / "assets" / "textures"
N = 1024


def rng(seed):
    return np.random.default_rng(seed)


def fbm(n, cells, octaves, seed, gain=0.5):
    """Tileable noise, 0..1: white noise blurred at doubling frequencies."""
    r, out, amp, total = rng(seed), np.zeros((n, n)), 1.0, 0.0
    for _ in range(octaves):
        c = min(cells, n)
        g = r.random((c, c))
        z = nd.zoom(np.pad(g, 4, mode="wrap"), n / c, order=3, mode="grid-wrap", grid_mode=True)
        o = int(4 * n / c)
        out += amp * z[o:o + n, o:o + n]
        total += amp
        amp *= gain
        cells *= 2
    out /= total
    return (out - out.min()) / (out.max() - out.min())


def cells(n, count, seed):
    """Tileable Voronoi: distance to the nearest point, to the second one, and the nearest one's id."""
    from scipy.spatial import cKDTree
    p = rng(seed).random((count, 2))
    tiled = np.concatenate([p + (i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    y, x = np.mgrid[0:n, 0:n] / n
    d, i = cKDTree(tiled).query(np.stack([x.ravel(), y.ravel()], 1), k=2)
    s = np.sqrt(count)
    return (d[:, 0] * s).reshape(n, n), (d[:, 1] * s).reshape(n, n), (i[:, 0] % count).reshape(n, n)


def normal_map(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    v = np.stack([-dx, dy, np.ones_like(h)], -1)
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    return v * 0.5 + 0.5


def save(name, a):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / f"{name}.png", optimize=True)
    print(name)


def ground(name, value, mask, height, strength):
    save(name, np.stack([value, mask, height], -1))
    save(name + "_n", normal_map(height, strength))


def asphalt():
    """2 m of asphalt: packed stones of many greys in dark binder, some of them pale, fine pores."""
    d1, d2, i = cells(N, 26000, 1)
    grey = rng(2).random(26000)[i]
    stone = np.clip((d2 - d1) * 2.2, 0, 1)
    big = fbm(N, 6, 4, 3)
    value = 0.36 + 0.2 * stone * (0.35 + grey) + 0.10 * (big - 0.5)
    pale = (rng(4).random(26000)[i] > 0.965) * stone
    value += 0.22 * pale
    height = 0.55 * stone + 0.3 * grey * stone + 0.15 * big
    ground("asphalt", value, big, nd.gaussian_filter(height, 0.7, mode="wrap"), 2.0)


def concrete():
    """1 m of fine cast concrete for slabs, kerbs and walls: sand grain, pores, faint clouds."""
    r = rng(11)
    grain = nd.gaussian_filter(r.random((N, N)), 1.0, mode="wrap")
    grain = (grain - grain.mean()) / grain.std()
    cloud = fbm(N, 4, 5, 12)
    d1, _, i = cells(N, 1500, 13)
    size = r.random(1500)[i]
    pore = np.clip(1 - d1 / (0.05 + 0.10 * size), 0, 1) * (size > 0.55)
    value = 0.5 + 0.035 * grain + 0.16 * (cloud - 0.5) - 0.2 * pore
    ground("concrete", value, cloud, np.clip(0.6 + 0.05 * grain - 0.5 * pore, 0, 1), 1.6)


def grass():
    """2.5 m of mown lawn: thousands of blades drawn over each other, light tips, darker roots."""
    s = 2
    n = N * s
    img = Image.new("L", (n, n), 70)
    hue = Image.new("L", (n, n), 110)
    d, dh = ImageDraw.Draw(img), ImageDraw.Draw(hue)
    r = rng(21)
    clump = fbm(256, 12, 3, 22)
    for k in range(52000):
        t = k / 52000
        x, y = r.random(2) * n
        c = clump[int(y / n * 255), int(x / n * 255)]
        a = r.normal(np.pi / 2, 0.9) + (c - 0.5) * 3
        l = r.uniform(12, 34) * s
        shade = int(60 + 120 * t + 50 * (c - 0.5) + r.normal(0, 14))
        tone = int(np.clip(110 + r.normal(0, 40) + 60 * (c - 0.5), 0, 255))
        dx, dy = np.cos(a) * l, -np.sin(a) * l
        w = r.uniform(1.4, 2.8) * s
        nx, ny = -dy / l * w, dx / l * w
        for ox in (0, n, -n):
            for oy in (0, n, -n):
                x0, y0 = x + ox, y + oy
                if -80 < x0 < n + 80 and -80 < y0 < n + 80:
                    poly = [(x0 - nx, y0 - ny), (x0 + nx, y0 + ny), (x0 + dx, y0 + dy)]
                    d.polygon(poly, fill=shade)
                    dh.polygon(poly, fill=tone)
    v = np.asarray(img.resize((N, N), Image.LANCZOS)) / 255.0
    h = np.asarray(hue.resize((N, N), Image.LANCZOS)) / 255.0
    ground("grass", v, h, v, 1.6)


def gravel():
    """1.5 m of fine gravel: rounded stones in two sizes."""
    d1, d2, i = cells(N, 9000, 31)
    e1, e2, j = cells(N, 30000, 32)
    r = rng(33)
    keep = r.random(9000)[i] > 0.62
    dome = np.sqrt(np.clip(1 - (d1 / 0.62) ** 2, 0, 1)) * keep
    small = np.sqrt(np.clip(1 - (e1 / 0.7) ** 2, 0, 1)) * 0.55
    big = dome > small
    h = np.where(big, dome, small)
    v = np.where(big, r.random(9000)[i], r.random(30000)[j])
    value = 0.28 + 0.26 * v + 0.2 * h
    ground("gravel", value, np.where(big, r.random(9000)[i], r.random(30000)[j]), nd.gaussian_filter(h, 0.8, mode="wrap"), 2.4)


def leaf_shape(d, x, y, size, angle, fill, wide=0.42):
    """One pointed leaf as a polygon."""
    pts = []
    for side in (1, -1):
        for t in (np.linspace(0, 1, 7) if side > 0 else np.linspace(1, 0, 7)):
            w = wide * np.sin(np.pi * t ** 0.8) * size
            pts.append((x + np.cos(angle) * t * size - np.sin(angle) * side * w * 0.5,
                        y + np.sin(angle) * t * size + np.cos(angle) * side * w * 0.5))
    d.polygon(pts, fill=fill)
    return pts


def hedge():
    """1 m of clipped hornbeam: layers of leaves, darker toward the inside."""
    n = N * 2
    img, h = Image.new("L", (n, n), 20), Image.new("L", (n, n), 0)
    tone = Image.new("L", (n, n), 100)
    d, dh, dt = ImageDraw.Draw(img), ImageDraw.Draw(h), ImageDraw.Draw(tone)
    r = rng(41)
    count = 5200
    for k in range(count):
        t = k / count
        x, y = r.random(2) * n
        size = r.uniform(70, 125)
        a = r.random() * 2 * np.pi
        base = 35 + 135 * t ** 1.2 + r.normal(0, 13)
        tn = int(np.clip(120 + r.normal(0, 45), 0, 255))
        for ox in (0, n, -n):
            for oy in (0, n, -n):
                x0, y0 = x + ox, y + oy
                if -140 < x0 < n + 140 and -140 < y0 < n + 140:
                    leaf_shape(d, x0, y0, size, a, int(base))
                    leaf_shape(dh, x0, y0, size, a, int(40 + 210 * t))
                    leaf_shape(dt, x0, y0, size, a, tn)
                    ex, ey = x0 + np.cos(a) * size * 0.9, y0 + np.sin(a) * size * 0.9
                    d.line([(x0, y0), (ex, ey)], fill=int(base * 1.25 + 8), width=4)
    small = [np.asarray(i.resize((N, N), Image.LANCZOS)) / 255.0 for i in (img, tone, h)]
    ground("hedge", small[0], small[1], small[2], 1.3)


def leaves():
    """Sprays of leaves for the crowns: an atlas of 2 x 2 (round leaves, pointed leaves, needles, blossom).
    R: light, G: tone, A: shape."""
    size, s = 512, 3
    n = size * s
    atlas = np.zeros((size * 2, size * 2, 4))
    r = rng(51)
    for cell, kind in enumerate(["round", "pointed", "needle", "blossom"]):
        light, tone, alpha = (Image.new("L", (n, n), v) for v in (110, 128, 0))
        d, dt, da = (ImageDraw.Draw(i) for i in (light, tone, alpha))
        count = {"round": 95, "pointed": 110, "needle": 520, "blossom": 60}[kind]
        for k in range(count):
            t = k / count
            rad = np.sqrt(r.random()) * 0.36 * n
            phi = r.random() * 2 * np.pi
            x, y = n / 2 + np.cos(phi) * rad, n / 2 + np.sin(phi) * rad
            a = phi + r.normal(0, 0.7)
            base = int(np.clip(95 + 125 * t + r.normal(0, 14), 0, 255))
            tn = int(np.clip(128 + r.normal(0, 45), 0, 255))
            if kind == "needle":
                l = r.uniform(0.09, 0.17) * n
                x1, y1 = x + np.cos(a) * l, y + np.sin(a) * l
                for dr, f in ((d, base), (dt, tn), (da, 255)):
                    dr.line([(x, y), (x1, y1)], fill=f, width=int(3.4 * s))
            elif kind == "blossom":
                q = r.uniform(0.028, 0.045) * n
                for p in range(5):
                    b = a + p * 2 * np.pi / 5
                    cx, cy = x + np.cos(b) * q * 0.75, y + np.sin(b) * q * 0.75
                    for dr, f in ((d, base), (dt, tn), (da, 255)):
                        dr.ellipse([cx - q * 0.62, cy - q * 0.62, cx + q * 0.62, cy + q * 0.62], fill=f)
                d.ellipse([x - q * 0.3, y - q * 0.3, x + q * 0.3, y + q * 0.3], fill=70)
            else:
                l = r.uniform(0.11, 0.17) * n * (0.85 if kind == "round" else 1.0)
                wide = 0.82 if kind == "round" else 0.46
                x -= np.cos(a) * l * 0.4
                y -= np.sin(a) * l * 0.4
                for dr, f in ((d, base), (dt, tn), (da, 255)):
                    leaf_shape(dr, x, y, l, a, f, wide)
                ex, ey = x + np.cos(a) * l * 0.88, y + np.sin(a) * l * 0.88
                d.line([(x, y), (ex, ey)], fill=min(255, base + 28), width=2 * s)
        parts = [np.asarray(i.resize((size, size), Image.LANCZOS)) / 255.0 for i in (light, tone, alpha)]
        # let the colours bleed under the edge, so mipmaps don't pull in the background
        inside = parts[2] > 0.5
        idx = nd.distance_transform_edt(~inside, return_distances=False, return_indices=True)
        cy, cx = divmod(cell, 2)
        q = atlas[cy * size:(cy + 1) * size, cx * size:(cx + 1) * size]
        q[..., 0], q[..., 1], q[..., 3] = parts[0][tuple(idx)], parts[1][tuple(idx)], parts[2]
    save("leaves", atlas)


def bark():
    """Furrowed bark (R value, B height), 1 m round the trunk, and birch bark in G: pale with dark dashes."""
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n
    w = fbm(n, 5, 4, 61)
    f = fbm(n, 24, 3, 62)
    stretched = nd.zoom(np.pad(f[:n // 8], ((4, 4), (0, 0)), mode="wrap"), (8, 1), order=1)[32:32 + n]
    furrow = np.abs(np.sin((x * 14 + (w - 0.5) * 1.6) * np.pi))
    h = np.clip(furrow * 0.7 + stretched * 0.5, 0, 1)
    birch = np.full((n, n), 0.92) - 0.1 * w
    r = rng(63)
    for _ in range(70):
        cx, cy, lx, ly = r.random() * n, r.random() * n, r.uniform(8, 60), r.uniform(1.5, 5)
        ddx = np.abs((x * n - cx + n / 2) % n - n / 2) / lx
        ddy = np.abs((y * n - cy + n / 2) % n - n / 2) / ly
        birch -= 0.75 * np.clip(1.3 - (ddx ** 2 + ddy ** 2), 0, 1)
    save("bark", np.stack([0.25 + 0.5 * h, np.clip(birch, 0.08, 1), h], -1))
    save("bark_n", normal_map(nd.gaussian_filter(h, 1.0, mode="wrap"), 4.0))


def plates():
    """Number plates below each other. LRL is no real German district: links, rechts, links."""
    k, w, h = 4, 256, 128
    img = Image.new("RGB", (w * k, h * k * 8), (24, 24, 26))
    d = ImageDraw.Draw(img)
    font = ImageFont.truetype(str(OUT.parent / "fonts" / "Fredoka.ttf"), 68 * k)
    font.set_variation_by_axes([600, 85])
    for i, text in enumerate(["LRL 12", "LRL 30", "LRL 7", "LRL 88", "LRL 61", "LRL 23", "LRL 19", "LRL 42"]):
        y = i * h * k
        box = [6 * k, y + 8 * k, (w - 6) * k, y + (h - 8) * k]
        d.rounded_rectangle(box, 12 * k, fill=(243, 242, 236))
        d.rounded_rectangle([box[0], box[1], 40 * k, box[3]], 12 * k, fill=(29, 79, 180))
        d.rectangle([28 * k, box[1], 40 * k, box[3]], fill=(29, 79, 180))
        small = font.font_variant(size=26 * k)
        small.set_variation_by_axes([600, 85])
        d.text((23 * k, y + 94 * k), "D", font=small, fill=(255, 255, 255), anchor="mm")
        for a in range(10):
            x, z = 23 * k + 10 * k * np.sin(a * np.pi / 5), y + 44 * k + 10 * k * np.cos(a * np.pi / 5)
            d.ellipse([x - 1.8 * k, z - 1.8 * k, x + 1.8 * k, z + 1.8 * k], fill=(255, 214, 60))
        d.text((146 * k, y + 64 * k), text, font=font, fill=(28, 28, 32), anchor="mm")
    img.resize((w, h * 8), Image.LANCZOS).save(OUT / "plates.png")


ALL = {f.__name__: f for f in (asphalt, concrete, grass, gravel, hedge, leaves, bark, plates)}

if __name__ == "__main__":
    for name in sys.argv[1:] or ALL:
        ALL[name]()
