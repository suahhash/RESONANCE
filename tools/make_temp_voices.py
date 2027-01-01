"""막대와 공명의 임시 피아노 소리를 수식으로 만든다. 외부 음원을 쓰지 않는다.

실행: python3 tools/make_temp_voices.py   (numpy와 ffmpeg 필요)

작업실 피아노와 같은 음색에 넓은 공간의 잔향을 더했다.
작업실에서 누른 마지막 A4가 첫 막대에서 같은 음으로 되돌아온다.
"""
import pathlib
import subprocess

import numpy as np

from make_temp_studio_audio import SR, piano

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio" / "voices"
LENGTH = 5.0

# 이름: (MIDI 음높이, 세기, 잔향 비율, 최대값)
VOICES = {
    "a4_first": (69, 0.75, 0.30, 0.6),
    "d4_low": (62, 0.75, 0.30, 0.6),
    "d5_high": (74, 0.70, 0.32, 0.55),
    # 플레이어의 공명은 더 낮고 부드럽게. 대답하는 막대 소리를 가리지 않는다.
    "g3_resonance": (55, 0.35, 0.40, 0.45),
}


def reverb(dry, wet, seconds=2.6, seed=3):
    """서서히 어두워지는 잔향. 좌우를 다르게 만들어 공간을 넓힌다."""
    rng = np.random.default_rng(seed)
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = []
    for _ in range(2):
        tail = rng.standard_normal(n) * np.exp(-t * 6.9 / seconds) * np.clip(t / 0.02, 0, 1)
        f = np.fft.rfftfreq(n, 1 / SR)
        tail = np.fft.irfft(np.fft.rfft(tail) / (1 + (f / 2600) ** 2), n)
        size = len(dry) + n
        mixed = np.fft.irfft(np.fft.rfft(dry, size) * np.fft.rfft(tail, size), size)[:len(dry)]
        out.append(dry * (1 - wet) + mixed / np.abs(mixed).max() * np.abs(dry).max() * wet)
    return np.array(out)


def make(midi, velocity, wet, peak):
    dry = piano(midi, LENGTH, velocity)
    track = reverb(dry, wet)
    t = np.arange(track.shape[1]) / SR
    # 마지막 2초 동안 완전히 사라지게 해서 끊긴 느낌이 나지 않게 한다.
    track *= np.cos(np.clip((t - (LENGTH - 2)) / 2, 0, 1) * np.pi / 2) ** 2
    return track / np.abs(track).max() * peak


if __name__ == "__main__":
    ROOT.mkdir(parents=True, exist_ok=True)
    for name, settings in VOICES.items():
        track = make(*settings)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-",
             "-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1", str(ROOT / f"temp_piano_{name}.ogg")],
            input=(track.T * 32767).astype("<i2").tobytes(), check=True)
        level = 20 * np.log10(np.sqrt((track[:, :SR] ** 2).mean()))
        end = np.abs(track[:, -SR // 10:]).max() / np.abs(track).max() * 100
        print(f"temp_piano_{name}.ogg: {LENGTH}초, 첫 1초 {level:.1f} dB, 마지막 0.1초 {end:.3f}%")
