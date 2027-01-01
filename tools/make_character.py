"""주인공(음악가)의 3D 모델을 만든다. 디렉터의 캐릭터 시트를 픽셀 단위로 재서 옮겼다.

실행: python3 tools/make_character.py   (numpy, scipy, scikit-image 필요)
결과: assets/models/musician.glb  (뼈대 포함, 앞쪽은 +Z)

아래 숫자는 모두 시트의 픽셀이다. x는 몸 가운데에서의 거리, y는 그림의 세로 위치(아래로 커짐).
"""
import json
import pathlib
import struct

import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from skimage.measure import marching_cubes

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "models" / "musician.glb"
GROUND = 912
S = 1.78 / 887  # 키 1.78m



def srgb(r, g, b):
    """시트에서 읽은 색(0~255). sRGB 그대로 저장하고 character_import.gd가 그렇게 표시한다."""
    return r / 255, g / 255, b / 255


SKIN = srgb(206, 176, 151)
SKIN_DARK = srgb(158, 124, 108)
LID = srgb(186, 152, 131)
EAR = srgb(190, 152, 129)
LINE = srgb(52, 42, 40)
HAIR = srgb(74, 60, 53)
HAIR_LIGHT = srgb(112, 95, 84)
BROW = srgb(78, 63, 56)
JACKET = srgb(67, 68, 73)
LAPEL = srgb(74, 75, 81)
SEAM = srgb(48, 50, 56)
TROUSER = srgb(58, 58, 63)
SHIRT = srgb(198, 186, 167)
COLLAR = srgb(232, 222, 204)
TIE = srgb(42, 43, 43)
SHOE = srgb(46, 43, 42)
WHITE = srgb(214, 210, 202)

MATERIALS = {"cloth": .92, "skin": .7, "hair": .8, "shoe": .38}
rng = np.random.default_rng(2)


def P(x, y, z):
    """시트 픽셀 → 미터"""
    return np.stack(np.broadcast_arrays(np.asarray(x, float) * S, (GROUND - np.asarray(y, float)) * S, np.asarray(z, float) * S), -1)


# ---------- 뼈대: 이름, 부모, 관절 위치(px) ----------
BONES = [("hips", None, (0, 452, 0)), ("spine", "hips", (0, 400, 0)), ("chest", "spine", (0, 300, -2)),
         ("neck", "chest", (0, 192, -9)), ("head", "neck", (0, 140, -4))]
for side, k in (("L", 1), ("R", -1)):
    BONES += [(f"upper_arm.{side}", "chest", (k * 50, 245, -6)), (f"lower_arm.{side}", f"upper_arm.{side}", (k * 92, 360, -6)),
              (f"hand.{side}", f"lower_arm.{side}", (k * 130, 480, -6)),
              (f"upper_leg.{side}", "hips", (k * 27, 462, 0)), (f"lower_leg.{side}", f"upper_leg.{side}", (k * 33, 668, -2)),
              (f"foot.{side}", f"lower_leg.{side}", (k * 45, 868, -6))]
INDEX = {b[0]: i for i, b in enumerate(BONES)}
PARTS = {m: [] for m in MATERIALS}


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rigid(bone):
    return lambda v: {bone: np.ones(len(v))}


def add(material, v, f, color, weights, two_sided=False):
    v = np.asarray(v, float).reshape(-1, 3)
    f = np.asarray(f, int).reshape(-1, 3)
    n = np.zeros_like(v)
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(n, f[:, i], face)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    c = np.broadcast_to(np.asarray(color, float), (len(v), 3)).copy()
    w = weights(v)
    table = np.zeros((len(v), len(BONES)))
    for bone, value in w.items():
        table[:, INDEX[bone]] += value
    PARTS[material].append((v, n, c, table, f))
    if two_sided:
        PARTS[material].append((v, -n, c * .6, table, f[:, ::-1]))


def grid_faces(rows, cols, closed):
    f = []
    for r in range(rows - 1):
        for c in range(cols if closed else cols - 1):
            a, b = r * cols + c, r * cols + (c + 1) % cols
            f += [(a, b, a + cols), (b, b + cols, a + cols)]
    return np.array(f)


def outward(v, f, center_of):
    """면이 바깥을 보도록 뒤집는다."""
    tri = v[f]
    normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    mid = tri.mean(1)
    return f if (normal * (mid - center_of(mid))).sum() > 0 else f[:, ::-1]


def loft(material, rings, color, weights, caps=(True, True), two_sided=False):
    rings = np.asarray(rings)
    rows, cols = rings.shape[:2]
    v = rings.reshape(-1, 3)
    f = grid_faces(rows, cols, True)
    for which, r in zip(caps, (0, rows - 1)):
        if which:
            center = len(v)
            v = np.vstack([v, rings[r].mean(0)])
            ring = np.arange(cols) + r * cols
            tri = np.stack([ring, np.roll(ring, -1), np.full(cols, center)], 1)
            f = np.vstack([f, tri if r else tri[:, ::-1]])
    axis = rings.mean(1)

    def center_of(points):
        return axis[np.argmin(np.linalg.norm(points[:, None] - axis[None], axis=2), axis=1)]
    f = outward(v, f, center_of)
    if callable(color):
        color = color(v)
    add(material, v, f, color, weights, two_sided)


def table(rows):
    rows = np.array(sorted(rows), float)
    return [PchipInterpolator(rows[:, 0], rows[:, i]) for i in range(1, rows.shape[1])]


def power(v, n):
    return np.sign(v) * np.abs(v) ** (2 / n)


