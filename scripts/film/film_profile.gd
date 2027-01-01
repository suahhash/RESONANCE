class_name FilmProfile
extends Resource
## 한 챕터의 필름 느낌. resources/film 아래의 파일을 눌러 인스펙터에서 하나씩 조절한다.

@export_group("Grain")
## 필름 입자. 화면 위에서 잔잔하게 움직인다.
@export_range(0.0, 1.0, 0.01) var film_grain: float = 0.4
## 인쇄물의 입자. 종이에 찍힌 잉크처럼 움직이지 않는다.
@export_range(0.0, 1.0, 0.01) var print_grain: float = 0.3

@export_group("Light")
## 밝은 빛이 부드럽게 번지는 정도.
@export_range(0.0, 2.0, 0.01) var soft_bloom: float = 0.6
## 밝은 빛의 가장자리로 붉은 기가 새는 정도.
@export_range(0.0, 1.0, 0.01) var halation: float = 0.4

@export_group("Color")
@export_range(0.0, 1.5, 0.01) var saturation: float = 1.0
@export_range(0.5, 1.5, 0.01) var contrast: float = 1.0
## 검은색이 잉크처럼 살짝 떠 보이는 정도.
@export_range(0.0, 0.2, 0.005) var black_lift: float = 0.02
## 어두운 곳과 밝은 곳에 섞는 색. 회색이면 아무것도 섞지 않는다.
@export var shadow_tint: Color = Color(0.5, 0.5, 0.5)
@export var light_tint: Color = Color(0.5, 0.5, 0.5)
## 위의 두 색을 섞는 정도. 크게 하면 세피아처럼 되므로 0.5 아래를 권한다.
@export_range(0.0, 1.0, 0.01) var tint_amount: float = 0.3


## 두 느낌의 중간. 챕터가 바뀔 때 쓴다.
func blended(other: FilmProfile, weight: float) -> FilmProfile:
	var mixed: FilmProfile = FilmProfile.new()
	for key: String in KEYS:
		mixed.set(key, lerp(get(key), other.get(key), weight))
	return mixed


const KEYS: Array[String] = ["film_grain", "print_grain", "soft_bloom", "halation", "saturation",
		"contrast", "black_lift", "shadow_tint", "light_tint", "tint_amount"]
