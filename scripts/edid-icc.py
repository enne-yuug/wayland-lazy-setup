#!/usr/bin/env python3
"""edid-icc.py EDID OUT.icm: an ICC profile from what a monitor says of itself
(primaries, white point and gamma in its EDID, /sys/class/drm/*/edid). Not a
measurement: use a measured profile instead where there is one (machines/)."""
import struct
import sys

edid = open(sys.argv[1], "rb").read()
assert edid[:8] == b"\0\xff\xff\xff\xff\xff\xff\0", "not an EDID"
name = next(edid[i + 5:i + 18].split(b"\n")[0].decode("ascii").strip()
            for i in (54, 72, 90, 108) if edid[i:i + 4] == b"\0\0\0\xfc")
gamma = edid[23] / 100 + 1
low = [(edid[25 + i // 4] >> (6 - 2 * (i % 4))) & 3 for i in range(8)]
c = [(edid[27 + i] << 2 | low[i]) / 1024 for i in range(8)]
xyz = lambda x, y: [x / y, 1.0, (1 - x - y) / y]
mul = lambda m, v: [sum(a * b for a, b in zip(r, v)) for r in m]


def inv(m):
    (a, b, c), (d, e, f), (g, h, i) = m
    det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
    return [[(e * i - f * h) / det, (c * h - b * i) / det, (b * f - c * e) / det],
            [(f * g - d * i) / det, (a * i - c * g) / det, (c * d - a * f) / det],
            [(d * h - e * g) / det, (b * g - a * h) / det, (a * e - b * d) / det]]


prim = [xyz(*c[i:i + 2]) for i in (0, 2, 4)]
white = xyz(*c[6:8])
D50 = [0.9642, 1.0, 0.8249]
scale = mul(inv(list(zip(*prim))), white)
brad = [[0.8951, 0.2664, -0.1614], [-0.7502, 1.7135, 0.0367], [0.0389, -0.0685, 1.0296]]
ratio = [d / w for d, w in zip(mul(brad, D50), mul(brad, white))]
adapt = lambda v: mul(inv(brad), [r * x for r, x in zip(ratio, mul(brad, v))])
cols = [adapt([s * x for x in p]) for s, p in zip(scale, prim)]

fix = lambda v: struct.pack(">i", round(v * 65536))
XYZ = lambda v: b"XYZ \0\0\0\0" + b"".join(map(fix, v))
text = f"{name} (from its EDID)".encode()
desc = b"desc\0\0\0\0" + struct.pack(">I", len(text) + 1) + text + b"\0" + bytes(78)
curv = b"curv\0\0\0\0" + struct.pack(">IH", 1, round(gamma * 256))
tags = [(b"desc", desc), (b"cprt", b"text\0\0\0\0No copyright\0"), (b"wtpt", XYZ(white)),
        (b"rXYZ", XYZ(cols[0])), (b"gXYZ", XYZ(cols[1])), (b"bXYZ", XYZ(cols[2])),
        (b"rTRC", curv), (b"gTRC", curv), (b"bTRC", curv)]
table, body = struct.pack(">I", len(tags)), b""
for sig, data in tags:
    table += sig + struct.pack(">II", 132 + 12 * len(tags) + len(body), len(data))
    body += data + bytes(-len(data) % 4)
head = struct.pack(">I4sI4s4s4s6H4s", 128 + len(table) + len(body), b"\0\0\0\0", 0x02100000,
                   b"mntr", b"RGB ", b"XYZ ", 2026, 1, 1, 0, 0, 0, b"acsp")
head += bytes(28) + b"".join(map(fix, D50))
open(sys.argv[2], "wb").write(head + bytes(128 - len(head)) + table + body)
print(f"{name}: gamma {gamma:.2f}, primaries and white {[round(v, 4) for v in c]}")
