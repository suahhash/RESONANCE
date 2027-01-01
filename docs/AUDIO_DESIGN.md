# 오디오 설계

## 지금의 구성

| 레이어 | 켜지는 때 | 역할 | 임시 음원 |
|---|---|---|---|
| (바람) | 처음부터 | 침묵의 공간. 음악이 쌓일수록 작아진다 | `assets/audio/ambience/temp_silence_air.ogg` |
| `first_voice` | 첫 퍼즐 | 드문드문 놓인 피아노. 작업실의 끊긴 선율을 이어서 끝맺는다 | `assets/audio/music/temp_first_voice.ogg` |
| `low_voice` | 둘째 퍼즐 | 저음과 화음 | `assets/audio/music/temp_low_voice.ogg` |
| `high_voice` | 둘째 퍼즐 | 메아리처럼 좌우로 오가는 분산화음 | `assets/audio/music/temp_high_voice.ogg` |

세 레이어는 처음부터 소리 없이 함께 재생된다. 그래서 언제 켜도 박자가 맞는다.

## 작곡 규격

모든 음악 레이어가 아래를 똑같이 지켜야 한다.

| 항목 | 값 |
|---|---|
| 템포, 박자 | 60BPM, 4/4 |
| 길이 | 8마디 = 정확히 32.000초 |
| 조성 | D장조 (5음 D E F# A B 중심, G 가능) |
| 화음 (두 마디씩) | Dadd9 - Bm7 - Gadd9 - Asus4 |
| 형식 | 44.1kHz 또는 48kHz 스테레오 WAV. MP3는 반복할 때 틈이 생겨 쓰지 않는다 |
| 음량 | 레이어 하나의 최대값 -9dB 안팎. 셋이 겹치므로 여유를 둔다 |

게임 속 소리의 음높이와 맞춰 둔 조성이다. 첫 막대 A4(440Hz), 낮은 막대 D4(293.66Hz), 높은 막대 D5(587.33Hz), 플레이어의 공명 G3(196Hz).
템포나 조성을 바꾸고 싶으면 세 레이어를 모두 함께 바꾸고, 막대 소리도 새 조성에 맞는 음으로 바꾼다.

## 작업 자료

`tools/make_music_kit.py`를 실행하면 `build/music_kit`에 기준 클릭, 지금 레이어의 WAV, 게임 속 음, MIDI, 안내문이 만들어진다. Logic Pro에 불러와 그 위에 작업한다.

## 직접 만든 곡으로 바꾸기

1. Logic Pro에서 위 규격으로 만들고, 1마디부터 9마디 시작까지를 사이클로 잡는다.
2. 트랙을 레이어별로 솔로로 두고 각각 바운스한다(PCM, WAV). 바운스 창의 **Bounce 2nd Cycle Pass**를 켜면 울림의 꼬리가 반복 지점에 자연스럽게 이어진다. 메뉴 이름은 버전에 따라 다를 수 있다.
3. 파일을 `assets/audio/music/`에 넣는다.
4. Godot에서 `MusicDirector` 노드를 고르고, 인스펙터의 Layers에서 해당 레이어의 **Stream**에 새 파일을 끌어다 놓는다. 반복 설정은 코드가 알아서 한다.
5. 실행해서 출력 창에 길이가 다르다는 경고가 없는지 확인한다.
6. `docs/ASSET_LICENSES.md`에 출처를 적는다. 샘플이나 루프를 썼다면 그 이용 조건도 함께 적는다.

## 상호작용의 피아노

| 소리 | 음 | 파일 (`assets/audio/voices/`) | 바꾸는 곳 |
|---|---|---|---|
| 플레이어의 공명 (E) | G3 | `temp_piano_g3_resonance.ogg` | `player.tscn`의 `ResonanceEmitter` > Voice Stream |
| 첫 막대 | A4 | `temp_piano_a4_first.ogg` | `resonance_target.tscn` > Voice Stream |
| 낮은 막대 | D4 | `temp_piano_d4_low.ogg` | `LowVoice` > Voice Stream |
| 높은 막대 | D5 | `temp_piano_d5_high.ogg` | `HighVoice` > Voice Stream |

- 귀를 기울일 때(Q) 이어지는 부름은 `temp_call_a4_first`, `temp_call_d4_low`, `temp_call_d5_high.ogg`이다. 각 막대의 Call Stream에서 바꾼다. 막대와 같은 음으로, 끝과 처음이 이어지는 모노 파일로 만든다(모노라야 방향이 또렷하다). 쉬지 않고 이어지는 소리는 거슬리므로 소리 사이에 쉼을 둔다. 지금은 물방울 소리(16초 반복)다.
- 도시의 빗소리는 `ambience/temp_rain_city.ogg`(`Rain` > Sound), 물을 밟는 소리는 `footsteps/temp_step_water_1~4.ogg`이다. 구두 소리 위에 겹쳐 난다.
- 한 음씩 연주하고 잔향까지 담는다. 끝이 잘리지 않도록 마지막 1~2초는 서서히 줄인다.
- 길이는 9초 이하로 한다. 더 길면 연달아 공명할 때 앞 소리가 잘린다(동시 발음 6개 × 쿨다운 1.5초).

## 오프닝의 피아노

- `assets/audio/studio/temp_piano_phrase.ogg`: 끝맺지 못한 악구(10초). 선율은 A4 D5 B4 F#4 A4 G4 B4에서 멈추고, 와야 할 D5는 비워 둔다.
- `assets/audio/studio/temp_piano_last_note.ogg`: 마지막 한 음 A4(3.2초).
- 직접 연주한 녹음으로 바꿀 때는 `Piano` 노드 아래 `Phrase`, `LastNote`의 Stream을 바꾸고, `Piano` > Phrase Notes에 새 연주의 음 시각(초)과 MIDI 번호를 적어야 건반이 맞게 움직인다.

## 오디오 버스

`Music`, `Ambience`, `SFX`가 `Master`로 모인다. `Master`의 리미터가 소리가 겹쳐 깨지는 것을 막는다.
`Music`과 `Ambience`에는 귀를 기울일 때만 켜지는 효과(먹먹하게, 작게)가 있다. 버스 음량은 설정 화면이 쓰므로 건드리지 않는다.
