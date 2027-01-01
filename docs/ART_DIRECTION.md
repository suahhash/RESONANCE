# 아트 디렉션

디렉터 결정(2027-01-02): 1950~60년대 재즈 음반과 아날로그 필름에서 영감을 받은 빈티지 스타일.

## 다섯 기둥

| 기둥 | 이 게임에서의 뜻 |
|---|---|
| Vintage Jazz Aesthetic | 깊은 청록 어둠과 호박빛 등불의 대비. 넓은 어둠 속에 작은 빛 하나 |
| Stylized 3D | 길고 마른 비율, 단순한 덩어리. 사실적인 세부보다 실루엣 |
| Analog Film Texture | 필름 입자와 인쇄물 입자. 화면을 휘거나 흔들지 않는다 |
| Painterly Material | 모든 겉면에 짧은 붓질이 겹친 자국 |
| Cinematic Lighting | 빛이 이야기의 중심을 가리킨다. 나머지는 어둠에 맡긴다 |

## 하지 않는 것

- 화면 전체를 누렇게 물들이는 세피아. 색은 어두운 곳과 밝은 곳에 아주 옅게만 섞는다(Tint Amount 0.5 이하).
- VHS 줄무늬, 화면 떨림, 색 어긋남, 렌즈 왜곡.
- 실제 음반 표지, 상표, 제품, 다른 게임의 에셋을 본뜨는 것. 그림은 이 게임의 도형(세 막대, 물결, 건반, 창문)으로 새로 만든다.

## 챕터별 필름

값은 `resources/film`의 파일에 있다. 눌러서 인스펙터에서 바꾼다.

| 파일 | 장면 | 입자 | 색의 진하기 | 느낌 |
|---|---|---|---|---|
| `00_title` | 타이틀 | 0.50 | 0.86 | 오래된 사진 한 장 |
| `01_isolation` | 작업실 | 0.42 | 0.96 | 호박빛 등불과 청록 어둠 |
| `02_silence` | 침묵의 도시 | 0.66 | 0.74 | 가장 거칠고 색이 빠진 잉크의 밤 |
| `03_discovery` | 첫 퍼즐 뒤 | 0.42 | 0.95 | 푸른 새벽 |
| `04_harmony` | 둘째 퍼즐 뒤 | 0.27 | 1.05 | 여명 |
| `05_resonance` | 엔딩 | 0.14 | 1.10 | 입자가 걷히고 또렷해진다 |

입자가 걷히는 것은 흐릿한 기억이 또렷해지는 것을 뜻한다. 복원할 때는 9초, 침묵이 올 때는 5초에 걸쳐 바뀐다.

## 세기 조절

- 장면 전체: 각 장면의 `FilmLook` 노드 > **Strength**. 입자, 인쇄 입자, 번짐, 할레이션, 색을 따로 곱한다. 0이면 그 효과만 꺼진다.
- 챕터 하나: `resources/film`의 파일.
- 플레이어: 설정 화면의 **필름 효과**(끄기)와 **필름 효과 세기**.

## 재질

| 파일 | 쓰는 곳 | 자주 만지는 값 |
|---|---|---|
| `resources/character/cloth` | 정장 | Weave(짜임), Fleck(희끗한 실), Fuzz(보풀), Brush |
| `resources/studio/walnut` | 책상, 의자 | Wood Grain, Wear, Brush |
| `resources/studio/piano_matte` | 피아노 | Rough, Wear |
| `resources/studio/wall`, `floorboards`, `ceiling` | 벽, 바닥, 천장 | Wear, Stain, Cracks, Wallpaper |
| `resources/studio/old_paper` | 악보와 종이 | Stain, Wear |
| `resources/studio/prop_*` | 소품 | Brush, Wear |
| `resources/world/city_surface_a`, `_b` | 도시 | Brush |

사진 무늬를 쓰지 않고 셰이더가 그린다. 그래서 이용 허락이 필요한 이미지가 없다.
소품은 `tools/build_studio_props.gd`가 만들고, 위치는 `scenes/story/studio_props.tscn`에서 옮긴다.

## 글자

디렉터 결정(2027-01-02): 영문 제목은 **League Gothic**, 한글과 본문은 **고운바탕 Bold**.
모든 화면은 `scenes/ui/menu_theme.tres` 하나를 쓴다. 새 글자칸은 Theme에 이 파일을 넣고 Theme Type Variation에서 종류를 고른다.

| 종류 | 쓰는 곳 | 글꼴 |
|---|---|---|
| Poster | 타이틀과 엔딩의 RESONANCE | League Gothic |
| Byline | by Suah Baek | League Gothic |
| Subtitle, Heading | 공명, 설정 제목 | 고운바탕, 넓은 자간 |
| Hint | 조작 안내 | 고운바탕, 그림자 |
| 지정 없음 | 메뉴와 나머지 | 고운바탕 |

색은 낡은 종이 같은 아이보리와 겨자색이고, 지금 선택된 메뉴만 막대와 같은 청록이다.
문장 안의 키 이름(E, Q)은 한글과 높이를 맞추려고 고운바탕으로 둔다.