ANGLE = np.linspace(0, 2 * np.pi, 40, endpoint=False)


def blend(a, b, k):
    """두 덩어리를 이음새 없이 합친다."""
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def sculpt(material, field, low, high, step, color, weights, shade=5.0):
    """거리장을 하나의 이어진 표면으로 바꾼다. 움푹한 곳은 어둡게 칠해 입체감을 준다."""
    axes = [np.arange(a, b + step, step) for a, b in zip(low, high)]
    values = field(*np.meshgrid(*axes, indexing="ij"))
    v, f, _, _ = marching_cubes(values, 0.0)
    q = np.array(low) + v * step
    e = step * .5
    grad = np.stack([field(*(q + e * d).T) - field(*(q - e * d).T) for d in np.eye(3)], 1)
    grad /= np.maximum(np.linalg.norm(grad, axis=1, keepdims=True), 1e-9)
    open_air = np.clip(field(*(q + grad * shade).T) / shade, 0, 1)
    c = np.asarray(color(q) if callable(color) else np.repeat(np.array([color]), len(q), 0), float) * (.62 + .38 * open_air)[:, None]
    points = P(*q.T)
    tri = points[f]
    face_normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    world = grad * np.array([1, -1, 1])
    if (face_normal * world[f].mean(1)).sum() < 0:
        f = f[:, ::-1]
    add(material, points, f, c, lambda _: weights(q))

# ---------- 다리 ----------
LEG = table([(446, 25, 21, 0, 26), (470, 27, 26, 0, 33), (600, 30, 24, -2, 30), (668, 33, 22.5, -2, 28.5), (740, 36, 21.5, -4, 27), (872, 45, 20.5, -6, 26)])


def trousers(x, y, z):
    yc = np.clip(y, 446, 872)
    parts = []
    for k in (1, -1):
        cx, hw, cz, hz = (g(yc) for g in LEG)
        flare = 1 + .05 * smooth(842, 872, yc)
        parts.append(((np.abs((x - k * cx) / (hw * flare)) ** 2.3 + np.abs((z - cz) / (hz * flare)) ** 2.3) ** (1 / 2.3) - 1) * hw)
    legs = np.minimum(*parts)
    hips = (np.sqrt((x / 49) ** 2 + ((y - 436) / 46) ** 2 + ((z - 1) / 33) ** 2) - 1) * 33
    return np.maximum(blend(legs, hips, 9), y - 872)


def trouser_weights(q):
    x, y = q[:, 0], q[:, 1]
    knee, hip, left = smooth(640, 696, y), 1 - smooth(446, 492, y), smooth(-5, 5, x)
    w = {"hips": hip}
    for side, part in (("L", left), ("R", 1 - left)):
        w[f"upper_leg.{side}"] = (1 - hip) * (1 - knee) * part
        w[f"lower_leg.{side}"] = knee * part * (1 - hip)
    return w


sculpt("cloth", trousers, (-76, 404, -44), (76, 878, 44), 3.2, TROUSER, trouser_weights)

# ---------- 구두 ----------
SHOE_TABLE = table([(-29, 7, 20), (-23, 16, 37), (-5, 19.5, 47), (18, 19, 45), (42, 19.5, 31), (68, 20, 23), (86, 15.5, 18), (97, 5, 11)])
for k in (1, -1):
    yaw = np.radians(24) * k
    zs = np.linspace(-29, 97, 30)
    hw, top = (g(zs) for g in SHOE_TABLE)

    def place(x, h, z):
        return P(k * 45 + x * np.cos(yaw) + z * np.sin(yaw), GROUND - h, -6 - x * np.sin(yaw) + z * np.cos(yaw))
    loft("shoe", [place(w * power(np.cos(ANGLE), 2.4), 4 + (t - 4) * (.5 + .5 * power(np.sin(ANGLE), 2.8)), np.full_like(ANGLE, z)) for z, w, t in zip(zs, hw, top)],
         SHOE, rigid("foot.L" if k > 0 else "foot.R"))
    loft("shoe", [place((w + 1.5) * power(np.cos(ANGLE), 2.4), 2.6 + 2.6 * np.sin(ANGLE), np.full_like(ANGLE, z * 1.015)) for z, w in zip(zs, hw)],
         srgb(26, 24, 24), rigid("foot.L" if k > 0 else "foot.R"))

# ---------- 재킷 ----------
TORSO = table([(184, 21, 5, 23), (191, 29, 9, 31), (202, 44, 15, 38), (214, 58, 20, 42), (222, 64, 24, 43.5), (233, 66, 28, 44), (246, 62.5, 31, 44.5), (262, 58, 34, 44), (275, 55, 36, 43),
               (330, 51.5, 39, 37), (400, 53, 41, 38), (462, 57, 42, 41)])


def torso_point(angle, y, grow=0.0):
    hw, front, back = (g(y) for g in TORSO)
    c, s = np.cos(angle), np.sin(angle)
    mid, depth = (front - back) / 2, (front + back) / 2
    return P((hw + grow) * power(c, 2.35), y, mid + (depth + grow) * power(s, 2.35))


def torso_front(x, y):
    hw, front, back = (g(y) for g in TORSO)
    mid, depth = (front - back) / 2, (front + back) / 2
    return mid + depth * (1 - np.clip(np.abs(x) / hw, 0, .999) ** 2.35) ** (1 / 2.35)


def torso_weights(v):
    y = GROUND - v[:, 1] / S
    low, high = smooth(350, 450, y), 1 - smooth(260, 350, y)
    return {"hips": low, "chest": high, "spine": 1 - low - high}


