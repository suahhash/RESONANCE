"""청취(Q) 때 잠든 막대가 부르는 소리를 수식으로 만든다. 외부 음원을 쓰지 않는다.

실행: python3 tools/make_temp_calls.py [drops|piano|strings] [저장할 폴더]   (numpy와 ffmpeg 필요)

디렉터가 물방울(drops)을 골랐다. 나머지 둘은 후보로 남겨 둔다.

세 가지 모두 소리 사이에 쉼이 있다. 처음 만든 것은 쉬지 않고 이어지는 전자음이라 거슬렸다.
방향이 또렷하게 들리도록 모노로 만들고, 꼬리를 앞으로 감아 반복 지점에 틈이 없게 한다.
"""
import pathlib
import subprocess
import sys

import numpy as np

from make_temp_studio_audio import SR, piano
from make_temp_voices import reverb

LENGTH = 16.0
ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio" / "voices"
# 이름: (MIDI 음높이, 16초 동안 부르는 횟수). 낮은 막대는 느리게, 높은 막대는 자주 부른다.
CALLS = {"d4_low": (62, 4), "a4_first": (69, 5), "d5_high": (74, 6)}
# 귀를 기울이는 동안 소리가 서서히 커지므로, 첫 음이 묻히지 않게 조금 늦게 시작한다.
FIRST = .35


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def dark(x, cutoff):
    """높은 소리를 부드럽게 깎는다."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / cutoff) ** 4), len(x))


def piano_call(midi, rng, loud, gap):
    """멀리 열린 창에서 들려오는 것 같은, 아주 여리게 친 피아노 한 음."""
    x = piano(midi, 4.5, .22)
    t = np.arange(len(x)) / SR
    x = dark(x, 900) * np.clip(t / .03, 0, 1) ** 2
    return x / np.abs(x).max() * loud


def strings_call(midi, rng, loud, gap):
    """활로 천천히 한 번 긋는 첼로. 막대의 음보다 한 옥타브 낮다."""
    bow_time = min(2.9, gap * .66)   # 다음 음까지 숨 쉴 틈을 남긴다
    t = np.arange(int(SR * 3.6)) / SR
    shape = np.sin(np.pi * np.clip(t / bow_time, 0, 1) ** .75) ** 1.6
    f = hz(midi - 12)
    drift = 1 + .0022 * np.sin(2 * np.pi * 4.6 * t) * np.clip(t - .7, 0, 1)
    phase = 2 * np.pi * np.cumsum(f * drift) / SR
    x = sum(np.sin(k * phase + rng.uniform(0, 6.28)) / k ** 1.5 * np.exp(-((k * f) / 1500) ** 2) for k in range(1, 12))
    bow = dark(rng.standard_normal(len(t)), 700)
    x = x + .05 * bow / bow.std()
    x = dark(x, 1100) * shape
    return x / np.abs(x).max() * loud


def drops_call(midi, rng, loud, gap):
    """물 위에 떨어진 한 방울이 음이 되어, 작은 메아리 둘을 남긴다."""
    f = hz(midi)
    out = np.zeros(int(SR * 2.8))
    for at, level in ((0, 1), (.42, .38), (.84, .15)):
        t = np.arange(int(SR * 1.5)) / SR
        bend = f * (1 - .10 * np.exp(-t * 55))   # 떨어지는 순간 음이 살짝 올라간다
        note = np.sin(2 * np.pi * np.cumsum(bend) / SR) * np.exp(-t * 4.2)
        note += .16 * np.sin(2 * np.pi * np.cumsum(bend * 3.0) / SR) * np.exp(-t * 16)
        note *= np.clip(t / .006, 0, 1)
        k = int(at * SR)
        out[k:k + len(t)] += note[:len(out) - k] * level
    return dark(out, 1800) / np.abs(out).max() * loud


# 부르는 소리, 잔향의 비율과 길이, 크기
KINDS = {"piano": (piano_call, .38, 2.6, .16), "strings": (strings_call, .24, 1.8, .13), "drops": (drops_call, .42, 2.8, .20)}


def make(kind, midi, times):
    call, wet, room, size = KINDS[kind]
    rng = np.random.default_rng(midi)
    n = int(SR * LENGTH)
    dry = np.zeros(n * 2)
    for i in range(times):
        # 사람이 부르는 것처럼 때와 세기가 조금씩 다르다.
        at = FIRST + i * LENGTH / times + (rng.uniform(-.12, .12) if i else 0)
        x = call(midi, rng, 1.0 if i % 2 == 0 else .72, LENGTH / times)
        k = int(at * SR)
        dry[k:k + len(x)] += x
    full = reverb(dry, wet, room, midi)[0]
    loop = full[:n] + full[n:]   # 끝을 넘어간 꼬리를 앞에 더한다
    # 귀에 들리는 크기를 비슷하게 맞춘다.
    voiced = loop[np.abs(loop) > np.abs(loop).max() * .1]
    loop = loop / np.sqrt((voiced ** 2).mean()) * size
    return loop * min(1, .6 / np.abs(loop).max())


if __name__ == "__main__":
    kind = sys.argv[1] if len(sys.argv) > 1 else "drops"
    folder = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT
    folder.mkdir(parents=True, exist_ok=True)
    for name, (midi, times) in CALLS.items():
        loop = make(kind, midi, times)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                        "-map_metadata", "-1", str(folder / f"temp_call_{name}.ogg")], input=(loop * 32767).astype("<i2").tobytes(), check=True)
