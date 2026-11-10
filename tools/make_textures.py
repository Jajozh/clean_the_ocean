#!/usr/bin/env python3
"""Seamless 64x64 pixel-art tiles (grass, dirt, sand) as PNG. Stdlib only. Usage: make_textures.py [outdir]"""
import os, random, struct, sys, zlib

N = 64


def png(path, px):
    raw = b"".join(b"\x00" + bytes(c for p in row for c in p) for row in px)
    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    open(path, "wb").write(data)


def blank(c):
    return [[c] * N for _ in range(N)]


def fill(px, x, y, w, h, c):
    for j in range(h):
        for i in range(w):
            px[(y + j) % N][(x + i) % N] = c  # modulo 64: edges match


def shade(c, d):
    return tuple(max(0, min(255, v + d)) for v in c)


def grass(rng):
    px = blank((140, 200, 40))
    for by in range(0, N, 4):
        for bx in range(0, N, 4):
            r = rng.random()
            if r < 0.18:
                fill(px, bx, by, 4, 4, (170, 215, 60))
            elif r < 0.35:
                fill(px, bx, by, 4, 4, (100, 165, 35))
    return px


def dirt(rng):
    base = (135, 72, 30)
    px = blank(base)
    for by in range(0, N, 4):
        for bx in range(0, N, 4):
            fill(px, bx, by, 4, 4, shade(base, rng.choice((-12, -6, 0, 0, 6, 12))))
    for y in range(0, N, 16):  # horizontal strata
        fill(px, 0, y, N, 1, shade(base, -35))
        fill(px, 0, y + 1, N, 1, shade(base, 10))
    return px


def sand(rng):
    px = blank((240, 170, 70))
    for by in range(0, N, 2):
        for bx in range(0, N, 2):
            r = rng.random()
            if r < 0.12:
                fill(px, bx, by, 2, 2, (250, 190, 95))
            elif r < 0.24:
                fill(px, bx, by, 2, 2, (222, 152, 58))
    for _ in range(6):
        fill(px, rng.randrange(0, N, 4), rng.randrange(0, N, 4), 4, 4, (205, 150, 95))
    return px


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
    os.makedirs(out, exist_ok=True)
    for i, (name, fn) in enumerate((("grass", grass), ("dirt", dirt), ("sand", sand))):
        png(os.path.join(out, name + ".png"), fn(random.Random(7 + i)))
        print(os.path.join(out, name + ".png"))
