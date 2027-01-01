"""구두 발소리를 수식으로 만든다. 외부 음원을 쓰지 않는다.

실행: python3 tools/make_temp_footsteps.py   (numpy와 ffmpeg 필요)

구두 한 걸음은 딱딱한 뒷굽이 먼저 닿는 "또" 와 앞창이 뒤따르는 "각" 두 소리로 이루어진다.
바닥마다 네 가지를 만들어 번갈아 쓰면 기계처럼 반복되는 느낌이 사라진다.
"""
import pathlib
import subprocess

import numpy as np

from make_temp_studio_audio import SR
from make_temp_voices import reverb

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio" / "footsteps"


def knock(rng, modes, length, click, thump):
    """바닥과 굽이 부딪혀 울리는 짧은 소리. modes: (진동수, 크기, 감쇠)"""
    t = np.arange(int(length * SR)) / SR
    out = np.zeros_like(t)
    for f, level, decay in modes:
        f = f * rng.uniform(.94, 1.06)
        out += level * rng.uniform(.8, 1.2) * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.3)) * np.exp(-t * decay)
    noise = rng.standard_normal(len(t))
    noise -= np.convolve(noise, np.ones(9) / 9, "same")
    out += click * noise * np.exp(-t * 420)
    out += thump[1] * np.sin(2 * np.pi * thump[0] * t * (1 - .8 * t)) * np.exp(-t * thump[2])
    return out * np.clip(t / .0008, 0, 1)


SURFACES = {
    # 작업실의 오래된 나무 바닥: 낮고 둥글게 울린다.
    "wood": dict(heel=[(196, .55, 34), (335, .40, 46), (610, .22, 70), (1250, .12, 120)], toe=[(260, .30, 50), (480, .22, 70), (1500, .07, 160)],
                 click=.16, thump=(88, .55, 26), gap=.085, wet=.10, room=.7, length=.7),
    # 침묵의 공간의 돌바닥: 또렷하고 텅 빈 곳에 오래 남는다.
    "stone": dict(heel=[(420, .22, 70), (1180, .34, 95), (2150, .26, 130), (3600, .12, 190)], toe=[(700, .14, 90), (1750, .18, 140), (3100, .09, 210)],
                  click=.34, thump=(105, .34, 42), gap=.075, wet=.34, room=2.0, length=1.9),
}

if __name__ == "__main__":
    ROOT.mkdir(parents=True, exist_ok=True)
    for name, s in SURFACES.items():
        for i in range(4):
            rng = np.random.default_rng(100 + i)
            dry = np.zeros(int(s["length"] * SR))
            for at, modes, gain in ((0, s["heel"], 1), (s["gap"] * rng.uniform(.9, 1.15), s["toe"], rng.uniform(.5, .7))):
                hit = knock(rng, modes, .3, s["click"] * gain, (s["thump"][0], s["thump"][1] * gain, s["thump"][2])) * gain
                k = int(at * SR)
                dry[k:k + len(hit)] += hit
            track = reverb(dry, s["wet"], s["room"], 40 + i)
            tail = np.clip((s["length"] - np.arange(len(dry)) / SR) / (s["length"] * .4), 0, 1)
            track = track * tail / np.abs(track).max() * .5
            path = ROOT / f"temp_step_{name}_{i + 1}.ogg"
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                            "-map_metadata", "-1", str(path)], input=(track.T * 32767).astype("<i2").tobytes(), check=True)
        print(f"{name}: 4개, {s['length']}초")
