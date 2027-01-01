"""개발용 임시 음악을 수식으로 만든다. 외부 음원, 샘플, 기존 곡의 멜로디를 쓰지 않는다.

실행: python3 tools/make_temp_music.py   (numpy와 ffmpeg 필요)
결과: assets/audio/ 아래의 temp_*.ogg

규격: 60BPM, 4/4, 8마디 = 정확히 32초, 44.1kHz 스테레오, D장조 5음(D E F# A B + G)
끝에서 울리던 소리의 꼬리는 처음으로 이어 붙여 반복 지점이 들리지 않게 한다.
"""
import pathlib
import subprocess

import numpy as np

from make_temp_studio_audio import piano

SR = 44100
BEATS = 32
N = SR * BEATS  # 60BPM이라 1박 = 1초
ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(7)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def add(track, beat, sound, gain=1.0, pan=0.0):
    """소리를 놓는다. 끝을 넘어간 꼬리는 처음으로 돌아간다. pan: -1 왼쪽, 1 오른쪽"""
    index = (int(beat * SR) + np.arange(len(sound))) % N
    angle = (pan + 1) * np.pi / 4
    np.add.at(track[0], index, sound * gain * np.cos(angle))
    np.add.at(track[1], index, sound * gain * np.sin(angle))


def env(length, attack, release):
    t = np.arange(int(length * SR)) / SR
    return t, np.clip(t / attack, 0, 1) * np.clip((length - t) / release, 0, 1)


def pad(midi, length, bright=0.5):
    """천천히 피어나는 현악 같은 소리. 살짝 어긋난 세 음을 겹친다."""
    t, e = env(length, length * 0.35, length * 0.4)
    out = np.zeros_like(t)
    for cents in (-5, 0, 6):
        f = hz(midi + cents / 100)
        phase = rng.uniform(0, 2 * np.pi)
        for h in range(1, 6):
            out += np.sin(2 * np.pi * f * h * t + phase * h) * bright ** (h - 1) / h
    return e * out / 3


def soft_pluck(midi, length=2.4):
    t, e = env(length, 0.02, 0.3)
    f = hz(midi)
    return e * (np.sin(2 * np.pi * f * t) + .25 * np.sin(4 * np.pi * f * t)) * np.exp(-2.2 * t)


def blank():
    return np.zeros((2, N))


# 화음: 두 마디(8박)마다 Dadd9 - Bm7 - Gadd9 - Asus4
CHORDS = [(38, [57, 62, 64, 66]), (35, [57, 59, 62, 66]), (43, [57, 59, 62, 67]), (45, [57, 59, 62, 64])]


def first_voice():
    """첫 퍼즐: 드문드문 놓인 피아노. 작업실에서 끝맺지 못한 선율을 이어 마지막 D5까지 간다."""
    track = blank()
    notes = [(0, 69), (3, 74), (5, 71), (10, 66), (12, 69), (16, 67), (19, 71), (21, 74), (25, 69), (28, 64), (30, 66)]
    for i, (beat, midi) in enumerate(notes):
        add(track, beat, piano(midi, 6.0, 0.5), 0.9, 0.25 * (-1) ** i)
    return track, 0.4


def low_voice():
    """둘째 퍼즐의 낮은 소리: 저음과 화음."""
    track = blank()
    for i, (root, chord) in enumerate(CHORDS):
        add(track, i * 8 - 1, pad(root, 11, 0.45), 1.1)
        for k, midi in enumerate(chord):
            add(track, i * 8 - 1, pad(midi, 11, 0.35), 0.45, (k - 1.5) * 0.4)
    return track, 0.36


def high_voice():
    """둘째 퍼즐의 높은 소리: 메아리가 좌우로 오가는 잔잔한 분산화음."""
    track = blank()
    shape = [0, 2, 3, 1, 2, 0, 3, 2]
    for i, (_, chord) in enumerate(CHORDS):
        for step in range(16):
            if step in (7, 15):
                continue
            midi = chord[shape[step % 8]] + 12
            accent = 1.0 if step % 4 == 0 else 0.7
            beat = i * 8 + step * 0.5
            for echo in range(3):
                add(track, beat + echo * 0.75, soft_pluck(midi), accent * 0.4 ** echo, 0.5 * (-1) ** (step + echo))
    return track, 0.26


def silence_air():
    """침묵의 공간: 멀리서 부는 바람. 반복 경계가 없도록 주파수 영역에서 만든다."""
    freqs = np.fft.rfftfreq(N, 1 / SR)
    shape = np.where(freqs > 30, 1 / np.maximum(freqs, 30) ** 0.9, 0) * np.exp(-freqs / 1400)
    swell = 0.65 + 0.35 * np.sin(2 * np.pi * np.arange(N) / N * 3)
    track = []
    for _ in range(2):
        spectrum = shape * np.exp(2j * np.pi * rng.random(len(freqs)))
        track.append(np.fft.irfft(spectrum, N) * swell)
    return np.array(track), 0.2


def save(path, made):
    track, peak = made
    track = track / np.abs(track).max() * peak
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = (track.T * 32767).astype("<i2").tobytes()
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-",
         "-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1", str(path)],
        input=pcm, check=True)
    return track


if __name__ == "__main__":
    layers = {
        "music/temp_first_voice.ogg": first_voice(),
        "music/temp_low_voice.ogg": low_voice(),
        "music/temp_high_voice.ogg": high_voice(),
        "ambience/temp_silence_air.ogg": silence_air(),
    }
    total = np.zeros((2, N))
    for name, made in layers.items():
        track = save(ROOT / name, made)
        total += track
        seam = np.abs(track[:, 0] - track[:, -1]).max()
        print(f"{name}: peak {np.abs(track).max():.2f}, rms {20*np.log10(np.sqrt((track**2).mean())):.1f} dB, 반복 지점 차이 {seam:.4f}")
    print(f"모두 합친 최대값: {np.abs(total).max():.2f} (1.0을 넘으면 깨진다)")
