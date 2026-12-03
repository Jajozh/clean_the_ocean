# Blender -b <blend> -P wear.py: из Image_0 компаса делает 5 ступеней износа (Q1 идеал .. Q5 ломаный).
import bpy, numpy as np, math
OUT = "/Users/linar/Documents/roblox_projects/clean_the_ocean/assets/compass"
img = bpy.data.images["Image_0"]
W, H = img.size
base = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)
rng = np.random.default_rng(7)

def noise(freq, seed):
    r = np.random.default_rng(seed)
    g = r.random((freq + 1, freq + 1)).astype(np.float32)
    ys, xs = np.linspace(0, freq, H, endpoint=False), np.linspace(0, freq, W, endpoint=False)
    y0, x0 = ys.astype(int), xs.astype(int)
    fy, fx = (ys - y0)[:, None], (xs - x0)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a, b = g[y0][:, x0], g[y0][:, x0 + 1]
    c, d = g[y0 + 1][:, x0], g[y0 + 1][:, x0 + 1]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy

def fbm(seed):
    return sum(noise(f, seed + f) * w for f, w in ((6, .5), (16, .3), (48, .15), (128, .05)))

rust_n, dirt_n, pit_n = fbm(1), fbm(2), noise(200, 3)
scr = np.zeros((H, W), np.float32)
for _ in range(420):
    x, y, a, l = rng.integers(0, W), rng.integers(0, H), rng.random() * math.tau, rng.integers(40, 260)
    for t in range(l):
        xx, yy = int(x + math.cos(a) * t) % W, int(y + math.sin(a) * t) % H
        scr[yy, xx] = 1
for k in (1, 2, 3):
    scr = np.maximum(scr, np.maximum(np.roll(scr, k, 0), np.roll(scr, k, 1)))
RUST = np.array([.45, .2, .07], np.float32); DIRT = np.array([.12, .1, .06], np.float32)
ALGAE = np.array([.12, .3, .15], np.float32)
# уровни: (потускнение, ржавчина порог, грязь, царапины, налёт водорослей, питтинг)
LV = [(-.12, 0, 0, 0, 0, 0), (.3, .7, .85, 1, 0, .1), (.4, .58, .85, 1, 0, .25), (.7, .25, 1, 1, .6, .8), (.9, .12, 1, 1, .95, 1)]
for i, (dull, rt, dirt, sc, alg, pit) in enumerate(LV, 1):
    c = base.copy(); rgb = c[..., :3]
    g = rgb.mean(-1, keepdims=True)
    rgb[:] = rgb * (1 - dull) + g * dull * .6 * np.array([.95, .9, .8])
    if rt:
        m = np.clip((rust_n - rt) / .12, 0, 1)[..., None] * (.55 + .45 * pit_n[..., None])
        rgb[:] = rgb * (1 - m) + RUST * (.7 + .6 * pit_n[..., None]) * m
    if dirt:
        m = np.clip((dirt_n - .38) * 3, 0, 1)[..., None] * dirt
        rgb[:] = rgb * (1 - m) + DIRT * m
    if alg:
        m = np.clip((fbm(9) - .62) * 4, 0, 1)[..., None] * alg
        rgb[:] = rgb * (1 - m) + ALGAE * m
    if sc:
        rgb[:] = rgb * (1 - scr[..., None] * sc * .8) + scr[..., None] * sc * .3
    if pit:
        m = (pit_n > (.78 - .25 * (pit > .9)))[..., None] * pit
        rgb[:] = rgb * (1 - m * .7)
    c[..., :3] = np.clip(rgb, 0, 1)
    im = bpy.data.images.new(f"Q{i}", W, H, alpha=True)
    im.pixels = c.ravel(); im.filepath_raw = f"{OUT}/Image_Q{i}.png"; im.file_format = "PNG"; im.save()
print("DONE")
