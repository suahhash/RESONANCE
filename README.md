# RESONANCE (가제)

공명으로 침묵한 세계를 탐험하는 3D 감성 어드벤처. 현재 단계: **P0 구현 완료(플레이 테스트 대기), P1 데모가 타이틀부터 종료 화면까지 이어짐**.

- 엔진: Godot 4.8 stable (일반 버전, GDScript)
- 플레이 테스트 방법: `docs/PLAYTEST.md`
- 음악 규격과 교체 방법: `docs/AUDIO_DESIGN.md`
- 아트 디렉션과 필름 효과 조절: `docs/ART_DIRECTION.md`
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
| 살펴보기와 돌아가기, 연주하기 (작업실) | F |
| 오프닝 건너뛰기 | Enter 길게 누르기 |
| 귀 기울이기 | Q 누르고 있기 |
| 공명 | E |
| 처음부터 다시 | R |
| 일시정지, 설정 | ESC |
| 메뉴 | 마우스, 또는 방향키와 Enter |

## 플레이 순서

0. 작업실을 둘러보고 피아노를 두 번 연주하면 침묵의 공간으로 넘어간다.
1. 왼쪽 단상에 올라가 막대 가까이에서 공명하면 첫 통로가 열린다.
2. 통로 너머에는 바닥의 홈으로 이어진 두 막대가 있다. 공명하면 먼저 울린 쪽부터 빛이 뻗는다.
3. 두 빛이 만나는 자리가 가운데 고리 안이면 이어지고 두 번째 통로가 열린다. 어긋났다면 빛이 짧은 쪽으로 다가간다.
4. 두 번째 통로를 지나면 종료 화면이 나온다.

오프닝 없이 바로 시작하려면 `scenes/levels/p0_test.tscn`을 연 상태에서 **현재 씬 실행**(Mac ⌘R, Windows F6)을 누른다.

## 실행 파일 만들기

완성된 파일은 `build` 폴더에 있다(용량이 커서 Git에는 올라가지 않는다). 다른 사람에게는 이 파일만 주면 되고, Godot은 필요 없다.

- Mac: `RESONANCE_mac.zip`을 풀고 `RESONANCE`를 연다. 다른 Mac에서 "확인할 수 없는 개발자"라고 막으면 **시스템 설정 > 개인정보 보호 및 보안** 아래쪽의 **그래도 열기**를 누른다. Apple 공증을 받지 않아서 그렇다.
- Windows(64비트): `RESONANCE_windows.zip`을 풀고 `RESONANCE.exe`를 연다. 파란 경고가 나오면 **추가 정보 > 실행**을 누른다.

게임을 고친 뒤 직접 만들려면 **에디터 > 내보내기 템플릿 관리**에서 템플릿을 받고(약 1.3GB, 한 번만), **프로젝트 > 내보내기**에서 macOS나 Windows를 골라 **프로젝트 내보내기**를 누른다. 설정은 `export_presets.cfg`에 있다.

## 자주 만지는 수치

씬 목록에서 노드를 고르면 오른쪽 인스펙터에 나온다.

