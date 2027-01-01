# 에셋 출처와 권리

| 에셋 | 종류 | 만든 방법 | 외부 재료 | 공개용 여부 |
|---|---|---|---|---|
| `assets/audio/music/01~04_*.ogg`, `title_piano.ogg`, `assets/audio/studio/piano_phrase.ogg` | 정식 음악 | 디렉터가 Logic Pro로 작곡. `tools/prepare_music.py`로 길이와 이음매만 손봄 (2027-01-02) | Logic Pro 기본 악기만 씀(디렉터 확인) | 사용 중 |
| `assets/audio/music/temp_*.ogg` | 임시 음악 | `tools/make_temp_music.py`가 수식으로 합성 (2027-01-01) | 없음 | 더 쓰지 않음. 지워도 됨 |
| `assets/audio/ambience/temp_silence_air.ogg` | 임시 환경음 | 위와 같음 | 없음 | 임시 |
| `assets/audio/studio/temp_*.ogg` | 임시 빗소리, 시계, 피아노, 종이, 나무 소리 | `tools/make_temp_studio_audio.py`가 수식으로 합성 (2027-01-01) | 없음. 선율도 새로 만든 것 | 임시 |
| `assets/audio/voices/temp_piano_*.ogg` | 막대와 공명의 임시 피아노 소리 | `tools/make_temp_voices.py`가 수식으로 합성 (2027-01-01) | 없음 | 임시 |
| `assets/audio/voices/temp_call_*.ogg` | 귀 기울일 때 막대가 부르는 임시 소리 | `tools/make_temp_calls.py`가 수식으로 합성 (2027-01-01) | 없음 | 임시 |
| `assets/audio/ambience/temp_rain_city.ogg`, `footsteps/temp_step_water_*.ogg` | 임시 빗소리, 물 밟는 소리 | `tools/make_temp_city_audio.py`가 수식으로 합성 (2027-01-01) | 없음 | 임시 |
| `assets/models/city/*.res` | 건물과 소품 | `tools/build_city.gd`가 코드로 만듦. 외부 모델 없음 (2027-01-01) | 없음 | 사용 중 |
| `assets/models/studio/*.res` | 작업실 소품과 액자, 음반의 그림 | `tools/build_studio_props.gd`가 코드로 만듦. 실제 제품과 음반 표지를 본뜨지 않음 (2027-01-02) | 없음 | 사용 중 |
| `assets/audio/footsteps/temp_step_*.ogg` | 임시 구두 소리(나무, 돌) | `tools/make_temp_footsteps.py`가 수식으로 합성 (2027-01-01) | 없음 | 임시 |
| 문의 소리 | 임시 효과음 | `scripts/systems/tone_synth.gd`가 실행 중에 합성 | 없음 | 임시 |
| `docs/character/reference_sheet.png` | 캐릭터 디자인 시트 | 디렉터가 ChatGPT로 생성 (2027-01-01) | AI 생성 이미지 | 사용 가능(OpenAI 안내상 결과물은 만든 사람의 것). 판매처가 AI 사용 표시를 요구하면 표시한다 |
| `assets/models/musician.glb` | 주인공 모델 | 위 시트를 보고 `tools/make_character.py`로 제작 (2027-01-01) | 디자인은 위 시트 | 사용 가능. 위와 같은 표시 조건 |
| 지형, 막대, 작업실 가구 | 도형 | Godot 기본 도형과 직접 작성한 셰이더 | 없음 | 임시 |
| `assets/icon/*` | 앱 아이콘 | `tools/make_icon.py`가 그림. 원본은 `docs/icon/*.svg` (2027-01-02) | 없음 | 사용 중 |
| `assets/textures/*.png` | 붓 자국과 얼룩 무늬 | `tools/make_paint_texture.py`가 수식으로 그림 (2027-01-02) | 없음 | 사용 중 |
| `assets/fonts/LeagueGothic.ttf` | 영문 제목 글꼴 | 외부 글꼴. google/fonts에서 원본 그대로 받음 (2027-01-02) | SIL OFL 1.1, The League Gothic Project Authors | 사용 가능. 라이선스 파일 동봉 |
| `assets/fonts/GowunBatang-Bold.ttf` | 한글 글꼴 | 외부 글꼴. google/fonts에서 원본 그대로 받음 (2027-01-02) | SIL OFL 1.1, The Gowun Batang Project Authors | 사용 가능. 라이선스 파일 동봉 |

두 글꼴은 게임에 넣어 팔 수 있지만 글꼴만 따로 팔 수는 없다. 라이선스 파일(`assets/fonts/*_OFL.txt`)은 게임과 함께 배포해야 하며, 내보낼 때 실행 파일 안에 들어간다.

Godot 엔진은 MIT 라이선스다. 배포할 때 엔진의 저작권 고지를 포함해야 한다.