SLEEVE = {}
for k in (1, -1):
    a, b = np.array([k * 50, 245., -6]), np.array([k * 130, 480., -6])
    along = (b - a) / np.linalg.norm(b - a)
    SLEEVE[k] = (a, b, along, np.array([along[1], -along[0], 0]) * k, np.linalg.norm(b - a))


def torso_field(x, y, z):
    yc = np.clip(y, 184, 462)
    hw, front, back = (g(yc) for g in TORSO)
    mid, depth = (front - back) / 2, (front + back) / 2
    body = ((np.abs(x / hw) ** 2.35 + np.abs((z - mid) / depth) ** 2.35) ** (1 / 2.35) - 1) * np.minimum(hw, depth)
    # 앞은 가운데가 트여 올라가고 옆과 뒤는 길게 내려온다.
    hem = 459 - 44 * np.exp(-(np.abs(x) / 20) ** 1.7) * smooth(0, 12, z)
    return np.maximum(np.maximum(body, y - hem), 184 - y)


def sleeve_field(k, x, y, z):
    a, _, along, across, length = SLEEVE[k]
    px, py, pz = x - a[0], y - a[1], z - a[2]
    t = px * along[0] + py * along[1]
    c = px * across[0] + py * across[1]
    u = np.clip(t / length, 0, .97)
    # 팔꿈치와 소매 끝에 옷감이 살짝 모인다.
    fold = 1 + .03 * np.exp(-((u - .5) / .06) ** 2) + .03 * smooth(.9, .97, u)
    r1 = np.interp(u, [0, .2, .5, .97], [20, 20, 17, 15.3]) * fold
    r2 = np.interp(u, [0, .2, .5, .97], [23, 23, 19.5, 17]) * fold
    extra = np.where(t < 0, t / 20, 0)
    return np.maximum((np.sqrt((c / r1) ** 2 + (pz / r2) ** 2 + extra ** 2) - 1) * r1, t - .97 * length)


def jacket(x, y, z):
    return blend(torso_field(x, y, z), np.minimum(sleeve_field(1, x, y, z), sleeve_field(-1, x, y, z)), 11)


def jacket_weights(q):
    x, y, z = q.T
    body = torso_field(x, y, z)
    low, high = smooth(350, 450, y), 1 - smooth(260, 350, y)
    w = {"hips": low, "chest": high, "spine": 1 - low - high}
    total = np.zeros(len(q))
    for k, side in ((1, "L"), (-1, "R")):
        a, _, along, _, length = SLEEVE[k]
        arm = smooth(-9, 12, body - sleeve_field(k, x, y, z))
        elbow = smooth(.42, .60, ((q - a) @ along) / length)
        w[f"upper_arm.{side}"], w[f"lower_arm.{side}"] = arm * (1 - elbow), arm * elbow
        total += arm
    for bone in ("hips", "chest", "spine"):
        w[bone] = w[bone] * (1 - total)
    return w


def jacket_color(q):
    """목 바로 앞은 재킷이 아니라 셔츠가 보이는 자리다."""
    x, y, z = q.T
    opening = (np.abs(x) < 19) & (y < 200) & (z > -14)
    return np.where(opening[:, None], np.array([SHIRT]), np.array([JACKET]))


sculpt("cloth", jacket, (-168, 180, -56), (168, 486, 52), 2.6, jacket_color, jacket_weights, 9)


def patch(material, rows, offset, color, weights, surface):
    """몸 표면에 얇게 붙는 조각. rows는 (y, 왼쪽 x, 오른쪽 x)."""
    rows = np.array(rows, float)
    ys = np.linspace(rows[0, 0], rows[-1, 0], 26)
    left, right = np.interp(ys, rows[:, 0], rows[:, 1]), np.interp(ys, rows[:, 0], rows[:, 2])
    u = np.linspace(0, 1, 9)
    x = left[:, None] + (right - left)[:, None] * u
    y = np.repeat(ys[:, None], 9, 1)
    v = P(x, y, surface(x, y) + offset).reshape(-1, 3)
    f = grid_faces(26, 9, False)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    add(material, v, f if n[:, 2].sum() > 0 else f[:, ::-1], color, weights)


patch("cloth", [(190, -17, 17), (215, -21, 21), (306, -1, 1)], 1.1, SHIRT, torso_weights, torso_front)
patch("cloth", [(199, -6, 6), (204, -7.8, 7.8), (220, -5.5, 5.5)], 3.5, srgb(50, 52, 52), torso_weights, torso_front)
patch("cloth", [(218, -4.5, 4.5), (262, -8, 8), (276, -7, 7), (300, -1, 1)], 1.8, TIE, torso_weights, torso_front)
for k in (1, -1):
    for rows, lift in (([(188, 17, 23), (206, 20, 36), (232, 18, 40), (233, 18, 33), (250, 14.5, 32), (310, -1.5, 3.5)], 2.4),):
        rows = [(y, k * a, k * b) if k > 0 else (y, k * b, k * a) for y, a, b in rows]
        patch("cloth", rows, lift, LAPEL, torso_weights, torso_front)
    # 깃의 가장자리 선
    edge = [(206, 36), (232, 40), (233.5, 33), (250, 32), (310, 3.5)]
    patch("cloth", [(y, k * x - .7, k * x + .7) for y, x in edge], 2.9, SEAM, torso_weights, torso_front)
patch("cloth", [(308, -.7, .7), (414, -.7, .7)], 1.0, SEAM, torso_weights, torso_front)
patch("cloth", [(196, -.5, .5), (458, -.5, .5)], 1.0, srgb(58, 61, 68), torso_weights, lambda x, y: -(TORSO[2](y)) - 1.6)


