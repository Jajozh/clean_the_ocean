#!/usr/bin/env python3
"""Trace a top-down island picture into src/shared/Config/IslandMap.luau and IslandStyle.luau.

Pure Python 3 stdlib + macOS `sips`. Deterministic. Run by hand:
  python3 tools/trace_island.py ref_top.png [--scale 0.30] [--width 1000] [--k auto] [--ascii]
--scale = studs per ORIGINAL picture pixel, --width = working width in px (sips downscale),
--k = studs of height per wall pixel at working width ("auto": p99 of column levels -> 88 studs).
"""
import argparse, os, re, struct, subprocess, sys, tempfile
from collections import Counter

CELL, STEP, SWIM_N, WALL_Z, OUT = 4, 8, 36, -52, "src/shared/Config"
HCH = "123456789abc"


def read_bmp(path):
    d = open(path, "rb").read()
    off, w, h, bpp = struct.unpack_from("<I", d, 10)[0], *struct.unpack_from("<ii", d, 18), struct.unpack_from("<H", d, 28)[0]
    bt, n = bpp // 8, abs(h)
    rs = (w * bt + 3) // 4 * 4
    rows = []
    for y in range(n):
        sy = y if h < 0 else n - 1 - y
        r = d[off + sy * rs: off + sy * rs + w * bt]
        rows.append([(r[i * bt + 2], r[i * bt + 1], r[i * bt]) for i in range(w)])
    return w, n, rows


def classify(r, g, b):
    if b > r + 40 and b > 120 or min(r, g, b) >= 215:
        return "w"  # water / foam
    if r > 200 and g > 220 and b < 120:
        return "c"  # palm crown
    if r > 200 and 140 < g < 205 and b < 130:
        return "s"  # sand
    if r > 170 and g < 120 and b < 70:
        return "t"  # trunk
    if g > r + 15 and g > b + 40:
        return "g"  # grass
    if r > g + 25 and g > 40 and b < 80:
        return "d"  # dirt wall
    if r >= g >= b and r - b < 80 and r > 110:
        return "k"  # dark sand patch / stairs
    return "o"


