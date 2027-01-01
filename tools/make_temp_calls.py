"""청취(Q) 때 잠든 막대가 부르는 소리를 수식으로 만든다. 외부 음원을 쓰지 않는다.

실행: python3 tools/make_temp_calls.py   (numpy와 ffmpeg 필요)

유리잔을 문지르는 듯 이어지는 음이다. 모든 진동수를 길이의 정수배로 맞춰 반복 지점에 틈이 없다.
방향이 또렷하게 들리도록 모노로 만든다.
"""
import pathlib
import subprocess

import numpy as np

SR = 44100
LENGTH = 8.0
ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio" / "voices"
# 이름: (막대의 음, 한 번 숨 쉬는 횟수/8초). 낮은 소리는 느리게, 높은 소리는 빠르게 일렁인다.
CALLS = {"d4_low": (293.66, 4), "a4_first": (440.0, 6), "d5_high": (587.33, 9)}


def snap(f):
    return round(f * LENGTH) / LENGTH


if __name__ == "__main__":
    t = np.arange(int(SR * LENGTH)) / SR
    for name, (base, swells) in CALLS.items():
        rng = np.random.default_rng(int(base))
        out = np.zeros_like(t)
        for k, level in ((.5, .16), (1, 1.0), (2, .22), (3, .10), (4, .035), (5, .02)):
            for detune in (-.35, 0, .4):
                out += level / 3 * np.sin(2 * np.pi * snap(base * k + detune) * t + rng.uniform(0, 6.28))
        out *= .68 + .32 * np.sin(2 * np.pi * swells / LENGTH * t)
        # 숨결 같은 옅은 바람. 주파수 영역에서 만들어 반복 지점이 이어진다.
        freq = np.fft.rfftfreq(len(t), 1 / SR)
        shape = np.exp(-((np.log2(np.maximum(freq, 1)) - np.log2(base * 2)) / .35) ** 2)
        air = np.fft.irfft(shape * np.exp(1j * rng.uniform(0, 6.28, len(freq))), len(t))
        out = out / np.abs(out).max() + .05 * air / np.abs(air).max()
        out *= .5 / np.abs(out).max()
        path = ROOT / f"temp_call_{name}.ogg"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                        "-map_metadata", "-1", str(path)], input=(out * 32767).astype("<i2").tobytes(), check=True)
        print(name, "이음매", abs(out[0] - out[-1]).round(4))
