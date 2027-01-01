# RESONANCE (가제)

공명으로 침묵한 세계를 탐험하는 3D 감성 어드벤처. 현재 단계: **P0 기술 프로토타입 구현 완료, 플레이 테스트(검토 2) 대기**.

- 엔진: Godot 4.8 stable (일반 버전, GDScript)
- 기획서: `docs/GDD.md` / 작업 현황: `docs/TASKS.md` / 결정 기록: `docs/DECISIONS.md`

## 실행

1. Godot을 열고 **가져오기(Import)** 에서 이 폴더의 `project.godot`을 선택한다.
2. 에디터가 열리면 오른쪽 위 **▶** 버튼을 누른다 (Mac ⌘B, Windows F5).
3. 게임 화면 안쪽을 한 번 클릭한다.

| 조작 | 키 |
|---|---|
| 이동 | W A S D |
| 대시 (20% 빠르게) | 같은 방향을 빠르게 두 번 누르고 유지 |
| 시점 | 마우스 |
| 공명 | E |
| 처음부터 다시 | R |
| 마우스 커서 풀기 | ESC (화면을 클릭하면 다시 잡힘) |

## 자주 만지는 수치

씬 목록에서 노드를 고르면 오른쪽 인스펙터에 나온다.

| 바꾸고 싶은 것 | 위치 |
|---|---|
| 이동 속도 | `Player` > Walk Speed |
| 대시 속도, 두 번 누르는 간격 | `Player` > Dash Multiplier, Double Tap Time |
| 문 표면 밝기 | `Gate/Glow` > Panel Ratio |
| 마우스 감도, 상하 반전 | `CameraRig` > Mouse Sensitivity, Invert Y |
| 파동이 퍼지는 거리, 빠르기, 대기 시간 | `scenes/player/player.tscn`의 `ResonanceEmitter` |
| 대시할 때 넓어지는 시야 | `CameraRig` > Dash Fov Boost (0이면 끔) |
| 막대를 깨울 수 있는 거리와 높이 차이 | `FirstVoice` > Activation Radius, Activation Height |
| 대상의 음높이, 빛 색 | `FirstVoice` > Tone Hz, Glow Color |
| 색이 번지는 속도, 복원 후 하늘과 햇빛 | `WorldRestorer` |

## 자동 테스트

Mac 터미널에서, Godot이 응용 프로그램 폴더에 있을 때:

```bash
cd ~/RESONANCE
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --script res://tests/run_tests.gd
```

`실패 0`이면 정상이다. 화면 품질, 조작감, 소리는 이 테스트로 확인되지 않는다.

## 문제가 생기면

| 증상 | 확인할 것 |
|---|---|
| 게임 화면은 보이는데 마우스와 키보드가 모두 안 먹는다 | 게임 탭 왼쪽 첫 번째 **일시 중단** 버튼이 파랗게 켜져 있으면 눌러서 끈다. 그래도 안 되면 ■로 정지하고 ▶로 다시 실행한 뒤 게임 화면을 클릭한다 |
| E나 R이 안 먹거나 지형이 분홍색/검은색이다 | 메뉴의 **프로젝트 > 현재 프로젝트 새로고침**으로 설정을 다시 읽는다 |
| R을 눌러도 재시작되지 않는다 | 씬 목록의 `LevelController` 노드에 스크립트 아이콘이 있는지 본다. 없으면 `scripts/systems/level_controller.gd`를 끌어다 놓는다 |
| 클래스를 찾을 수 없다는 오류 | 위의 `--import`를 먼저 실행하거나 에디터를 다시 연다 |
| 커서가 사라져 창을 닫기 어렵다 | ESC를 누른다 |
| 캐릭터가 떨어진다 | 정상. 시작 지점으로 자동 복귀한다 |