def ball(material, center, radius, color, weights, rotate=0.0, n=14):
    u, w = np.linspace(0, np.pi, n), np.linspace(0, 2 * np.pi, n * 2, endpoint=False)
    c, r = np.array(center, float), np.array(radius, float)
    x = r[0] * np.sin(u)[:, None] * np.cos(w)
    y = r[1] * np.cos(u)[:, None] * np.ones_like(w)
    z = r[2] * np.sin(u)[:, None] * np.sin(w)
    x, z = x * np.cos(rotate) + z * np.sin(rotate), -x * np.sin(rotate) + z * np.cos(rotate)
    loft(material, P(c[0] + x, c[1] + y, c[2] + z), color, weights, (False, False))


ball("shoe", (0, 325, torso_front(0., 325.) + 2), (5, 5, 2.6), srgb(38, 39, 43), torso_weights)

# ---------- 목과 셔츠 깃 ----------
neck = [(206, 16.5, -9, 15), (192, 15, -9, 14.6), (180, 14.4, -9, 14.4), (170, 14, -8.5, 14.4), (160, 14, -8, 14.6), (150, 14.2, -6.5, 15.2), (140, 14.6, -5, 16), (124, 16, -2, 17)]


def neck_weights(v):
    y = GROUND - v[:, 1] / S
    up, down = 1 - smooth(132, 158, y), smooth(178, 200, y)
    return {"head": up, "chest": down, "neck": 1 - up - down}


loft("skin", [P(w * np.cos(ANGLE), y, z + d * np.sin(ANGLE)) for y, w, z, d in neck], lambda v: np.array([SKIN]) * (1 - .30 * np.exp(-((GROUND - v[:, 1] / S - 146) / 15) ** 2) * (v[:, 2] > -.02))[:, None], neck_weights)
loft("cloth", [P(w * np.cos(ANGLE), y + dip * np.clip(np.sin(ANGLE), 0, 1) ** 1.5 - 2, z + d * np.sin(ANGLE)) for y, w, z, d, dip in
               [(206, 24, -9, 23, 0), (192, 20, -9, 20, 8), (180, 18, -9, 18, 16)]], SHIRT, rigid("chest"), (False, False), True)
for k in (1, -1):
    corners = P(np.array([k * 1.0, k * 17.8, k * 23, k * 15.5]), np.array([197., 180., 199., 219.]), np.array([14.5, -1., 9., 27.]))
    u, w = np.meshgrid(np.linspace(0, 1, 8), np.linspace(0, 1, 8))
    u, w = u[..., None], w[..., None]
    v = (corners[0] * (1 - u) + corners[1] * u) * (1 - w) + (corners[3] * (1 - u) + corners[2] * u) * w
    v[..., 2] += .004 * np.sin(np.pi * u[..., 0])
    v = v.reshape(-1, 3)
    f = grid_faces(8, 8, False)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    add("cloth", v, f if n[:, 2].sum() > 0 else f[:, ::-1], COLLAR, rigid("chest"), True)

# ---------- 소맷부리와 손 ----------
# 손등이 +z, 손바닥이 -z. 힘을 뺀 피아니스트의 길고 마른 손.
def capsule(p, a, b, ra, rb):
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    t = np.clip(sum((p[i] - a[i]) * d[i] for i in range(3)) / (d @ d), 0, 1)
    return np.sqrt(sum((p[i] - a[i] - d[i] * t) ** 2 for i in range(3))) - (ra + (rb - ra) * t)


def chain(start, heading, lengths, bends, radii):
    """마디를 차례로 이은 손가락. heading: (벌어짐, 손바닥 쪽 기울기) 각도."""
    spread, bend = heading
    points = [np.array(start, float)]
    for length, more in zip(lengths, bends):
        bend += more
        s_, b_ = np.radians(spread), np.radians(bend)
        points.append(points[-1] + length * np.array([np.cos(s_) * np.cos(b_), np.sin(s_) * np.cos(b_), -np.sin(b_)]))
    return [(points[i], points[i + 1], radii[i], radii[i + 1]) for i in range(len(lengths))]


FINGERS = [chain((36, 10.2, 0), (4, 4), (15.5, 10.5, 8.5), (4, 14, 10), (4.0, 3.6, 3.2, 2.5)),
           chain((38, 3.6, .8), (1, 6), (17, 11.5, 9), (5, 15, 11), (4.1, 3.7, 3.3, 2.6)),
           chain((36.5, -3.2, .4), (-2.5, 9), (15.5, 11, 8.5), (6, 17, 12), (3.9, 3.5, 3.1, 2.5)),
           chain((33, -9.6, -.6), (-7, 12), (12, 8, 7), (7, 18, 12), (3.5, 3.1, 2.8, 2.3))]
THUMB = chain((11, 8, -2.5), (27, 18), (15, 13, 10.5), (4, -2, 6), (5.6, 4.6, 3.9, 2.9))
PALM = [((2, 1, 0), (36, 9.4, 0), 6.6, 4.7), ((2, 1, 0), (38, 3.2, .6), 6.8, 4.9), ((2, -1, 0), (36.5, -3.2, .2), 6.8, 4.7), ((2, -2, 0), (33, -9, -.6), 6.4, 4.3)]