def median(v):
    v = sorted(v)
    return v[len(v) // 2]


def flat(a, px, cls, W, Ht, spp, cp):
    """--flat: only ~ S g. Dirt rim counts as sand, mountains are replaced by a grass strip north of WALL_Z."""
    SHORE_Z, STRIP, SWIM_HW = a.shore_z, 6, a.crop_x
    gw, gh = int(W / cp), int(Ht / cp)
    grid = []
    for j in range(gh):
        gr = []
        for i in range(gw):
            cnt = Counter(cls[y][x] for y in range(int(j * cp), int((j + 1) * cp)) for x in range(int(i * cp), int((i + 1) * cp)))
            n = sum(cnt.values())
            land = n - cnt["w"]
            gr.append("~" if land < n * 0.5 else "S" if cnt["s"] + cnt["k"] + cnt["d"] >= land * 0.5 else "g")
        grid.append(gr)
    seen, best = set(), []
    for j in range(gh):
        for i in range(gw):
            if grid[j][i] == "S" and (i, j) not in seen:
                comp, q = [], [(i, j)]
                seen.add((i, j))
                while q:
                    ci, cj = q.pop()
                    comp.append((ci, cj))
                    for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        n_ = (ci + di, cj + dj)
                        if 0 <= n_[0] < gw and 0 <= n_[1] < gh and n_ not in seen and grid[n_[1]][n_[0]] == "S":
                            seen.add(n_); q.append(n_)
                if len(comp) > len(best):
                    best = comp
    main_sand = set(best)
    a0, a1 = min(c[0] for c in best), max(c[0] for c in best)
    originX = -CELL * round((a0 + a1 + 1) / 2)
    xs = lambda i: originX + i * CELL
    for j in range(gh):  # crop: land only for |x| <= crop-x
        for i in range(gw):
            if not (-a.crop_x <= xs(i) and xs(i) + CELL <= a.crop_x):
                grid[j][i] = "~"
    # southernmost land row inside the swim width: Swim.NorthZ = its south edge, so no land enters the swim rect
    jmax = max(j for j in range(gh) for i in range(gw) if grid[j][i] != "~" and abs(xs(i) + CELL / 2) <= SWIM_HW)
    pad = max(0, -(-(SHORE_Z - WALL_Z) // CELL) - (jmax + 1))  # picture too shallow: repeat its top row north so the wall row exists
    grid[0:0] = [grid[0][:] for _ in range(pad)]
    main_sand, gh, jmax = {(i, j + pad) for i, j in main_sand}, gh + pad, jmax + pad
    originZ = SHORE_Z - CELL * (jmax + 1)
    zs = lambda j: originZ + j * CELL
    for j in range(gh):
        for i in range(gw):
            if grid[j][i] == "S" and ((i, j) not in main_sand or zs(j) + CELL / 2 < WALL_Z):
                grid[j][i] = "g"
    # guaranteed sand box for bases and hub: x +-RECT_HW, z from the wall to the northernmost shore row inside it
    hw = a.rect_hw
    cols = [i for i in range(gw) if -hw <= xs(i) + CELL / 2 < hw]
    z1 = min(max(j for j in range(gh) if grid[j][i] != "~") for i in cols) + 1
    rect = dict(x0=-hw, x1=hw, z0=WALL_Z, z1=zs(z1))
    for j in range(gh):
        for i in cols:
            if WALL_Z <= zs(j) + CELL / 2 < rect["z1"]:
                grid[j][i] = "S"
    last = max(j for j in range(gh) if any(c != "~" for c in grid[j]))
    land_cols = [i for j in range(last + 1) for i in range(gw) if grid[j][i] != "~"]
    ci0, ci1 = min(land_cols) - a.margin, max(land_cols) + a.margin
    row = lambda r: ["~" if not 0 <= i < gw else r[i] for i in range(ci0, ci1 + 1)]
    top = row([("g" if ch == "S" else ch) for ch in grid[0]])
    out_rows = [["~"] * (ci1 - ci0 + 1)] * 3 + [top] * STRIP + [row(grid[j]) for j in range(last + 1)]
    oX, oZ = xs(ci0), zs(0) - CELL * (STRIP + 3)
    rows = ["".join(r) for r in out_rows]
    if a.ascii:
        print("\n".join(rows))
    sand = sum(r.count("S") for r in rows)
    print(f"flat scale={a.scale} grid={len(rows[0])}x{len(rows)} sand={sand} origin=({oX},{oZ}) swimNorthZ={SHORE_Z} rect={rect}", file=sys.stderr)
    with open(os.path.join(OUT, "IslandMap.luau"), "w") as f:
        f.write("-- Generated by tools/trace_island.py --flat from the beach picture; do not edit by hand.\n")
        f.write("-- Cell (column i, row j from 1) covers x in [originX + (i-1)*cell, +cell), z likewise. ~ water, S sand, g flat grass.\n")
        f.write(f"-- swimNorthZ = south edge of the southernmost land in |x| <= {SWIM_HW}; sandRect = guaranteed sand under bases and hub.\nreturn {{\n")
        f.write(f"\tcell = {CELL},\n\toriginX = {oX},\n\toriginZ = {oZ},\n\tswimNorthZ = {SHORE_Z},\n\trows = {{\n")
        for r in rows:
            f.write(f'\t\t"{r}",\n')
        f.write("\t},\n")
        f.write(f"\tsandRect = {{ x0 = {rect['x0']}, x1 = {rect['x1']}, z0 = {rect['z0']}, z1 = {rect['z1']} }},\n}}\n")
    # colours: median RGB per class; classes absent from the picture keep their previous value
    old = open(os.path.join(OUT, "IslandStyle.luau")).read()
    prev = {m[0]: tuple(int(v) for v in m[1:]) for m in re.findall(r"(\w+) = \{ r = (\d+), g = (\d+), b = (\d+) \}", old)}
    smp = {c: [] for c in "sgdtckw"}
    for y in range(Ht):
        for x in range(W):
            c = cls[y][x]
            if c in smp and (c != "w" or px[y][x][2] > px[y][x][0] + 40):
                smp[c].append(px[y][x])
    def med(c, q=0.5, default=None):
        s = sorted(smp[c], key=sum)
        return s[int(len(s) * q)] if s else prev[default]
    col = dict(sand=med("s", 0.5, "sand"), sandDark=med("k", 0.5, "sandDark"), grass=med("g", 0.5, "grass"), grassDark=med("g", 0.15, "grassDark"),
               dirt=med("d", 0.5, "dirt"), dirtDark=med("d", 0.15, "dirtDark"), trunk=med("t", 0.5, "trunk"), leaf=med("c", 0.5, "leaf"),
               leafDark=med("c", 0.15, "leafDark"), water=med("w", 0.5, "water"))
    with open(os.path.join(OUT, "IslandStyle.luau"), "w") as f:
        f.write("-- Colours sampled by tools/trace_island.py (median RGB per class); textures are filled by tools/make_textures.py.\nreturn {\n\tcolors = {\n")
        for n, (r, g, b) in col.items():
            f.write(f"\t\t{n} = {{ r = {r}, g = {g}, b = {b} }},\n")
        f.write("\t},\n\ttextures = {},\n}\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image")
    ap.add_argument("--scale", type=float, default=0.30)
    ap.add_argument("--width", type=int, default=1000)
    ap.add_argument("--k", default="auto")
    ap.add_argument("--margin", type=int, default=10, help="water margin in cells on W/E/N")
    ap.add_argument("--smooth", type=int, default=2, help="median filter passes over cell heights")
    ap.add_argument("--block", type=lambda t: tuple(map(int, t.split(","))), default=(5, 3), help="terrace block size in cells, bw,bh")
    ap.add_argument("--quant", type=int, default=2, help="height quantum in steps")
    ap.add_argument("--flat", action="store_true", help="beach picture: classes ~ S g only, no walls/heights/palms")
    ap.add_argument("--shore-z", type=int, default=36, help="--flat: Swim.NorthZ (south edge of the southernmost land)")
    ap.add_argument("--rect-hw", type=int, default=152, help="--flat: half width of the guaranteed sand box")
    ap.add_argument("--crop-x", type=int, default=152, help="--flat: half width in studs, land beyond is removed (multiple of Cell)")
    ap.add_argument("--ascii", action="store_true")
    a = ap.parse_args()

    with tempfile.TemporaryDirectory() as tmp:
        bmp = os.path.join(tmp, "t.bmp")
        subprocess.run(["sips", "-Z", str(a.width), a.image, "-s", "format", "bmp", "--out", bmp], check=True, capture_output=True)
        W, Ht, px = read_bmp(bmp)
    orig_w = int(subprocess.run(["sips", "-g", "pixelWidth", a.image], capture_output=True, text=True).stdout.split()[-1])
    spp = a.scale * orig_w / W  # studs per working pixel
    cp = CELL / spp  # pixels per cell
    cls = [[classify(*p) for p in row] for row in px]
    if a.flat:
        return flat(a, px, cls, W, Ht, spp, cp)

    # per-column levels (in wall pixels), south to north; wall pixels take the level after their run
    min_run, gap_max = max(2, round(0.005 * W)), max(2, round(0.003 * W))
    lev = [[0.0] * W for _ in range(Ht)]
    for x in range(W):
        L, pend, run, gap, ok = 0.0, [], 0, 0, False
        for y in range(Ht - 1, -1, -1):
            c = cls[y][x]
            if c == "d":
                if not pend:
                    ok = y + 1 < Ht and cls[y + 1][x] != "w"  # a wall stands on land, not on the coast rim
                pend.append(y); run += 1; gap = 0
                continue
            if pend:
                gap += 1
                if gap > gap_max:
                    if run >= min_run and ok:
                        L += run
                    for yy in pend:
                        lev[yy][x] = L
                    pend, run = [], 0
            lev[y][x] = L
        for yy in pend:
            lev[yy][x] = L + (run if run >= min_run and ok else 0)
    land_lv = sorted(lev[y][x] for y in range(Ht) for x in range(W) if cls[y][x] not in "w")
    if a.k == "auto":
        k = 88.0 / land_lv[int(len(land_lv) * 0.99)]
    else:
        k = float(a.k)

    # cell grid over the whole picture
    gw, gh = int(W / cp), int(Ht / cp)
    grid, level = [], []
    for j in range(gh):
        gr, lr = [], []
        for i in range(gw):
            cnt, lv = Counter(), []
            for y in range(int(j * cp), int((j + 1) * cp)):
                for x in range(int(i * cp), int((i + 1) * cp)):
                    c = cls[y][x]
                    cnt[c] += 1
                    if c not in "wsk":
                        lv.append(lev[y][x])
            n = sum(cnt.values())
            land = n - cnt["w"]
            if land < n * 0.5:
                gr.append("~"); lr.append(0)
            elif (cnt["s"] + cnt["k"]) >= land * 0.5:
                gr.append("S"); lr.append(0)
            else:
                gr.append("g"); lr.append(max(0, round(median(lv) * k / STEP - 0.25)) if lv else 0)
        grid.append(gr); level.append(lr)
    # 3x3 median of tier heights over land cells (kills +-1 run-length noise), two passes
    for _ in range(a.smooth):
        nl = [r[:] for r in level]
        for j in range(gh):
            for i in range(gw):
                if grid[j][i] == "g":
                    nb = [level[j + dj][i + di] for dj in (-1, 0, 1) for di in (-1, 0, 1)
                          if 0 <= i + di < gw and 0 <= j + dj < gh and grid[j + dj][i + di] == "g"]
                    nl[j][i] = median(nb)
        level = nl
    # blocky terraces: median over bw x bh cell blocks, heights rounded to multiples of quant steps
    bw, bh = a.block
    for j0 in range(0, gh, bh):
        for i0 in range(0, gw, bw):
            cells = [(i, j) for j in range(j0, min(gh, j0 + bh)) for i in range(i0, min(gw, i0 + bw)) if grid[j][i] == "g"]
            if cells:
                m = median([level[j][i] for i, j in cells])
                m = int(m / a.quant + 0.5) * a.quant
                for i, j in cells:
                    level[j][i] = m
    # level -> char; level 0 stays 'g'
    for j in range(gh):
        for i in range(gw):
            if grid[j][i] == "g" and level[j][i] > 0:
                grid[j][i] = HCH[min(level[j][i], 12) - 1]

    # largest sand component
    seen, best = set(), []
    for j in range(gh):
        for i in range(gw):
            if grid[j][i] == "S" and (i, j) not in seen:
                comp, q = [], [(i, j)]
                seen.add((i, j))
                while q:
                    ci, cj = q.pop()
                    comp.append((ci, cj))
                    for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        n_ = (ci + di, cj + dj)
                        if 0 <= n_[0] < gw and 0 <= n_[1] < gh and n_ not in seen and grid[n_[1]][n_[0]] == "S":
                            seen.add(n_); q.append(n_)
                if len(comp) > len(best):
                    best = comp
    main_sand = set(best)
    a0, a1 = min(c[0] for c in best), max(c[0] for c in best)
    originX = -CELL * round((a0 + a1 + 1) / 2)
    xs = lambda i: originX + i * CELL
    # south edge of the sand in the central +-148 studs
    edge = [max(cj for ci, cj in best if ci == i) for i in range(gw) if -148 <= xs(i) + 2 < 148 and any(c[0] == i for c in best)]
    rs = median(edge)  # last sand row
    originZ = SWIM_N - CELL * (rs + 1)
    zs = lambda j: originZ + j * CELL
    # sand rect: x from the sand bbox (inset), z from the wall line to Swim
    rx0 = xs(a0) + 2 * CELL
    rx1 = xs(a1 + 1) - 3 * CELL
    rx0, rx1 = min(rx0, -156), max(rx1, 156)
    rect = dict(x0=rx0, x1=rx1, z0=WALL_Z, z1=SWIM_N)
    # crop: rows 0..rs, margin on W/E/N around land
    land_cells = [(i, j) for j in range(rs + 1) for i in range(gw) if grid[j][i] != "~"]
    ci0, ci1 = min(c[0] for c in land_cells) - a.margin, max(c[0] for c in land_cells) + a.margin
    cj0 = min(c[1] for c in land_cells) - a.margin
    out_rows = []
    for j in range(cj0, rs + 1):
        row = []
        for i in range(ci0, ci1 + 1):
            ch = grid[j][i] if 0 <= i < gw and 0 <= j < gh else "~"
            x, z = xs(i) + 2, zs(j) + 2
            if rect["x0"] <= x < rect["x1"] and rect["z0"] <= z < rect["z1"]:
                ch = "S"
            elif ch == "S" and (i, j) not in main_sand:
                ch = "g"
            row.append(ch)
        out_rows.append(row)
    oX, oZ = xs(ci0), zs(cj0)
    gx = lambda x: (x - oX) // CELL
    gz = lambda z: (z - oZ) // CELL
    # stair corridor on the left end of the sand: lowland (height 0), 4 steps going north
    sx = rect["x0"] + 20
    for z in range(WALL_Z - 4 * 6, WALL_Z, CELL):
        for x in range(sx - 12, sx + 12, CELL):
            out_rows[gz(z)][gx(x)] = "g"
    # sand never carries a height: grass cells next to nothing stay as traced

    # palms: lime clusters on the working picture
    mark, palms = set(), []
    for y in range(Ht):
        for x in range(W):
            if cls[y][x] == "c" and (x, y) not in mark:
                comp, q = [], [(x, y)]
                mark.add((x, y))
                while q:
                    cx, cy = q.pop()
                    comp.append((cx, cy))
                    for dx in (-2, -1, 0, 1, 2):
                        for dy in (-2, -1, 0, 1, 2):
                            p = (cx + dx, cy + dy)
                            if 0 <= p[0] < W and 0 <= p[1] < Ht and p not in mark and cls[p[1]][p[0]] == "c":
                                mark.add(p); q.append(p)
                palms.append(comp)
    areas = sorted((len(p) for p in palms), reverse=True)
    palms = [p for p in palms if len(p) >= 0.15 * areas[0]] if palms else []
    palms.sort(key=lambda p: -len(p))
    palms = palms[:14]
    amax, amin = (len(palms[0]), len(palms[-1])) if palms else (1, 1)
    palm_out = []
    for p in sorted(palms, key=lambda p: (round(sum(c[1] for c in p) / len(p)), sum(c[0] for c in p))):
        mx = sum(c[0] for c in p) / len(p)
        my = sum(c[1] for c in p) / len(p)
        # trunk: nearest trunk pixels below the crown centre
        tr = [(x, y) for y in range(int(my), min(Ht, int(my + 0.12 * Ht))) for x in range(int(mx - 0.03 * W), int(mx + 0.03 * W)) if 0 <= x < W and cls[y][x] == "t"]
        if tr:
            mx, my = sum(t[0] for t in tr) / len(tr), max(t[1] for t in tr)
        x = originX + mx / cp * CELL
        z = originZ + my / cp * CELL
        ext = (len(p) / amax) ** 0.5
        palm_out.append((x, z, round(18 + 12 * ext)))
    palm_final = []
    for x, z, h in palm_out:
        if any((x - q[0]) ** 2 + (z - q[1]) ** 2 < 14 ** 2 for q in palm_out[: palm_out.index((x, z, h))]):
            continue  # one crown split in two clusters
        i, j = int(gx(x)), int(gz(z))
        if 0 <= j < len(out_rows) and 0 <= i < len(out_rows[0]) and out_rows[j][i] not in "~S":
            palm_final.append(dict(x=round(x, 1), z=round(z, 1), height=h))
    # colours: medians of RGB per class
    samples = {c: [] for c in "sgdtck"}
    dark = {"s": [], "g": [], "d": [], "c": []}
    for y in range(Ht):
        for x in range(W):
            c = cls[y][x]
            if c in samples:
                samples[c].append(px[y][x])
            elif c == "w":
                samples.setdefault("w", [])
                if px[y][x][2] > px[y][x][0] + 40:
                    samples["w"].append(px[y][x])
    def med(pix, q=0.5):
        s = sorted(pix, key=lambda p: sum(p))
        m = s[int(len(s) * q)]
        return m
    def split(c):  # median of the darker / of the lighter half
        s = sorted(samples[c], key=lambda p: sum(p))
        mid = len(s) // 2
        return med(s[:mid]), med(s)
    colors = {}
    colors["sandDark"], colors["sand"] = None, med(samples["s"], 0.5)
    colors["sandDark"] = med(samples["k"], 0.5)
    colors["grass"], colors["grassDark"] = med(samples["g"], 0.5), med(samples["g"], 0.15)
    colors["dirt"], colors["dirtDark"] = med(samples["d"], 0.5), med(samples["d"], 0.15)
    colors["trunk"] = med(samples["t"], 0.5)
    colors["leaf"], colors["leafDark"] = med(samples["c"], 0.5), med(samples["c"], 0.15)
    colors["water"] = med(samples["w"], 0.5)

    if a.ascii:
        for r in out_rows:
            print("".join(r))
    rows = ["".join(r) for r in out_rows]
    land = sum(1 for r in rows for ch in r if ch != "~")
    sand = sum(r.count("S") for r in rows)
    steps = Counter(ch for r in rows for ch in r if ch in HCH)
    print(f"scale={a.scale} width={a.width} k={k:.4f} grid={len(rows[0])}x{len(rows)} land={land} ({land / (len(rows) * len(rows[0])):.2f}) sand={sand} "
          f"origin=({oX},{oZ}) rect={rect} palms={len(palm_final)} steps={dict(sorted(steps.items()))}", file=sys.stderr)

    with open(os.path.join(OUT, "IslandMap.luau"), "w") as f:
        f.write("-- Generated by tools/trace_island.py from the top-view picture; do not edit by hand.\n")
        f.write("-- Cell (column i, row j from 1) covers x in [originX + (i-1)*cell, +cell), z likewise. ~ water, S sand, g lowland grass,\n")
        f.write("-- 1..9,a,b,c = tier height in steps of 8 studs above the ground (y = 2).\nreturn {\n")
        f.write(f"\tcell = {CELL},\n\toriginX = {oX},\n\toriginZ = {oZ},\n\trows = {{\n")
        for r in rows:
            f.write(f'\t\t"{r}",\n')
        f.write("\t},\n\tpalms = {\n")
        for p in palm_final:
            f.write(f"\t\t{{ x = {p['x']}, z = {p['z']}, height = {p['height']} }},\n")
        f.write("\t},\n")
        f.write(f"\tsandRect = {{ x0 = {rect['x0']}, x1 = {rect['x1']}, z0 = {rect['z0']}, z1 = {rect['z1']} }},\n}}\n")
    with open(os.path.join(OUT, "IslandStyle.luau"), "w") as f:
        f.write("-- Colours sampled by tools/trace_island.py (median RGB per class); textures are filled by tools/make_textures.py.\nreturn {\n\tcolors = {\n")
        for n in ("sand", "sandDark", "grass", "grassDark", "dirt", "dirtDark", "trunk", "leaf", "leafDark", "water"):
            r, g, b = colors[n]
            f.write(f"\t\t{n} = {{ r = {r}, g = {g}, b = {b} }},\n")
        f.write("\t},\n\ttextures = {},\n}\n")


main()
