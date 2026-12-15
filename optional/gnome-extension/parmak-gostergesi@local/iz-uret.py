#!/usr/bin/env python3
"""iz.svg ikonundan shader uyumlu parmak izi dokusu (iz.png) üretir.
Kanallar: R = işaretli uzaklık alanı (0.5 = çizgi sınırı), G = merkezden varış
süresi, B = ışıma."""
import heapq
import os
import sys

import cairo
import gi
import numpy as np
from PIL import Image, ImageFilter

gi.require_version('Rsvg', '2.0')
from gi.repository import Rsvg

HERE = os.path.dirname(os.path.realpath(__file__))
SVG_PATH = os.path.join(HERE, 'iz.svg')
OUT_PATH = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'iz.png')

# 3x süper örnekleme: görünür ikon 108x107, her yanda 12 px ışıma payı -> 132x131
SCALE = 3
ICON_W, ICON_H = 108 * SCALE, 107 * SCALE
PAD = 12 * SCALE
W, H = ICON_W + 2 * PAD, ICON_H + 2 * PAD


def edt_1d(f):
    """Felzenszwalb-Huttenlocher 1D kesin Öklid uzaklık dönüşümü (karesi)."""
    n = f.shape[0]
    v = np.zeros(n, dtype=np.int32)
    z = np.empty(n + 1, dtype=np.float64)
    k = 0
    v[0] = 0
    z[0] = -np.inf
    z[1] = np.inf
    for q in range(1, n):
        while True:
            r = v[k]
            s = ((f[q] + q * q) - (f[r] + r * r)) / (2.0 * (q - r))
            if s <= z[k]:
                k -= 1
            else:
                break
        k += 1
        v[k] = q
        z[k] = s
        z[k + 1] = np.inf
    out = np.empty(n, dtype=np.float64)
    k = 0
    for q in range(n):
        while z[k + 1] < q:
            k += 1
        d = q - v[k]
        out[q] = d * d + f[v[k]]
    return out


def edt_2d(binary_obstacles):
    """True olan piksellere olan kesin Öklid uzaklığını döner."""
    inf = 1e12
    g = np.where(binary_obstacles, 0.0, inf)
    tmp = np.empty_like(g)
    for x in range(g.shape[1]):
        tmp[:, x] = edt_1d(g[:, x])
    out = np.empty_like(g)
    for y in range(g.shape[0]):
        out[y, :] = edt_1d(tmp[y, :])
    return np.sqrt(out)


def render_svg():
    handle = Rsvg.Handle.new_from_file(SVG_PATH)
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    cr = cairo.Context(surf)
    vp = Rsvg.Rectangle()
    vp.x = PAD
    vp.y = PAD
    vp.width = ICON_W
    vp.height = ICON_H
    handle.render_document(cr, vp)
    buf = np.frombuffer(surf.get_data(), dtype=np.uint8).reshape((H, W, 4))
    return buf[:, :, 3].astype(np.float32) / 255.0


def main():
    alpha = render_svg()
    inside = alpha >= 0.5

    # Kesin işaretli uzaklık alanı (piksel): çizgi içinde +, dışında -
    dist_in = edt_2d(~inside)
    dist_out = edt_2d(inside)
    # Alt-piksel kenar inceliği için alpha katkısı
    sdf = np.where(inside, dist_in - 0.5, -(dist_out - 0.5)) + (alpha - 0.5) * 0.5

    half_stroke = max(float(np.percentile(dist_in[inside], 92)), 3.0)
    # R kanalı: 0.50 = SVG sınırı, 1.0 = çizgi ekseni, dışarıda 0'a iner
    field = np.clip(0.5 + 0.5 * (sdf / half_stroke), 0.0, 1.0)

    # G kanalı: merkezden dışa doğru çizgi boyunca akışlı varış süresi
    cost = np.where(inside, 1.0, 2.0).astype(np.float32)
    dist = np.full((H, W), np.inf, dtype=np.float64)
    cy, cx = int(H * 0.53), int(W * 0.50)
    dist[cy, cx] = 0.0
    q = [(0.0, cy, cx)]
    nb = [(-1, 0, 1.0), (1, 0, 1.0), (0, -1, 1.0), (0, 1, 1.0),
          (-1, -1, 1.4142), (-1, 1, 1.4142), (1, -1, 1.4142), (1, 1, 1.4142)]
    while q:
        d, a, b = heapq.heappop(q)
        if d > dist[a, b]:
            continue
        ca = cost[a, b]
        for da, db, length in nb:
            na, nb_ = a + da, b + db
            if 0 <= na < H and 0 <= nb_ < W:
                nd = d + length * 0.5 * (ca + cost[na, nb_])
                if nd < dist[na, nb_]:
                    dist[na, nb_] = nd
                    heapq.heappush(q, (nd, na, nb_))

    max_d = float(np.percentile(dist[inside], 99.5))
    arrival = np.clip(dist / max_d, 0.0, 1.0)
    arrival_img = Image.fromarray(np.round(arrival * 255).astype(np.uint8), mode='L')
    arrival = np.asarray(arrival_img.filter(ImageFilter.GaussianBlur(radius=2.5)), dtype=np.float32) / 255.0

    # B kanalı: çizgi etrafında yumuşak ışıma
    ink_img = Image.fromarray(np.round(alpha * 255).astype(np.uint8), mode='L')
    glow_arr = np.asarray(ink_img.filter(ImageFilter.GaussianBlur(radius=11)), dtype=np.float32)
    if glow_arr.max() > 0:
        glow_arr /= glow_arr.max()

    rgb = np.stack([field, arrival, glow_arr], axis=-1)
    Image.fromarray(np.round(np.clip(rgb, 0.0, 1.0) * 255).astype(np.uint8), mode='RGB').save(OUT_PATH)
    print(f'Saved {OUT_PATH} ({W}x{H}, half_stroke={half_stroke:.2f}px)')


if __name__ == '__main__':
    main()