def hand_field(s_, c_, z_):
    p = (s_, c_, z_)
    palm = capsule(p, *PALM[0])
    for part in PALM[1:]:
        palm = blend(palm, capsule(p, *part), 5)
    fingers = np.full_like(palm, 1e3)
    for finger in FINGERS:
        one = capsule(p, *finger[0])
        for part in finger[1:]:
            one = blend(one, capsule(p, *part), 1.2)
        fingers = np.minimum(fingers, one)
    thumb = capsule(p, *THUMB[0])
    for part in THUMB[1:]:
        thumb = blend(thumb, capsule(p, *part), 1.6)
    return blend(blend(palm, fingers, 3.2), thumb, 5.5)


for k in (1, -1):
    side = "L" if k > 0 else "R"
    a, b, along, across, _ = SLEEVE[k]
    rings = []
    for t, r1, r2 in [(.93, 12.5, 14), (.965, 14, 15.5), (1.022, 14, 15.5), (1.03, 12.5, 13.5), (1.02, 10, 10.5)]:
        c = a + (b - a) * t
        rings.append(P(*(c[:, None] + across[:, None] * r1 * np.cos(ANGLE) + np.array([0, 0, 1.])[:, None] * r2 * np.sin(ANGLE))))
    loft("cloth", rings, SHIRT, rigid(f"lower_arm.{side}"), (False, True))

    def in_sheet(x, y, z):
        px, py = x - b[0], y - b[1]
        return hand_field(px * along[0] + py * along[1], px * across[0] + py * across[1], z - b[2])
    center = b + along * 38
    sculpt("skin", in_sheet, center - np.array([40, 48, 26]), center + np.array([40, 48, 14]), 1.25, SKIN,
           lambda q, side=side: {f"hand.{side}": np.ones(len(q))}, 3.5)

# ---------- 머리 ----------
HEAD = table([(33, 4, -2, 14), (36, 16, 11, 29), (42, 27, 23, 41), (54, 36, 32, 49), (66, 38.8, 35, 50), (78, 39.5, 35, 48), (88, 39.3, 35, 44), (98, 37.8, 35, 38),
              (107, 35, 35.5, 31), (116, 31, 36, 23), (125, 26, 35.5, 15), (133, 20.5, 34.5, 5), (140, 14.5, 32, -6), (144, 8.5, 28.5, -13), (146.3, 3, 24.5, -18)])
head_rigid = rigid("head")


def head_ring(angle, y, grow=0.0):
    hw, front, back = (g(y) for g in HEAD)
    mid, depth = (front - back) / 2, (front + back) / 2
    return (hw + grow) * power(np.cos(angle), 2.05), mid + (depth + grow) * power(np.sin(angle), 2.05)


def nose(x, y):
    rise = np.where(y < 112, smooth(82, 112, y) ** 1.3, 1 - smooth(111, 120, y))
    return 12 * rise * np.exp(-(np.abs(x) / (2.6 + 2.0 * smooth(95, 113, y))) ** 2.2)


def face(x, y):
    hw, front, back = (g(y) for g in HEAD)
    mid, depth = (front - back) / 2, (front + back) / 2
    return mid + depth * (1 - np.clip(np.abs(x) / hw, 0, .999) ** 2.05) ** (1 / 2.05)


dense = np.linspace(0, 2 * np.pi, 160, endpoint=False)
rings = []
for y in np.r_[np.linspace(33, 80, 26), np.linspace(81, 122, 50), np.linspace(123, 146.3, 28)]:
    x, z = head_ring(dense, y)
    z = z + np.where(np.sin(dense) > 0, nose(x, y), 0)
    rings.append(P(x, y, z))


def face_color(v):
    x, y, z = v[:, 0] / S, GROUND - v[:, 1] / S, v[:, 2] / S
    front = smooth(-16, 10, z)
    c = np.repeat(np.array([SKIN]), len(v), 0)
    socket = np.exp(-(((np.abs(x) - 19.5) / 13.5) ** 2 + ((y - 95) / 10) ** 2)) * front
    bags = np.exp(-(((np.abs(x) - 19) / 11) ** 2 + ((y - 105.5) / 4.5) ** 2)) * front
    hollow = np.exp(-(((np.abs(x) - 27) / 8) ** 2 + ((y - 118) / 11) ** 2)) * front   # 꺼진 볼
    nose_tip = np.exp(-((x / 7) ** 2 + ((y - 112) / 7) ** 2)) * front
    hw = HEAD[0](np.clip(y, 33, 146))
    edge = smooth(.62, 1.0, np.abs(x) / np.maximum(hw, 1)) * front
    for amount, tint in ((socket * .30, (.62, .72, .80)), (bags * .42, (.60, .62, .72)), (hollow * .20, (.5, .6, .65)), (nose_tip * .16, (1, .55, .5)), (edge * .30, (.55, .58, .62))):
        c = c * (1 - amount[:, None] * (1 - np.array(tint)))
    shadow = .16 * np.exp(-((y - 58) / 9) ** 2) * front   # 앞머리 그림자
    return c * (1 - shadow)[:, None]


loft("skin", rings, face_color, head_rigid)


def area(xs, low, high, offset, color, material="skin"):
    """얼굴 위의 모양. 위아래 경계(y)를 x의 함수로 받는다."""
    t = np.linspace(0, 1, 7)[:, None]
    lo, hi = low(xs), high(xs)
    x = np.repeat(xs[None], 7, 0)
    y = lo + (np.maximum(hi, lo) - lo) * t
    v = P(x, y, face(x, y) + offset).reshape(-1, 3)
    f = grid_faces(7, len(xs), False)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    add(material, v, f if n[:, 2].sum() > 0 else f[:, ::-1], color, head_rigid)


