#!/usr/bin/env python3
"""Cuts the ChatGPT sheets in art/chatgpt into the game's sprites.  Run from the repository root."""
import numpy as np
from PIL import Image
from scipy import ndimage as nd

SRC, OUT = "art/chatgpt/", "assets/"


# sheets where the background shows through small gaps (leaves, cogs): there every pinkish dot goes
GAPS = {"nature", "props", "clock", "skywing"}


def sheet(name):
    """The magenta picture inside a capture, with the background keyed out."""
    im = np.array(Image.open(SRC + name + ".png").convert("RGB")).astype(int)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    pure = (r > 225) & (b > 225) & (g < 40)
    ys, xs = np.where(pure)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    im = im[y0:y1, x0:x1]
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    mg = np.minimum(r, b) - g
    bg = (mg > (34 if name in GAPS else 95)) & (np.abs(r - b) < 110)
    # rounded corners of the viewer: pale pixels connected to the border of the picture
    pale = (r > 225) & (g > 200) & (b > 225)
    lab, n = nd.label(pale)
    for c in {lab[0, 0], lab[0, -1], lab[-1, 0], lab[-1, -1]} - {0}:
        bg |= lab == c
    h, w = bg.shape
    yy, xx = np.ogrid[:h, :w]
    for cy, cx in ((0, 0), (0, w), (h, 0), (h, w)):
        bg |= ((yy - cy) ** 2 + (xx - cx) ** 2) < 12 ** 2
    near = nd.binary_dilation(bg, iterations=3)
    spill = near & (mg > 22)
    out = im.copy()
    for c in (0, 2):
        out[..., c] = np.where(spill, np.minimum(im[..., c], g + 18), im[..., c])
    return np.dstack([out, np.where(bg, 0, 255)]).astype(np.uint8)


def cells(a, cols, rows, keep=0.02):
    """One picture per cell.  Parts belong to the cell their centre lies in, so a tail may cross a border."""
    h, w = a.shape[:2]
    lab, n = nd.label(a[..., 3] > 0, structure=np.ones((3, 3)))
    area = nd.sum(np.ones_like(lab), lab, range(1, n + 1))
    mid = nd.center_of_mass(np.ones_like(lab), lab, range(1, n + 1))
    groups = {}
    for i, (ar, (cy, cx)) in enumerate(zip(area, mid)):
        groups.setdefault((min(rows - 1, int(cy * rows / h)), min(cols - 1, int(cx * cols / w))), []).append((ar, i + 1))
    out = []
    for r in range(rows):
        for c in range(cols):
            parts = groups.get((r, c), [])
            top = max((p[0] for p in parts), default=0)
            ids = [i for ar, i in parts if ar >= top * keep]
            m = np.isin(lab, ids)
            p = a.copy()
            p[~m] = 0
            out.append((p, (r, c)))
    return out


def bbox(p):
    ys, xs = np.where(p[..., 3] > 0)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def shrink(p, k):
    """Smaller by k, colours averaged over the solid pixels only, hard edges."""
    im = Image.fromarray(p)
    w, h = max(1, round(im.width / k)), max(1, round(im.height / k))
    f = p.astype(float)
    al = f[..., 3:] / 255
    pre = np.dstack([f[..., :3] * al, f[..., 3]])
    ch = [np.array(Image.fromarray(pre[..., i].astype(np.float32)).resize((w, h), Image.BOX)) for i in range(4)]
    o = np.dstack(ch)
    al = np.maximum(o[..., 3:], 1) / 255
    o[..., :3] = o[..., :3] / al
    o[..., 3] = np.where(o[..., 3] > 127, 255, 0)
    o[o[..., 3] == 0] = 0
    return np.clip(o, 0, 255).astype(np.uint8)


def strip(name, cols, rows, height, out, centre_y=False):
    """A row of equal frames, feet on the bottom line (or centred), scaled so the first frame is `height` tall."""
    fr = []
    for p, _ in cells(sheet(name), cols, rows):
        x0, y0, x1, y1 = bbox(p)
        fr.append(p[y0:y1, x0:x1])
    k = fr[0].shape[0] / height
    fr = [shrink(f, k) for f in fr]
    W, H = max(f.shape[1] for f in fr) + 2, max(f.shape[0] for f in fr) + 2
    W += W % 2
    s = np.zeros((H, W * len(fr), 4), np.uint8)
    for i, f in enumerate(fr):
        x = i * W + (W - f.shape[1]) // 2
        y = (H - f.shape[0]) // 2 if centre_y and i < 7 else H - 1 - f.shape[0]
        s[y:y + f.shape[0], x:x + f.shape[1]] = f
    Image.fromarray(s).save(OUT + "sprites/" + out + ".png", optimize=True)
    print(out, len(fr), "frames of", W, "x", H)


