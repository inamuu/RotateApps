#!/usr/bin/env python3
import os
import struct
import subprocess
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ICONSET = os.path.join(ROOT, "Support", "AppIcon.iconset")
ICNS = os.path.join(ROOT, "Support", "AppIcon.icns")


def clamp(value, low=0, high=255):
    return max(low, min(high, value))


def blend(dst, src, alpha):
    return tuple(int(dst[i] * (1 - alpha) + src[i] * alpha) for i in range(4))


def rounded_rect_alpha(x, y, w, h, radius):
    dx = max(radius - x, 0, x - (w - radius - 1))
    dy = max(radius - y, 0, y - (h - radius - 1))
    if dx == 0 and dy == 0:
        return 1.0
    dist = (dx * dx + dy * dy) ** 0.5
    return clamp(radius + 0.5 - dist, 0, 1)


def line_alpha(px, py, ax, ay, bx, by, thickness):
    vx = bx - ax
    vy = by - ay
    wx = px - ax
    wy = py - ay
    denom = vx * vx + vy * vy
    t = 0 if denom == 0 else clamp((wx * vx + wy * vy) / denom, 0, 1)
    cx = ax + vx * t
    cy = ay + vy * t
    dist = ((px - cx) ** 2 + (py - cy) ** 2) ** 0.5
    return clamp(thickness / 2 + 1 - dist, 0, 1)


def draw_icon(size):
    if size <= 64:
        # Same artwork as the large sizes, with heavier arrows so they survive the reduction.
        return downsample(render(size * 8, stroke=104), 8)
    return render(size, stroke=66)


def downsample(pixels, factor):
    """Averages factor x factor blocks, weighting colours by alpha."""
    size = len(pixels) // factor
    result = []
    for y in range(size):
        row = []
        for x in range(size):
            block = [
                pixels[y * factor + j][x * factor + i]
                for j in range(factor)
                for i in range(factor)
            ]
            alpha = sum(p[3] for p in block)
            if alpha == 0:
                row.append((0, 0, 0, 0))
                continue
            rgb = [round(sum(p[c] * p[3] for p in block) / alpha) for c in range(3)]
            row.append((*rgb, round(alpha / len(block))))
        result.append(row)
    return result


def render(size, stroke):
    scale = size / 1024
    pixels = []
    bg = (35, 39, 47, 255)
    accent = (88, 166, 255, 255)
    white = (245, 247, 250, 255)

    for y in range(size):
        row = []
        for x in range(size):
            sx = (x + 0.5) / scale
            sy = (y + 0.5) / scale
            shade = int(22 * (sy / 1024))
            color = (bg[0] + shade, bg[1] + shade, bg[2] + shade, 255)

            card_alpha = rounded_rect_alpha(sx - 232, sy - 292, 560, 360, 52)
            if card_alpha > 0:
                color = blend(color, (255, 255, 255, 42), card_alpha)

            front_alpha = rounded_rect_alpha(sx - 308, sy - 372, 500, 300, 44)
            if front_alpha > 0:
                color = blend(color, (255, 255, 255, 72), front_alpha)

            arrow1 = max(
                line_alpha(sx, sy, 290, 704, 734, 704, stroke),
                line_alpha(sx, sy, 650, 604, 738, 704, stroke),
                line_alpha(sx, sy, 650, 804, 738, 704, stroke),
            )
            arrow2 = max(
                line_alpha(sx, sy, 734, 320, 290, 320, stroke),
                line_alpha(sx, sy, 374, 220, 286, 320, stroke),
                line_alpha(sx, sy, 374, 420, 286, 320, stroke),
            )
            if arrow1 > 0:
                color = blend(color, accent, arrow1)
            if arrow2 > 0:
                color = blend(color, white, arrow2)

            row.append(color)
        pixels.append(row)
    return pixels


def write_png(path, pixels):
    height = len(pixels)
    width = len(pixels[0])
    raw = bytearray()
    for row in pixels:
        raw.append(0)
        for r, g, b, a in row:
            raw.extend([r, g, b, a])

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as file:
        file.write(png)


def write_icns():
    # The iconset leaves out the 1x 16px and 32px images on purpose. PNG data in those slots is
    # decoded as garbage, and the raw format iconutil writes there comes out with a discoloured
    # bottom row. Without them macOS scales down the 2x images, which are stored correctly.
    subprocess.run(["/usr/bin/iconutil", "-c", "icns", ICONSET, "-o", ICNS], check=True)


def main():
    os.makedirs(ICONSET, exist_ok=True)
    names = [
        (32, "icon_16x16@2x.png"),
        (64, "icon_32x32@2x.png"),
        (128, "icon_128x128.png"),
        (256, "icon_128x128@2x.png"),
        (256, "icon_256x256.png"),
        (512, "icon_256x256@2x.png"),
        (512, "icon_512x512.png"),
        (1024, "icon_512x512@2x.png"),
    ]
    cache = {}
    for size, name in names:
        cache.setdefault(size, draw_icon(size))
        write_png(os.path.join(ICONSET, name), cache[size])
    write_icns()


if __name__ == "__main__":
    main()
