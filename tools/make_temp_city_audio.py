"""물에 잠긴 도시의 빗소리와 찰박이는 발소리를 수식으로 만든다. 외부 음원을 쓰지 않는다.

실행: python3 tools/make_temp_city_audio.py   (numpy와 ffmpeg 필요)
"""
import pathlib
import subprocess

import numpy as np

from make_temp_studio_audio import SR, band_noise

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"


def save(path, track):
    path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(len(track)), "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                    "-map_metadata", "-1", str(path)], input=(track.T * 32767).astype("<i2").tobytes(), check=True)
    print(path.name, f"{track.shape[1] / SR:.2f}초, rms {20 * np.log10(np.sqrt((track ** 2).mean())):.1f} dB")


def drop(rng, f, length=.05):
    """물방울: 음이 빠르게 올라가는 짧은 울림."""
    t = np.arange(int(SR * length)) / SR
    return np.sin(2 * np.pi * (f * t + f * 5 * t ** 2)) * np.exp(-t * 90) * np.clip(t / .001, 0, 1)


def rain(rng):
    n = SR * 20
    out = []
    for _ in range(2):
        body = band_noise(n, 180, 2600)
        body /= body.std()
        hiss = band_noise(n, 2500, 7000)
        body += .28 * hiss / hiss.std()
        slow = np.fft.irfft(np.r_[0, rng.standard_normal(7) + 1j * rng.standard_normal(7), np.zeros(n // 2 - 7)], n)
        body *= 1 + .16 * slow / np.abs(slow).max()
        for _ in range(1500):
            size = rng.random() ** 4
            d = drop(rng, rng.uniform(500, 1900)) * size * 7
            np.add.at(body, (rng.integers(n) + np.arange(len(d))) % n, d)
        out.append(body)
    out = np.array(out)
    return out / np.abs(out).max() * .4


def splash(rng):
    n = int(SR * .55)
    t = np.arange(n) / SR
    slap = band_noise(n, 300, 3200) * np.exp(-t * 30) * np.clip(t / .004, 0, 1)
    spray = band_noise(n, 1500, 8000) * np.exp(-((t - .07) / .05) ** 2)
    out = slap / np.abs(slap).max() + .28 * spray / np.abs(spray).max()
    for _ in range(rng.integers(5, 9)):
        d = drop(rng, rng.uniform(380, 1300)) * rng.uniform(.1, .32)
        k = int(rng.uniform(.03, .3) * SR)
        out[k:k + len(d)] += d
    out *= np.clip((.55 - t) / .15, 0, 1)
    return (out / np.abs(out).max() * .45)[None]


if __name__ == "__main__":
    save(ROOT / "ambience" / "temp_rain_city.ogg", rain(np.random.default_rng(3)))
    for i in range(4):
        save(ROOT / "footsteps" / f"temp_step_water_{i + 1}.ogg", splash(np.random.default_rng(50 + i)))