def stroke(x, y, width, offset, color, material="skin"):
    x, y = np.asarray(x, float), np.asarray(y, float)
    t = np.linspace(0, 1, 28)
    knots = np.linspace(0, 1, len(x))
    order = np.argsort(x)
    xs = np.linspace(x.min(), x.max(), 28)
    ys = PchipInterpolator(x[order], y[order])(xs)
    w = width * np.clip(np.minimum(t, 1 - t) * 6, .25, 1)
    area(xs, lambda _: ys - w / 2, lambda _: ys + w / 2, offset, color, material)


for k in (1, -1):
    c = 19.6 * k
    xs = c + np.linspace(-10.8, 10.8, 41)
    out = lambda x: (x - c) * k / 10.8  # -1 안쪽, 1 바깥쪽
    lid = lambda x: 94.0 + 1.3 * out(x) + .9 * out(x) ** 2
    under = lambda x: lid(x) + 7.9 * np.sqrt(np.clip(1 - out(x) ** 2, 0, 1)) ** 1.1
    area(xs, lid, under, 1.0, WHITE)
    gaze = c - .6 * k
    for radius, color, lift in ((4.5, srgb(88, 74, 68), 1.5), (2.3, srgb(24, 22, 22), 1.9)):
        disc = gaze + np.linspace(-radius, radius, 25)
        circle = lambda x: np.sqrt(np.clip(radius ** 2 - (x - gaze) ** 2, 0, None))
        area(disc, lambda x: np.maximum(95.6 - circle(x), lid(x)), lambda x: np.minimum(95.6 + circle(x), under(x)), lift, color)
    area(gaze + 1.4 + np.linspace(-.8, .8, 9), lambda x: np.full_like(x, 94.9), lambda x: np.full_like(x, 96.4), 2.3, srgb(225, 225, 225))
    # 반쯤 내려온 눈꺼풀, 피곤한 눈 밑
    area(xs, lambda x: lid(x) - 7.5 * np.sqrt(np.clip(1 - out(x) ** 2, 0, 1)), lid, 2.2, LID)
    stroke(xs, lid(xs), 1.7, 2.6, LINE)
    stroke(xs, lid(xs) - 7.3 * np.sqrt(np.clip(1 - out(xs) ** 2, 0, 1)), .55, 2.5, SKIN_DARK)
    bag = c + np.linspace(-8.5, 9.5, 15)
    stroke(bag, under(bag) + 2.6 + 1.0 * (1 - out(bag) ** 2), .8, .9, SKIN_DARK)
    stroke(bag, under(bag) + 6.0 + 1.2 * (1 - out(bag) ** 2), .5, .9, srgb(176, 142, 122))
    # 안쪽이 들린 처진 눈썹
    stroke(k * np.array([11.5, 16, 22.5, 29, 33.5]), np.array([73.2, 73.0, 74.4, 77.6, 81.6]), 2.9, 1.6, BROW)


def ear_field(k):
    yaw = k * .72

    def field(x, y, z):
        px, py, pz = x - k * 44.5, y - 104.5 + .10 * k * (x - k * 44.5), z + 5
        u, w = px * np.cos(yaw) - pz * np.sin(yaw), px * np.sin(yaw) + pz * np.cos(yaw)
        wide = 9.6 * (1 - .012 * (py - 2))
        shell = (np.sqrt((u / wide) ** 2 + (py / 15.2) ** 2 + (w / 4.6) ** 2) - 1) * 4.6
        bowl = (np.sqrt(((u + k * .8) / 6.4) ** 2 + ((py - .5) / 10.8) ** 2 + ((w - 4.3) / 4.2) ** 2) - 1) * 4.2
        return -blend(-shell, bowl, 1.6)
    return field


for k in (1, -1):
    sculpt("skin", ear_field(k), (k * 44.5 - 14, 86, -19), (k * 44.5 + 14, 123, 9), 1.1, SKIN, lambda q: {"head": np.ones(len(q))}, 4)
stroke([-5.8, -3, 0, 3, 5.8], [127.3, 126.6, 126.4, 126.6, 127.3], 1.2, .9, srgb(128, 84, 74))
stroke([-5.5, -3.2], [117.2, 117.9], .9, 1.4, SKIN_DARK)
stroke([3.2, 5.5], [117.9, 117.2], .9, 1.4, SKIN_DARK)

# ---------- 머리카락 ----------
# 시트: 그림 오른쪽(x=+24) 가르마에서 왼쪽으로 길게 쓸어 넘기고, 뒤는 정수리에서 목덜미로 모인다.
SHELL = table([(24.5, 3, -4, 12), (26, 14, 4, 26), (29, 25, 15, 36), (35, 35.5, 25, 45), (43, 42.5, 32, 51), (55, 46.5, 37.5, 55), (70, 47, 39, 56), (85, 45.5, 38, 52),
               (100, 42.5, 33, 43), (112, 37, 22, 33), (123, 28.5, 12, 26), (132, 20.5, 8, 21.5), (140, 17, 8, 20.5)])


def shell_ring(angle, y, scale=1.0):
    hw, front, back = (g(y) for g in SHELL)
    mid, depth = (front - back) / 2, (front + back) / 2
    return hw * scale * np.cos(angle), mid + depth * scale * np.sin(angle)


def shell_front(x, y):
    hw, front, back = (g(np.clip(y, 24.5, 140)) for g in SHELL)
    mid, depth = (front - back) / 2, (front + back) / 2
    return mid + depth * np.sqrt(np.clip(1 - (x / hw) ** 2, 0, 1))


