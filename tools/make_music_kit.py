"""정식 음악을 만들 때 쓸 자료를 만든다. Logic Pro 같은 작곡 프로그램에 불러와 그 위에 작업한다.

실행: python3 tools/make_music_kit.py   (numpy와 ffmpeg 필요)
결과: build/music_kit/  (용량이 커서 Git에는 올라가지 않는다)
"""
import pathlib
import struct
import subprocess

import numpy as np

import make_temp_music as song
from make_temp_studio_audio import SR
from make_temp_voices import VOICES, make as voice

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "build" / "music_kit"
TICKS = 480
NAMES = ["Dadd9", "Bm7", "Gadd9", "Asus4"]


def wav(name, track):
    """24비트 WAV. 길이를 바꾸지 않는다."""
    path = OUT / name
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "pcm_s24le", str(path)],
                   input=track.T.astype("<f4").tobytes(), check=True)
    print(f"{name}: {track.shape[1] / SR:.3f}초, 최대 {20 * np.log10(np.abs(track).max()):.1f} dB")


def click():
    track = np.zeros((2, song.N))
    t = np.arange(int(SR * .05)) / SR
    for beat in range(song.BEATS):
        f, level = (1600, .5) if beat % 4 == 0 else (1000, .28)
        track[:, beat * SR:beat * SR + len(t)] += np.sin(2 * np.pi * f * t) * np.exp(-t * 90) * level
    return track


def game_notes():
    """게임에서 음악 위에 겹쳐 울리는 음. 곡과 부딪히지 않는지 들어 보는 용도."""
    track = np.zeros((2, song.N))
    for i, name in enumerate(["g3_resonance", "a4_first", "d4_low", "d5_high"] * 2):
        x = voice(*VOICES[name])
        k = i * 4 * SR
        end = min(k + x.shape[1], song.N)
        track[:, k:end] += x[:, :end - k]
    return track


def chunk(kind, data):
    return kind + struct.pack(">I", len(data)) + data


def varlen(value):
    out = [value & 127]
    while value := value >> 7:
        out.append(value & 127 | 128)
    return bytes(reversed(out))


def midi_track(name, notes=(), channel=0, program=0, extra=()):
    """notes: (박, 음높이, 길이(박), 세기)"""
    end = song.BEATS * TICKS
    events = [(0, 0, b"\xff\x03" + varlen(len(name)) + name.encode())] + list(extra)
    if notes:
        events.append((0, 1, bytes([0xC0 | channel, program])))
    for beat, pitch, length, velocity in notes:
        on, off = round(beat * TICKS), min(round((beat + length) * TICKS), end)
        events += [(on, 3, bytes([0x90 | channel, pitch, velocity])), (off, 2, bytes([0x80 | channel, pitch, 0]))]
    data, last = b"", 0
    for when, _, body in sorted(events, key=lambda e: e[:2]):
        data += varlen(when - last) + body
        last = when
    return chunk(b"MTrk", data + varlen(end - last) + b"\xff\x2f\x00")


def write_midi():
    melody = [(0, 69), (3, 74), (5, 71), (10, 66), (12, 69), (16, 67), (19, 71), (21, 74), (25, 69), (28, 64), (30, 66)]
    starts = [b for b, _ in melody] + [song.BEATS]
    shape = [0, 2, 3, 1, 2, 0, 3, 2]
    bass, chords, arp, marks = [], [], [], []
    for i, (root, chord) in enumerate(song.CHORDS):
        bass.append((i * 8, root, 8, 70))
        chords += [(i * 8, m, 8, 58) for m in chord]
        arp += [(i * 8 + s * .5, chord[shape[s % 8]] + 12, .5, 74 if s % 4 == 0 else 54) for s in range(16) if s not in (7, 15)]
        label = NAMES[i].encode()
        marks.append((i * 8 * TICKS, 0, b"\xff\x06" + varlen(len(label)) + label))
    tempo = [(0, 0, b"\xff\x51\x03" + (1_000_000).to_bytes(3, "big")), (0, 0, b"\xff\x58\x04\x04\x02\x18\x08"), (0, 0, b"\xff\x59\x02\x02\x00")]
    tracks = [midi_track("RESONANCE 60BPM", extra=tempo + marks),
              midi_track("first_voice melody", [(b, m, n - b, 72) for (b, m), n in zip(melody, starts[1:])], 0, 0),
              midi_track("low_voice bass", bass, 1, 48), midi_track("low_voice chords", chords, 2, 48), midi_track("high_voice arpeggio", arp, 3, 46)]
    (OUT / "resonance_sketch.mid").write_bytes(chunk(b"MThd", struct.pack(">HHH", 1, len(tracks), TICKS)) + b"".join(tracks))
    print("resonance_sketch.mid: 트랙", len(tracks))