| 바꾸고 싶은 것 | 위치 |
|---|---|
| 이동 속도 | `Player` > Walk Speed |
| 대시 속도, 두 번 누르는 간격 | `Player` > Dash Multiplier, Double Tap Time |
| 문 표면 밝기 | `Gate/Glow` > Panel Ratio |
| 구부정한 정도, 보폭, 뛸 때 뜨는 높이 | `player.tscn`의 `Musician` > Slump, Stride, Bounce |
| 퍼즐을 풀 때마다 자세가 펴지는 정도와 시간 | `PostureDirector` > Slump Steps, Rise Time |
| 귀를 기울일 때의 속도, 음악이 물러나는 정도 | `player.tscn`의 `Listening` > Move Ratio, Duck Db |
| 막대가 부르는 소리, 물결 간격, 부르기 시작하는 때 | `FirstVoice` > Call Stream, Call Spacing, Heard After |
| 구두 소리 크기 | `player.tscn`의 `Footsteps` > Soft, Hard Volume Db |
| 마우스 감도, 상하 반전 | `CameraRig` > Mouse Sensitivity, Invert Y |
| 파동이 퍼지는 거리, 빠르기, 대기 시간 | `scenes/player/player.tscn`의 `ResonanceEmitter` |
| 대시할 때 넓어지는 시야 | `CameraRig` > Dash Fov Boost (0이면 끔) |
| 막대를 깨울 수 있는 거리와 높이 차이 | `FirstVoice` > Activation Radius, Activation Height |
| 두 번째 퍼즐의 난이도 | `Link` > Tolerance (클수록 쉽고 고리도 커진다) |
| 음악이 커지는 시간, 레이어별 음량 | `MusicDirector` > Fade Time, Layers |
| 침묵의 바람 소리 크기 | `MusicDirector` > Ambience Volume Db |
| 타이틀: 고개 숙인 정도, 고개를 드는 시간, 어두워지기까지의 시간 | `title.tscn`의 `Musician` > Bow, `Title` > Raise Time, Fade Delay |
| 작업실로 들어갈 때의 암전 | `studio.tscn`의 `OpeningDirector` > Black Time, Reveal Time |
| 필름 입자, 번짐, 할레이션, 색의 세기 | 각 장면의 `FilmLook` > Strength. 챕터별 값은 `resources/film` |
| 작업실 창밖에 켜진 창문의 비율과 자리 | `scenes/story/window_view.tscn`의 `Windows` > Start Ratio, Start Seed |
| 오프닝의 길이와 속도 | `studio.tscn`의 `OpeningDirector` > Timing |
| E를 누를 때 답하는 창문의 수, 밝기, 켜지고 꺼지는 시간 | `WindowEcho` > Count, Peak, Rise Time, Fall Time |
| 비의 세기(처음, 첫 복원 뒤, 둘째 뒤), 빗소리 크기 | `Rain` > Stages, Full Volume Db |
| 한밤중의 밝기 | `WorldEnvironment` > Environment > Ambient Light > Energy |
| 새벽과 여명의 색 | `WorldRestorer`, `WorldRestorer2` > Restoration |
| 복원된 뒤 불이 켜지는 창문의 비율 | `city.tscn`의 `Windows` > Lit Ratio |
| 건물과 소품의 위치 | `scenes/world/city.tscn`. 부딪히는 상자는 `Solid` 아래에 같은 이름으로 있으니 함께 옮긴다 |
| 막대의 소리, 빛 색 | `FirstVoice` > Voice Stream, Glow Color |
| 색이 번지는 속도, 복원 후 하늘과 햇빛 | `WorldRestorer` |

## 자동 테스트

Mac 터미널에서, Godot이 응용 프로그램 폴더에 있을 때:

```bash
cd ~/RESONANCE
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT" --headless --path . --import
"$GODOT" --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd
```

`실패 0`이면 정상이다. 화면 품질, 조작감, 소리는 이 테스트로 확인되지 않는다.

## 문제가 생기면

| 증상 | 확인할 것 |
|---|---|
| 화면이 버벅인다 | 설정에서 **초당 화면 수 표시**를 켜서 확인하고, **물에 비친 모습**과 **필름 효과**를 끈다 |
| 도시가 통째로 안 보인다 | **프로젝트 > 현재 프로젝트 새로고침**을 한다. 그래도 안 되면 에디터를 닫았다 연다 |
| 게임 화면은 보이는데 마우스와 키보드가 모두 안 먹는다 | 게임 탭 왼쪽 첫 번째 **일시 중단** 버튼이 파랗게 켜져 있으면 눌러서 끈다. 그래도 안 되면 ■로 정지하고 ▶로 다시 실행한 뒤 게임 화면을 클릭한다 |
| E, R, Q가 안 먹거나 지형이 분홍색/검은색이다 | 메뉴의 **프로젝트 > 현재 프로젝트 새로고침**으로 설정을 다시 읽는다 |
| R을 눌러도 재시작되지 않는다 | 씬 목록의 `LevelController` 노드에 스크립트 아이콘이 있는지 본다. 없으면 `scripts/systems/level_controller.gd`를 끌어다 놓는다 |
| 클래스를 찾을 수 없다는 오류 | 위의 `--import`를 먼저 실행하거나 에디터를 다시 연다 |
| 커서가 사라져 창을 닫기 어렵다 | ESC를 누르면 일시정지되고 커서가 나온다 |
| 전체 화면이 안 된다 | 에디터의 게임 탭 안에서는 바뀌지 않는다. 게임 탭의 창 분리 설정으로 따로 실행하거나 빌드한 게임에서 확인한다 |
| 설정이 이상하다 | 설정 화면의 **기본값으로**를 누른다 |
| 캐릭터가 떨어진다 | 정상. 시작 지점으로 자동 복귀한다 |