def lock_tone(strand, shine):
    """가닥의 높낮이(-1~1)와 윤기(0~1)를 색으로."""
    amount = np.clip(.26 + .30 * strand + .55 * shine * (.55 + .45 * strand), 0, 1)[..., None]
    return np.array(HAIR) * (1 - amount) + np.array(HAIR_LIGHT) * amount - .05 * np.clip(-strand, 0, 1)[..., None]


def strands(q, seed):
    """굵은 가닥과 잔가닥이 섞인 결."""
    g = np.random.default_rng(seed)
    total = np.zeros_like(q)
    for count, amount in ((5, .5), (11, .35), (23, .22)):
        total += amount * np.sin(q * count * 2 * np.pi * g.uniform(.9, 1.1) + g.uniform(0, 6.3))
    return total


def sheet(points, color, close=True):
    """머리카락 한 판. 가장자리를 안쪽으로 접어 두께를 준다."""
    rows, cols = points.shape[:2]
    v, f = points.reshape(-1, 3), grid_faces(rows, cols, False)
    tri = v[f]
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    away_from = P(0., 85., -8.)
    f = f if (n * (tri.mean(1) - away_from)).sum() > 0 else f[:, ::-1]
    add("hair", v, f, color.reshape(-1, 3), head_rigid, True)


# 1) 뒤와 옆을 덮는 바탕
degrees = [0, 24, 40, 52, 62, 71, 80, 92, 106, 122, 140, 160, 180]
edge_of = PchipInterpolator(degrees, [44, 46, 52, 66, 84, 97, 98, 96, 114, 126, 132, 135, 138.])
around = np.linspace(0, 2 * np.pi, 240, endpoint=False)
turn = np.degrees(np.arctan2(np.cos(around), np.sin(around)))
edge = edge_of(np.abs(turn)) + 1.2 * np.sin(np.radians(turn) * 21) * smooth(95, 125, np.abs(turn))
rings, tones = [], []
for t in np.linspace(0, 1, 46):
    y = edge + (24.6 - edge) * t
    x, z = shell_ring(around, y)
    crown = np.arctan2(x - 7, z + 20)
    q = crown / (2 * np.pi) * 3.2 + (y - 26) * .0022 * np.where(x < 7, 1, -1)
    wave = strands(q, 5)
    rim = smooth(0, .09, t)
    lift = (.955 + .045 * rim) * (1 + .020 * wave * smooth(1, .75, t))
    # 머리 모양보다 안으로 들어가지 않게 하면서 가장자리는 살에 붙인다.
    rings.append(P(x * lift, y, -8 + (z + 8) * lift))
    shine = np.exp(-((y - 50) / 15) ** 2) * .8
    tones.append(lock_tone(wave, shine) * (.80 + .20 * rim)[..., None] if np.ndim(rim) else lock_tone(wave, shine) * (.80 + .20 * rim))
tones = np.array(tones).reshape(-1, 3)
loft("hair", rings, lambda v: np.vstack([tones, np.repeat(tones[-1:], len(v) - len(tones), 0)]), head_rigid, (False, True), True)


def sweep(lower, upper, seed, bulge, rows=44, cols=64):
    """가르마(왼쪽 끝)에서 시작해 두 곡선 사이를 흐르는 머리카락 판. 결은 곡선을 그대로 따른다."""
    def curve(points):
        points = np.array(points, float)
        gap = np.r_[0, np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]
        return CubicSpline(gap / gap[-1], points)
    low, high = curve(lower), curve(upper)
    t = np.linspace(0, 1, cols)
    u = np.linspace(0, 1, rows)[:, None]
    wave = strands(u * .9 + .03 * np.sin(t * 5)[None], seed)
    fray = .9 * strands(t[None] * .35 + .2, seed + 1) * (u < .02)
    p = low(t)[None] * (1 - u[..., None]) + high(t)[None] * u[..., None]
    x, y = p[..., 0], p[..., 1] + fray
    rise = np.sin(np.pi * np.clip(u * .92 + .08, 0, 1)) ** .6 * np.sin(np.pi * np.clip(t * .86 + .10, 0, 1))[None] ** .5
    z = shell_front(x, y) + 1.2 + bulge * rise + 1.3 * wave * np.minimum(t * 6, 1)[None]
    shine = np.exp(-((t[None] - .38) / .20) ** 2) * (.35 + .65 * np.sin(np.pi * u))
    tone = lock_tone(np.broadcast_to(wave, x.shape), np.broadcast_to(shine, x.shape))
    tone = tone * (1 - .45 * np.exp(-(t[None] / .07) ** 2) - .22 * np.exp(-(u / .10) ** 2))[..., None]
    skin_z = np.where(np.abs(x[0]) < 38, face(np.clip(x[0], -38, 38), y[0]), z[0] - 6) - 1
    under = P(x[0], y[0] - 1.5, np.minimum(skin_z, z[0]))[None]
    sheet(np.concatenate([under, P(x, y, z)]), np.concatenate([tone[:1] * .7, tone]))


# 2) 왼쪽으로 길게 넘긴 앞머리
sweep([(25.5, 50.8), (13, 51.2), (2, 53.5), (-9, 58), (-19, 64.5), (-29, 71), (-36.5, 80), (-39.5, 90), (-40, 98)],
      [(27.5, 39), (17, 31), (6, 26.2), (-7, 25.6), (-20, 28.5), (-32, 36.5), (-41, 48), (-46, 63), (-46, 80), (-42, 97)], 21, 4.2)
