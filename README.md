# RESONANCE (가제)

공명으로 침묵한 세계를 탐험하는 3D 감성 어드벤처. 현재 단계: **P0 기술 프로토타입, T2(이동과 카메라)까지**.

- 엔진: Godot 4.8 stable (일반 버전, GDScript)
- 기획서: `docs/GDD.md` / 작업 현황: `docs/TASKS.md` / 결정 기록: `docs/DECISIONS.md`

## 실행

1. Godot을 열고 **가져오기(Import)** 에서 이 폴더의 `project.godot`을 선택한다.
2. 에디터가 열리면 **F5**(Mac은 **⌘B**) 또는 오른쪽 위 ▶ 버튼을 누른다.

| 조작 | 키 |
|---|---|
| 이동 | W A S D |
| 시점 | 마우스 |
| 마우스 커서 풀기 | ESC (화면을 클릭하면 다시 잡힘) |

## 자동 테스트

Mac 터미널에서, Godot이 응용 프로그램 폴더에 있을 때:

```bash
cd ~/RESONANCE
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --script res://tests/run_tests.gd
```

마지막 줄이 `실패 0`이면 정상이다. 화면 품질, 조작감, 소리는 이 테스트로 확인되지 않는다.

## 문제가 생기면

| 증상 | 확인할 것 |
|---|---|
| `CameraRig`, `PlayerController`를 찾을 수 없다는 오류 | 위의 `--import`를 먼저 실행하거나 에디터를 한 번 연다 |
| 게임 화면은 보이는데 마우스와 키보드가 모두 안 먹는다 | 게임 탭 왼쪽 첫 번째 **일시 중단** 버튼이 파랗게 켜져 있으면 눌러서 끈다. 그래도 안 되면 ■로 정지하고 ▶로 다시 실행한 뒤 게임 화면을 클릭한다 |
| 커서가 사라져 창을 닫기 어렵다 | ESC를 누른다 |
| 프로젝트를 열 때 버전 경고가 뜬다 | Godot 4.8인지 확인한다 |
| 캐릭터가 떨어진다 | 정상. 시작 지점으로 자동 복귀한다 |
