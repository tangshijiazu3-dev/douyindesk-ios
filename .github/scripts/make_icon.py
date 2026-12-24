#!/usr/bin/env python3
"""用纯标准库生成 App 图标（1024x1024 RGB PNG，无依赖）。
黑色背景 + 青→品红霓虹渐变横屏手机轮廓 + 白色播放三角。
用法: python3 make_icon.py <输出路径.png>
"""
import math
import struct
import sys
import zlib

S = 1024


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def sd_round_box(px, py, hx, hy, r):
    qx = abs(px) - hx + r
    qy = abs(py) - hy + r
    ox = qx if qx > 0 else 0.0
    oy = qy if qy > 0 else 0.0
    return math.hypot(ox, oy) + min(max(qx, qy), 0.0) - r


def sd_triangle(px, py, a, b, c):
    def edge(p1, p2):
        ex = p2[0] - p1[0]
        ey = p2[1] - p1[1]
        return (ey * (px - p1[0]) - ex * (py - p1[1])) / math.hypot(ex, ey)
    return min(edge(a, b), edge(b, c), edge(c, a))


def build():
    rows = bytearray()
    cx = cy = S / 2.0

    # 横屏手机外框
    hx, hy = 392.0, 226.0
    corner = 92.0
    half_stroke = 13.0

    # 播放三角（朝右）
    # 坐标是相对于画布中心的偏移量
    tri = ((-66.0, -116.0), (-66.0, 116.0), (136.0, 0.0))

    cyan = (0.0, 228.0, 255.0)
    magenta = (255.0, 62.0, 220.0)
    white = (255.0, 255.0, 255.0)

    for y in range(S):
        rows.append(0)  # PNG 每行前面的 filter type 字节 = 0
        py = y - cy + 0.5
        for x in range(S):
            px = x - cx + 0.5

            # 背景：中心微微泛紫，向边缘过渡到纯黑
            dist = math.hypot(px / 820.0, py / 820.0)
            t_bg = clamp(1.0 - dist, 0.0, 1.0)
            r = 6.0 + 30.0 * t_bg * t_bg
            g = 4.0 + 10.0 * t_bg * t_bg
            b = 14.0 + 52.0 * t_bg * t_bg

            # 渐变色：沿 x 从青色过渡到品红
            t_grad = clamp((px + 392.0) / 784.0, 0.0, 1.0)
            grad = mix(cyan, magenta, t_grad)

            # 屏幕里播放键的一点点紫蓝色底光
            # 注意：sd_triangle 在三角形内部为正、外部为负
            tri_d = sd_triangle(px, py, tri[0], tri[1], tri[2])
            halo = clamp(1.0 + min(tri_d, 0.0) / 230.0, 0.0, 1.0)
            if halo > 0:
                h = halo * halo * 44.0
                r += 90.0 * halo * halo * 0.35
                g += 70.0 * halo * halo * 0.35
                b += h

            # 外框 SDF
            d = sd_round_box(px, py, hx, hy, corner)

            # 外发光
            if d > half_stroke:
                glow = math.exp(-(d - half_stroke) / 26.0) * 0.62
                r += grad[0] * glow
                g += grad[1] * glow
                b += grad[2] * glow
            elif d < -half_stroke:
                inner = math.exp((d + half_stroke) / 26.0) * 0.22
                r += grad[0] * inner
                g += grad[1] * inner
                b += grad[2] * inner

            # 外框描边
            cov = clamp(half_stroke - abs(d) + 0.5, 0.0, 1.0)
            if cov > 0:
                r = r + (grad[0] - r) * cov
                g = g + (grad[1] - g) * cov
                b = b + (grad[2] - b) * cov

            # 播放三角
            cov_t = clamp(tri_d + 0.5, 0.0, 1.0)
            if cov_t > 0:
                r = r + (white[0] - r) * cov_t
                g = g + (white[1] - g) * cov_t
                b = b + (white[2] - b) * cov_t

            rows.append(int(clamp(r, 0, 255) + 0.5))
            rows.append(int(clamp(g, 0, 255) + 0.5))
            rows.append(int(clamp(b, 0, 255) + 0.5))
    return bytes(rows)


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def write_png(path, raw):
    ihdr = struct.pack(">IIBBBBB", S, S, 8, 2, 0, 0, 0)  # 8-bit RGB
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", ihdr)
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "icon-1024.png"
    write_png(out, build())
    print("icon written:", out)