"""작업실 오프닝의 임시 소리를 수식으로 만든다. 외부 음원을 쓰지 않는다.

실행: python3 tools/make_temp_studio_audio.py   (numpy와 ffmpeg 필요)

피아노 악구는 일부러 끝나지 않는다. 마지막에 와야 할 D5를 비워 두었고,
첫 퍼즐 뒤에 들리는 음악(temp_first_voice)이 같은 선율을 이어서 끝맺는다.
"""
import pathlib
import subprocess

import numpy as np

SR = 44100
ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio" / "studio"
rng = np.random.default_rng(11)

# (시각, 음높이, 세기). 게임의 건반 움직임(studio_piano.gd)과 같은 시각을 쓴다.
PHRASE = [(0.0, 50, .5), (0.0, 69, .8), (0.9, 74, .7), (1.6, 71, .65), (2.6, 59, .4), (2.6, 66, .6),
          (3.4, 69, .6), (4.6, 55, .4), (4.6, 67, .5), (5.7, 71, .45)]


def piano(midi, length, velocity=0.7):
    t = np.arange(int(length * SR)) / SR
    f = 440 * 2 ** ((midi - 69) / 12)
    out = np.zeros_like(t)
    for h in range(1, 13):
        partial = f * h * np.sqrt(1 + 0.0004 * h * h)
        if partial > 12000:
            break
        level = (0.55 + 0.25 * velocity) ** (h - 1) / h ** 0.6
        decay = 0.45 + 0.28 * h * (midi / 69) ** 2
        # 현 여러 줄이 살짝 어긋나 생기는 울림.
        for detune in (-0.25, 0.3):
            out += level * np.exp(-decay * t) * np.sin(2 * np.pi * (partial + detune) * t + h)
    hammer = rng.standard_normal(len(t)) * np.exp(-t * 90)
    hammer = np.convolve(hammer, np.ones(24) / 24, "same")
    out = out * np.clip(t / 0.003, 0, 1) + hammer * 0.8
    return out * velocity * np.clip((length - t) / 1.2, 0, 1)


def band_noise(n, low, high, slope=0.5):
    """반복 경계가 없는 잡음."""
    f = np.fft.rfftfreq(n, 1 / SR)
    shape = (1 / (1 + (low / np.maximum(f, 1)) ** 4)) / (1 + (f / high) ** 4) / np.maximum(f, 50) ** slope
    return np.fft.irfft(shape * np.exp(2j * np.pi * rng.random(len(f))), n)


def rain():
    n = SR * 16
    out = []
    for _ in range(2):
        body = band_noise(n, 250, 5000)
        body /= body.std()
        for _ in range(900):
            i, size = rng.integers(n), rng.random() ** 3
            length = int(SR * 0.02)
            t = np.arange(length) / SR
            drop = np.sin(2 * np.pi * rng.uniform(900, 3200) * t) * np.exp(-t * 320) * size * 7
            np.add.at(body, (i + np.arange(length)) % n, drop)
        out.append(body)
    return np.array(out), 0.3


def clock():
    out = np.zeros(SR * 2)
    for beat, f in ((0, 2300), (1, 1750)):
        t = np.arange(int(SR * 0.09)) / SR
        tick = sum(np.sin(2 * np.pi * f * r * t) * np.exp(-t * d) for r, d in ((1, 130), (1.62, 190), (.38, 70)))
        out[beat * SR + 200: beat * SR + 200 + len(t)] += tick
    return np.array([out, out]), 0.3


def phrase():
    out = np.zeros(int(SR * 10))
    for start, midi, velocity in PHRASE:
        note = piano(midi, 4.0, velocity)
        i = int(start * SR)
        out[i:i + len(note)] += note[:len(out) - i]
    return np.array([out, np.roll(out, 30)]), 0.6


def last_note():
    note = piano(69, 3.2, 0.9)
    return np.array([note, np.roll(note, 30)]), 0.6


def paper():
    n = int(SR * 0.8)
    t = np.arange(n) / SR
    grain = np.repeat(rng.random(n // 300 + 1), 300)[:n] ** 3
    noise = band_noise(n, 1500, 9000, 0.1)
    return np.array([noise * grain * np.exp(-t * 3) * np.clip(t / .03, 0, 1)] * 2), 0.25


def wood():
    n = int(SR * 0.9)
    t = np.arange(n) / SR
    pitch = 150 + 60 * np.sin(2 * np.pi * 1.3 * t)
    creak = np.sign(np.sin(2 * np.pi * np.cumsum(pitch / 4) / SR)) * np.sin(2 * np.pi * np.cumsum(pitch * 3) / SR)
    creak = np.convolve(creak, np.ones(20) / 20, "same")
    return np.array([creak * np.sin(np.pi * t / .9) ** 2] * 2), 0.14


if __name__ == "__main__":
    ROOT.mkdir(parents=True, exist_ok=True)
    for name, (track, peak) in {
            "rain": rain(), "clock": clock(), "piano_phrase": phrase(), "piano_last_note": last_note(),
            "paper": paper(), "wood": wood()}.items():
        track = track / np.abs(track).max() * peak
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-",
             "-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1", str(ROOT / f"temp_{name}.ogg")],
            input=(track.T * 32767).astype("<i2").tobytes(), check=True)
        print(f"temp_{name}.ogg: {track.shape[1] / SR:.2f}초, peak {peak}, rms {20*np.log10(np.sqrt((track**2).mean())):.1f} dB, 끝 {np.abs(track[:, -50:]).max():.4f}")
