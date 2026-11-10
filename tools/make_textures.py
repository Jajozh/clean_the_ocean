#!/usr/bin/env python3
"""Beveled voxel-block 32x32 tiles (one block each, tile seamlessly) (grass, dirt, sand) as PNG. Stdlib only. Usage: make_textures.py [outdir]"""
import os, random, struct, sys, zlib

N = 32  # one voxel block per tile


def png(path, px):
    raw = b"".join(b"\x00" + bytes(c for p in row for c in p) for row in px)
    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    open(path, "wb").write(data)


def block(base, light, dark, bump=None, speckle=0.0, rng=None):
    """One beveled block filling the whole tile: light top/left edge, dark bottom/right edge (2px), optional 12x12 raised square."""
    px = [[base] * N for _ in range(N)]
    if rng and speckle:
        for y in range(2, N - 2, 2):
            for x in range(2, N - 2, 2):
                if rng.random() < speckle:
                    c = shade(base, rng.choice((-14, 12)))
                    for j in range(2):
                        for i in range(2):
                            px[y + j][x + i] = c
    for k in range(2):
        for i in range(N):
            px[k][i] = light
            px[i][k] = light
    for k in range(N - 2, N):
        for i in range(N):
            px[k][i] = dark
            px[i][k] = dark
    if bump:
        o = (N - 12) // 2
        for y in range(o, o + 12):
            for x in range(o, o + 12):
                px[y][x] = bump
        for k in range(2):  # shadow right/bottom
            for i in range(o + 1, o + 14):
                px[o + 12 + k][i] = dark
                px[i][o + 12 + k] = dark
        for i in range(o, o + 12):  # highlight top/left
            px[o][i] = light
            px[i][o] = light
    return px


def shade(c, d):
    return tuple(max(0, min(255, v + d)) for v in c)


def grass(rng):
    return block((140, 200, 40), (175, 230, 70), (95, 150, 25), (160, 215, 55))


def dirt(rng):
    return block((150, 75, 30), (180, 100, 50), (100, 48, 18), (165, 88, 40))


def sand(rng):
    px = block((240, 170, 70), (255, 195, 100), (200, 135, 50), None, 0.25, rng)
    for _ in range(3):  # rare dark-sand patches (4x4)
        x, y = rng.randrange(4, N - 8, 2), rng.randrange(4, N - 8, 2)
        for j in range(4):
            for i in range(4):
                px[y + j][x + i] = (205, 150, 95)
    return px


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
    os.makedirs(out, exist_ok=True)
    for i, (name, fn) in enumerate((("grass", grass), ("dirt", dirt), ("sand", sand))):
        png(os.path.join(out, name + ".png"), fn(random.Random(7 + i)))
        print(os.path.join(out, name + ".png"))
