#!/usr/bin/env python3
"""디렉터가 Logic Pro에서 내보낸 음원을 게임에서 끊김 없이 반복되게 준비한다.

쓰는 법: python3 tools/prepare_music.py <음원 폴더>   (numpy, soundfile, ffmpeg 필요)
폴더 안에서 이름이 01_piano, 02_bass, 03_string, 04_bell, piano_origin 으로 끝나는 WAV를 찾는다.
원본은 고치지 않는다.

1. 길이를 정확히 32.000초(60BPM, 8마디)로 맞춘다. 짧으면 쉼으로 채우고, 길면 넘친 여운을 처음에 겹친다.
2. 울리는 도중에 잘린 소리는 마지막 화음의 잔향을 만들어 반복 지점 너머로 이어 준다.
3. 독주 피아노 전체를 타이틀 음악으로, 앞부분을 잘라 작업실의 '끝맺지 못한 악구'로 만든다.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parent.parent / "assets" / "audio"
LOOP = 32.0
LAYERS = ["01_piano", "02_bass", "03_string", "04_bell"]
PHRASE_END = 7.9        # 다음 악구는 8.0초에 시작한다.
CUT = 0.45              # 잘린 끝을 잔향으로 넘겨주는 시간(초)


def level(x):
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)


def ring_out(x, rate):
    """마지막 화음이 방 안에서 사라지는 소리. 좌우가 다른 잡음과 합성곱해 만든다."""
    rng = np.random.default_rng(7)
    source = x[-int(2.6 * rate):]
    n = int(2.6 * rate)
    t = np.arange(n) / rate
    tail = np.zeros((len(source) + n, 2))
    for side in range(2):
        noise = rng.standard_normal(n) * np.exp(-t * 6.91 / 2.4)
        # 높은 소리가 먼저 사라진다.
        size = 1 << int(np.ceil(np.log2(len(source) + n)))
        spectrum = np.fft.rfft(noise, size) / (1 + (np.fft.rfftfreq(size, 1 / rate) / 2600) ** 2)
        tail[:, side] = np.fft.irfft(np.fft.rfft(source[:, side], size) * spectrum, size)[: len(tail)]
    k = int(CUT * rate)
    at = len(source)
    near = tail[at - k:at]
    tail *= 10 ** ((level(x[-k:]) - level(near)) / 20)
    return tail[at - k:]


def make_loop(x, rate):
    size = int(round(LOOP * rate))
    out = np.zeros((size, 2))
    cut_off = len(x) < size and level(x[-int(0.05 * rate):]) > -50
    if cut_off:
        k = int(CUT * rate)
        ramp = np.linspace(0, np.pi / 2, k)[:, None]
        tail = ring_out(x, rate)
        start = len(x) - k
        x = x.copy()
        x[-k:] *= np.cos(ramp)
        tail[:k] *= np.sin(ramp)
        m = int(0.3 * rate)
        tail[-m:] *= np.linspace(1, 0, m)[:, None]
        where = (start + np.arange(len(tail))) % size
        np.add.at(out, where, tail)
    np.add.at(out, np.arange(len(x)) % size, x)
    return out, cut_off


def save(x, rate, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    peak = np.abs(x).max()
    if peak > 0.98:
        x = x * 0.98 / peak
    with tempfile.NamedTemporaryFile(suffix=".wav") as file:
        sf.write(file.name, x, rate, subtype="PCM_24")
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", file.name, "-map_metadata", "-1",
                        "-c:a", "libvorbis", "-q:a", "7", str(path)], check=True)


def main():
    folder = Path(sys.argv[1])
    find = lambda name: next(folder.glob(f"*{name}.wav"))
    for name in LAYERS:
        x, rate = sf.read(find(name), always_2d=True)
        out, cut_off = make_loop(x, rate)
        save(out, rate, ROOT / "music" / f"{name}.ogg")
        print(f"{name}: {len(x) / rate:.3f}초 -> {len(out) / rate:.3f}초" + (" (끝이 잘려 있어 잔향을 이음)" if cut_off else ""))
    x, rate = sf.read(find("piano_origin"), always_2d=True)
    out, _ = make_loop(x, rate)
    save(out, rate, ROOT / "music" / "title_piano.ogg")
    print(f"title_piano: {len(out) / rate:.3f}초")
    x = x[: int(PHRASE_END * rate)].copy()
    fade = int(1.4 * rate)
    x[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade))[:, None] ** 2
    save(x, rate, ROOT / "studio" / "piano_phrase.ogg")
    print(f"piano_phrase: {PHRASE_END}초")


if __name__ == "__main__":
    main()