# 3) 가르마 오른쪽의 짧은 머리
sweep([(22.5, 50), (27.5, 58), (32.5, 68), (36, 80), (38, 92), (38.5, 101)],
      [(23.5, 38.5), (33, 36), (40, 43), (45, 56), (46.8, 70), (45, 86), (40.5, 101)], 33, 2.6, 30, 44)


def wisp(points, width, seed):
    """흘러내린 잔가닥."""
    points = np.array(points, float)
    path = CubicSpline(np.linspace(0, 1, len(points)), points)
    t = np.linspace(0, 1, 26)
    p, d = path(t), path(t, 1)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    normal = np.stack([-d[:, 1], d[:, 0]], 1)
    small = np.linspace(0, 2 * np.pi, 8, endpoint=False)
    rings = []
    for c, n, u in zip(p, normal, t):
        r = width * np.sin(np.pi * min(u * .9 + .12, 1)) ** .7 * (1 - u) ** .45 + .12
        x, y = c[0] + n[0] * r * np.cos(small), c[1] + n[1] * r * np.cos(small)
        rings.append(P(x, y, np.maximum(shell_front(x, y) - 1.5 * u, face(np.clip(x, -37, 37), np.clip(y, 34, 146)) + 1.2) + 1.6 + r * .7 * np.sin(small)))
    loft("hair", rings, lambda v: np.array([HAIR]) * 1.12 * np.ones((len(v), 1)), head_rigid)


wisp([(5, 52), (-6, 58), (-17, 67), (-25, 77)], 1.7, 1)
wisp([(-4, 55), (-15, 62), (-26, 72), (-32, 84)], 1.9, 2)
wisp([(12, 51), (3, 56), (-5, 64), (-9.5, 73)], 1.1, 3)
wisp([(27, 55), (31, 65), (33, 76), (32, 86)], 1.0, 4)


# ---------- glTF로 저장 ----------
def write():
    joints = np.array([P(*b[2]) for b in BONES])
    blob, views, accessors = b"", [], []

    def accessor(data, kind, component, target=None, bounds=False):
        nonlocal blob
        raw = data.tobytes()
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw)}
        if target:
            view["target"] = target
        views.append(view)
        blob += raw + b"\0" * (-len(raw) % 4)
        entry = {"bufferView": len(views) - 1, "componentType": component, "count": len(data) if kind != "SCALAR" else data.size, "type": kind}
        if bounds:
            entry["min"], entry["max"] = data.min(0).tolist(), data.max(0).tolist()
        accessors.append(entry)
        return len(accessors) - 1
    primitives, materials, count = [], [], 0
    for name, roughness in MATERIALS.items():
        v, n, c, w, f, base = [], [], [], [], [], 0
        for pv, pn, pc, pw, pf in PARTS[name]:
            v.append(pv), n.append(pn), c.append(pc), w.append(pw), f.append(pf + base)
            base += len(pv)
        v, n, c, w, f = (np.vstack(a) for a in (v, n, c, w, f))
        top = np.argsort(-w, axis=1)[:, :4]
        weight = np.take_along_axis(w, top, 1)
        weight /= weight.sum(1, keepdims=True)
        top[weight <= 0] = 0
        materials.append({"name": name, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": roughness}})
        primitives.append({"attributes": {
            "POSITION": accessor(v.astype("<f4"), "VEC3", 5126, 34962, True), "NORMAL": accessor(n.astype("<f4"), "VEC3", 5126, 34962),
            "COLOR_0": accessor(np.c_[c, np.ones(len(c))].astype("<f4"), "VEC4", 5126, 34962),
            "TEXCOORD_0": accessor(v[:, :2].astype("<f4"), "VEC2", 5126, 34962),
            # 가만히 서 있을 때의 자리와 옆을 보는 정도. 직물 무늬가 몸에 붙어 움직이게 한다.
            "TEXCOORD_1": accessor(np.c_[v[:, 2], n[:, 0] ** 2 / np.maximum(n[:, 0] ** 2 + n[:, 2] ** 2, 1e-9)].astype("<f4"), "VEC2", 5126, 34962),
            "JOINTS_0": accessor(top.astype("<u2"), "VEC4", 5123, 34962), "WEIGHTS_0": accessor(weight.astype("<f4"), "VEC4", 5126, 34962)},
            "indices": accessor(f.astype("<u4").reshape(-1), "SCALAR", 5125, 34963), "material": len(materials) - 1})
        count += len(f)
    inverse = np.repeat(np.eye(4)[None], len(BONES), 0)
    inverse[:, 3, :3] = -joints  # 열 우선 저장
    ibm = accessor(inverse.astype("<f4").reshape(-1, 16), "MAT4", 5126)
    nodes = [{"name": "Musician", "children": [1, 2]}, {"name": "Body", "mesh": 0, "skin": 0}]
    for i, (name, parent, _) in enumerate(BONES):
        offset = joints[i] - (joints[INDEX[parent]] if parent else 0)
        node = {"name": name.replace(".", "_"), "translation": offset.tolist()}
        children = [j + 2 for j, b in enumerate(BONES) if b[1] == name]
        if children:
            node["children"] = children
        nodes.append(node)
    gltf = {"asset": {"version": "2.0", "generator": "make_character.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": nodes,
            "meshes": [{"name": "Body", "primitives": primitives}], "materials": materials,
            "skins": [{"joints": list(range(2, len(BONES) + 2)), "inverseBindMatrices": ibm, "skeleton": 2}],
            "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(gltf, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text
                    + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print(f"{OUT.name}: 삼각형 {count:,}개, {OUT.stat().st_size / 1e6:.1f}MB")


write()