GUIDE = """RESONANCE 음악 작업 안내

[꼭 지킬 것]
- 60BPM, 4/4, 8마디. 길이는 정확히 32.000초입니다.
- D장조. 화음은 두 마디씩 Dadd9 - Bm7 - Gadd9 - Asus4.
- 파일 3개를 같은 길이로 따로 내보냅니다. WAV, 44.1kHz 또는 48kHz, 스테레오. MP3는 반복할 때 틈이 생깁니다.
- 파일 하나의 가장 큰 소리는 -9dB 안팎. 셋이 겹쳐 울리기 때문입니다.
화음이나 조성을 바꾸고 싶으면 세 파일을 모두 함께 바꾸고 알려 주세요. 막대의 음도 맞춰 바꾸겠습니다.

[만들 파일]
1. first_voice  첫 퍼즐을 풀면 들어옵니다. 비가 잦아들고 푸른 새벽이 오는 장면입니다.
   혼자 들려도 완성된 느낌이어야 합니다. 작업실에서 끊긴 선율(A4 D5 B4 F#4 A4 G4 B4 ...)을 이어받습니다.
2. low_voice    둘째 퍼즐을 풀면 들어옵니다. 저음과 화음. 비가 그치고 여명이 오는 장면입니다.
3. high_voice   둘째 퍼즐을 풀면 low_voice와 함께 들어옵니다. 높은 곳에서 반짝이는 소리입니다.
세 파일은 처음부터 소리 없이 함께 흐르다가 4초에 걸쳐 커집니다. 그래서 어느 박자에서 시작될지 알 수 없습니다.
첫 박에만 특별한 시작이 있는 곡보다, 어디서 들어와도 자연스러운 곡이 어울립니다.

[들어 있는 자료]
- resonance_sketch.mid      지금 임시 음악의 음표. 선율, 저음, 화음, 분산화음이 트랙별로 나뉘어 있습니다.
- click_60bpm_32s.wav       박자 기준. 첫 박은 높은 소리. 내보낼 때는 반드시 끄세요.
- now_first/low/high.wav    지금 게임에 들어 있는 임시 음악.
- game_notes.wav            음악 위에 겹쳐 울리는 게임 속 음(G3, A4, D4, D5를 4초마다). 곡과 어울리는지 함께 틀어 보세요.

[Logic Pro 순서]  메뉴 이름은 버전에 따라 조금 다를 수 있습니다.
1. 새 프로젝트를 만들고 템포 60, 박자 4/4, 조 D장조로 맞춥니다.
2. resonance_sketch.mid와 WAV 파일을 트랙 영역의 1마디 처음에 끌어다 놓습니다. 템포를 가져올지 물으면 가져옵니다.
3. 사이클 구간을 1마디부터 9마디 시작까지로 잡습니다.
4. 악기를 바꾸고 연주를 고치고 새로 쓰세요. MIDI는 밑그림일 뿐이니 지워도 됩니다.
5. 레이어 하나만 솔로로 두고 바운스합니다(PCM, WAVE). 바운스 창의 Bounce 2nd Cycle Pass를 켜면 끝의 울림이 처음으로 자연스럽게 이어집니다.
6. 세 번 반복해 파일 3개를 만듭니다. 이 대화에 올려 주시면 길이, 크기, 이어지는 곳을 재고 게임에 넣겠습니다.

[권리]
직접 연주하거나 만든 소리, Logic Pro에 들어 있는 악기로 만든 곡이면 됩니다.
따로 산 샘플이나 내려받은 루프를 썼다면 이름과 이용 조건을 함께 알려 주세요. 기존 곡의 선율은 쓰지 않습니다.
"""

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    wav("click_60bpm_32s.wav", click())
    for name, made in (("first", song.first_voice()), ("low", song.low_voice()), ("high", song.high_voice())):
        track, peak = made
        wav(f"now_{name}.wav", track / np.abs(track).max() * peak)
    wav("game_notes.wav", game_notes())
    write_midi()
    (OUT / "작곡_안내.txt").write_text(GUIDE, encoding="utf-8")