def weapon(name, cols, rows, names, k):
    a = sheet(name)
    h, w = a.shape[:2]
    for (p, (r, c)), n in zip(cells(a, cols, rows, 0.002), names):
        x0, y0, x1, y1 = bbox(p)
        cx = c * w // cols
        cw = w // cols
        pad = 60   # parts that reach over the cell border
        q = np.zeros((h // rows, cw + pad * 2, 4), np.uint8)
        sx0, sx1 = max(0, cx - pad), min(w, cx + cw + pad)
        top = max(0, y1 - h // rows)
        part = p[top:y1, sx0:sx1]
        q[q.shape[0] - part.shape[0]:, sx0 - cx + pad:sx0 - cx + pad + part.shape[1]] = part
        Image.fromarray(shrink(q, k)).save(OUT + f"weapons/{n}.png", optimize=True)
    print(name, names)


def singles(name, cols, rows, names, folder, k=None, size=None):
    for (p, _), n in zip(cells(sheet(name), cols, rows, 0.01), names):
        x0, y0, x1, y1 = bbox(p)
        q = p[y0:y1, x0:x1]
        kk = k or max(q.shape[:2]) / (size - 2)
        q = shrink(q, kk)
        if size:
            s = np.zeros((size, size, 4), np.uint8)
            oy, ox = (size - q.shape[0]) // 2, (size - q.shape[1]) // 2
            s[oy:oy + q.shape[0], ox:ox + q.shape[1]] = q
            q = s
        Image.fromarray(q).save(OUT + f"{folder}/{n}.png", optimize=True)
    print(name, len(names), "pictures")


def textures():
    im = Image.open(SRC + "textures.png").convert("RGB").crop((106, 60, 1080, 709))
    xs, ys = [0, 194, 391, 584, 781, 974], [0, 216, 428, 649]
    names = "grass dirt forest sand cobble planks palisade stone timber roof iron brass floor flesh cliff".split()
    wrap = {"grass", "dirt", "forest", "sand", "cobble", "flesh", "cliff"}
    for i, n in enumerate(names):
        r, c = divmod(i, 5)
        t = im.crop((xs[c] + 3, ys[r] + 3, xs[c + 1] - 3, ys[r + 1] - 3)).resize((80, 80), Image.BOX)
        if n in wrap:    # blend the far edge over the near one, so the tile repeats without a seam
            a = np.array(t).astype(float)
            m = 14
            f = np.linspace(0, 1, m + 2)[1:-1]
            a[:, :m] = a[:, :m] * f[None, :, None] + a[:, -m:] * (1 - f)[None, :, None]
            a = a[:, :-m]
            a[:m] = a[:m] * f[:, None, None] + a[-m:] * (1 - f)[:, None, None]
            a = a[:-m]
            t = Image.fromarray(a.astype(np.uint8)).resize((64, 64), Image.NEAREST)
        else:
            t = t.resize((64, 64), Image.BOX)
        t.save(OUT + f"textures/{n}.png", optimize=True)
    print("textures", len(names))


strip("raptor", 4, 2, 120, "raptor")
strip("spitter", 4, 2, 128, "spitter")
strip("brute", 4, 2, 128, "brute")
strip("clock", 4, 2, 112, "clock")
strip("gearknight", 4, 2, 144, "gearknight")
strip("rebel", 4, 2, 124, "rebel")
strip("tyrant", 4, 2, 220, "tyrant")
strip("skywing", 4, 2, 110, "skywing", True)
weapon("musket", 2, 2, ["musket_0", "musket_1", "musket_2", "musket_3"], 2)
weapon("blunder", 2, 2, ["blunder_0", "blunder_1", "blunder_2", "blunder_3"], 2)
weapon("repeater", 2, 2, ["repeater_0", "repeater_1", "repeater_2", "repeater_3"], 2)
weapon("tools", 3, 2, ["hatchet_0", "pickaxe_0", "sabre_0", "hatchet_1", "pickaxe_1", "sabre_1"], 2)
singles("items", 6, 4, "wood stone ore fibre cloth cog bread berries raw_meat cooked_meat waterskin apple "
        "bandage medicine keg lead packet bolts hide claw ingot egg torch map".split(), "icons", size=48)
singles("nature", 4, 2, "oak pine dead_tree birch berry_bush boulder ore_rock stump".split(), "props", k=2)
singles("props", 5, 3, "barrel crate chest chest_open campfire well workbench forge cross bedroll "
        "cart banner nest scrap signpost".split(), "props", k=2)
singles("faces", 4, 2, [f"face_{i}" for i in range(8)], "hud", k=2.4)
textures()


def weapon_icons():
    """Belt pictures of the six hand weapons, cut out of their first frame."""
    boxes = {"musket": (112, 50, 196, 162), "blunder": (104, 52, 196, 162), "repeater": (116, 50, 236, 162)}
    for n in ("hatchet", "pickaxe", "sabre", "musket", "blunder", "repeater"):
        i = Image.open(OUT + f"weapons/{n}_0.png").convert("RGBA")
        i = i.crop(boxes.get(n) or i.getbbox())
        i = i.crop(i.getbbox())
        i.thumbnail((46, 46), Image.BOX)
        o = Image.new("RGBA", (48, 48))
        o.paste(i, ((48 - i.width) // 2, (48 - i.height) // 2), i)
        b = np.array(o)
        b[..., 3] = np.where(b[..., 3] > 110, 255, 0)
        Image.fromarray(b).save(OUT + f"icons/{n}.png")


weapon_icons()
