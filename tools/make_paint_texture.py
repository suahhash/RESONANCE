#!/usr/bin/env python3
"""붓 자국과 얼룩 무늬를 그림 파일로 미리 그린다.

shaders/include/painterly.gdshaderinc 의 수식과 같은 것을 컴퓨터가 한 번만 계산해 두면,
게임은 매 순간 계산하는 대신 그림을 읽기만 하면 된다.
실행: python3 tools/make_paint_texture.py   (numpy, Pillow 필요)
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "textures"
CELLS = 40      # 이 칸 수마다 무늬가 되풀이된다. 셰이더의 STROKE_CELLS와 같아야 한다.
SIZE = 2048
NOISE = 512     # 셰이더의 NOISE_SIZE와 같아야 한다.
F = np.float32


def fract(v):
    return v - np.floor(v)


def paint_hash(x, y):
    a, b, c = (fract(v * F(0.1031)) for v in (x, y, x))
    d = a * (b + F(33.33)) + b * (c + F(33.33)) + c * (a + F(33.33))
    return fract((a + d + b + d) * (c + d))


def hash21(x, y):
    a, b = fract(x * F(123.34)), fract(y * F(456.21))
    d = a * (a + F(45.32)) + b * (b + F(45.32))
    return fract((a + d) * (b + d))


def paint_noise(x, y):
    i, j = np.floor(x), np.floor(y)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    low = paint_hash(i, j) * (1 - u) + paint_hash(i + 1, j) * u
    high = paint_hash(i, j + 1) * (1 - u) + paint_hash(i + 1, j + 1) * u
    return low * (1 - v) + high * v


def strokes():
    axis = ((np.arange(SIZE, dtype=F) + F(0.5)) / SIZE * CELLS).astype(F)
    px, py = np.meshgrid(axis, axis)
    cx, cy = np.floor(px), np.floor(py)
    top, value = np.full_like(px, -1), np.full_like(px, 0.5)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            x, y = cx + ox, cy + oy
            # 무늬의 끝과 끝이 이어지도록 칸 번호만 되풀이시킨다.
            ix, iy = np.mod(x, CELLS), np.mod(y, CELLS)
            order = paint_hash(ix + 71, iy + 71)
            ax = px - (x + F(0.5) + (paint_hash(ix, iy) - F(0.5)) * F(0.7))
            ay = py - (y + F(0.5) + (paint_hash(ix + 19, iy + 19) - F(0.5)) * F(0.7))
            turn = F(0.55) + (paint_hash(ix + 43, iy + 43) - F(0.5)) * F(1.5)
            qx = ax * np.cos(turn) + ay * np.sin(turn)
            qy = ay * np.cos(turn) - ax * np.sin(turn)
            bristle = paint_noise(qx * F(1.5) + ix * 5, qy * 17 + iy * 5)
            hit = (order > top) & (np.abs(qy) < 0.46 + bristle * 0.08) & (np.abs(qx) < 0.95 + bristle * 0.35)
            value = np.where(hit, paint_hash(ix + 7, iy + 7) * F(0.72) + bristle * F(0.28), value)
            top = np.where(hit, order, top)
    return value


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    picture = strokes()
    # 빨강은 붓 자국의 밝기, 초록과 파랑은 물감 두께의 기울기(요철). 그림 한 번 읽기로 둘 다 쓴다.
    soft = picture
    for _ in range(2):
        for axis in (0, 1):
            soft = (np.roll(soft, 1, axis) + 2 * soft + np.roll(soft, -1, axis)) / 4
    per_cell = SIZE / CELLS / 2
    slope = [np.clip((np.roll(soft, -1, axis) - np.roll(soft, 1, axis)) * per_cell / 8, -1, 1) * 0.5 + 0.5 for axis in (1, 0)]
    packed = np.stack([picture, *slope], axis=-1)
    Image.fromarray(np.uint8(np.clip(packed * 255 + 0.5, 0, 255)), "RGB").save(OUT / "brush_strokes.png", optimize=True)
    index = np.arange(NOISE, dtype=F)
    index = np.where(index >= NOISE / 2, index - NOISE, index).astype(F)   # -256~255
    x, y = np.meshgrid(index, index)
    grid = np.stack([paint_hash(x, y), hash21(x, y), np.zeros_like(x)], axis=-1)
    Image.fromarray(np.uint8(np.clip(grid * 255 + 0.5, 0, 255)), "RGB").save(OUT / "noise_grid.png", optimize=True)
    print("붓 자국 평균 %.3f, 무늬 평균 %.3f" % (picture.mean(), grid[..., 0].mean()))


if __name__ == "__main__":
    main()
