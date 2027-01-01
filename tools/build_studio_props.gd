extends "res://tools/build_city.gd"
## 작업실의 1950~60년대 소품을 만드는 도구. 실제 제품, 음반 표지, 상표를 본뜨지 않는다.
## 액자와 음반의 그림은 이 게임의 도형(세 막대, 물결, 건반)으로 새로 만들었다.
## 실행: godot --headless --path . --script res://tools/build_studio_props.gd
## 다시 실행하면 scenes/story/studio_props.tscn을 새로 쓴다.

const TEAL := Color(.20, .36, .38)
const INK := Color(.11, .13, .16)
const BRICK := Color(.58, .28, .20)
const MUSTARD := Color(.74, .55, .26)
const IVORY := Color(.80, .75, .64)
const WALNUT := Color(.44, .27, .17)
const BRASS := Color(.62, .48, .26)

enum { WOODEN, PAINTED, CLOTH }


func done(name: String, skin: int, place := Transform3D.IDENTITY) -> void:
	var mesh := st.commit()
	mesh.surface_set_material(0, skins[skin])
	var path := "res://assets/models/studio/" + name.to_snake_case() + ".res"
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	var node := MeshInstance3D.new()
	node.name = name; node.mesh = load(path); node.transform = place
	add(node)


func disc(r: float, h: float, base: Vector3, turn := Vector3.ZERO) -> void:
	tube(r, r, h, base, turn, 32)


## 그림 한 장. 가운데가 원점이고 +Z를 본다.
func print_art(kind: int, w: float, h: float) -> void:
	# 겹쳐 붙인 색종이처럼 한 장씩 조금 앞으로 나온다. (람다 안에서 바꾸려면 배열이어야 한다)
	var z: Array[float] = [.005]
	var flat := func(x: float, y: float, sx: float, sy: float, turn := 0.0) -> void:
		z[0] += .0007; box(Vector3(sx, sy, .002), Vector3(x, y, z[0]), Vector3(0, 0, turn))
	var dot := func(x: float, y: float, r: float) -> void:
		z[0] += .0007; disc(r, .001, Vector3(x, y, z[0]), Vector3(90, 0, 0))
	match kind:
		0:  # 해 질 녘의 세 막대
			paint(INK); flat.call(0, 0, w, h); paint(BRICK); dot.call(w * .12, h * .12, w * .30)
			paint(IVORY)
			for k: int in 3: flat.call(-w * .22 + k * w * .15, -h * .16 + [0., .09, .04][k] * h, w * .055, h * [.42, .62, .52][k])
			paint(MUSTARD); flat.call(0, -h * .42, w * .84, h * .018)
		1:  # 물결
			paint(IVORY); flat.call(0, 0, w, h)
			for k: int in 5:
				paint([TEAL, IVORY, TEAL, IVORY, BRICK][k]); dot.call(-w * .1, -h * .08, w * (.40 - k * .075))
			paint(INK); flat.call(w * .30, h * .36, w * .24, h * .03); flat.call(w * .34, h * .31, w * .16, h * .015)
		2:  # 기울어진 건반
			paint(TEAL); flat.call(0, 0, w, h); paint(IVORY)
			for k: int in 5: flat.call(-w * .26 + k * w * .13, -h * .10 + k * h * .045, w * .105, h * .5, -9)
			paint(INK)
			for k: int in [0, 1, 3]: flat.call(-w * .20 + k * w * .13, h * .03 + k * h * .045, w * .06, h * .28, -9)
			paint(MUSTARD); dot.call(w * .30, h * .36, w * .07)
		3:  # 빗줄기와 창
			paint(MUSTARD); flat.call(0, 0, w, h); paint(INK); flat.call(w * .06, -h * .06, w * .56, h * .62); paint(IVORY)
			for k: int in 4: flat.call(-w * .10 + (k % 2) * w * .30, h * .08 - (k / 2) * h * .28, w * .22, h * .22)
			paint(BRICK); flat.call(w * .20, -h * .20, w * .22, h * .22)
			paint(TEAL)
			for k: int in 6: flat.call(-w * .42 + k * w * .16, h * (.36 - .06 * (k % 3)), w * .012, h * .16, -8)


func _build() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/studio"))
	skins = [load("res://resources/studio/prop_wood.tres"), load("res://resources/studio/prop_paint.tres"), load("res://resources/studio/prop_cloth.tres")]
	city = Node3D.new(); city.name = "StudioProps"
	solid = StaticBody3D.new(); solid.name = "Solid"; city.add_child(solid); solid.owner = city
	rng.seed = 11

	# 북쪽 벽의 음반장
	var c := Vector3(-2.45, 0, -3.72)
	begin(); paint(WALNUT, .6)
	box(Vector3(1.5, .04, .44), Vector3(0, .74, 0)); box(Vector3(1.5, .04, .44), Vector3(0, .24, 0)); box(Vector3(1.5, .5, .02), Vector3(0, .49, -.21))
	for x: float in [-.73, -.02, .73]: box(Vector3(.035, .48, .42), Vector3(x, .49, 0))
	paint(WALNUT.lightened(.06), .55)
	box(Vector3(.335, .43, .025), Vector3(.185, .49, .205)); box(Vector3(.335, .43, .025), Vector3(.53, .49, .205))
	paint(WALNUT.darkened(.25), .6)
	for x: float in [-.64, .64]:
		for z: float in [-.14, .14]: tube(.014, .026, .23, Vector3(x * 1.03, 0, z * 1.12), Vector3(z * 30, 0, -x * 12), 10)
	done("RecordCabinet", WOODEN, Transform3D(Basis.IDENTITY, c)); wall_box("RecordCabinet", Vector3(1.5, .8, .46), c + Vector3.UP * .4)
	begin(); paint(BRASS, .4)
	for x: float in [.33, .385]: ball(Vector3.ONE * .012, Vector3(x, .49, .225))
	var x0 := -.70
	while x0 < -.10:   # 꽂혀 있는 음반들
		var t := rng.randf_range(.008, .016)
		paint([INK, BRICK, TEAL, MUSTARD, IVORY, INK, IVORY.darkened(.15)][rng.randi() % 7], .9)
		box(Vector3(t * .86, rng.randf_range(.305, .318), .31), Vector3(x0, .42, .01 + rng.randf_range(-.01, .012)), Vector3(0, 0, rng.randf_range(-1.5, .5)))
		x0 += t
	done("Records", PAINTED, Transform3D(Basis.IDENTITY, c))
	# 전축
	begin(); paint(TEAL.darkened(.1), .7); box(Vector3(.46, .11, .36), Vector3(0, .815, 0)); paint(IVORY, .7); box(Vector3(.47, .018, .37), Vector3(0, .868, 0))
	paint(Color(.12, .12, .13), .5); disc(.148, .012, Vector3(-.055, .877, 0)); paint(Color(.045, .045, .05), .25); disc(.142, .004, Vector3(-.055, .889, 0)); paint(BRICK, .8); disc(.048, .0045, Vector3(-.055, .889, 0)); paint(BRASS, .3); disc(.004, .014, Vector3(-.055, .889, 0))
	paint(Color(.07, .07, .075), .3)
	for r: float in [.07, .09, .11, .128]:
		for k: int in 40: rod(Vector3(-.055 + cos(TAU * k / 40) * r, .8935, sin(TAU * k / 40) * r), Vector3(-.055 + cos(TAU * (k + 1) / 40) * r, .8935, sin(TAU * (k + 1) / 40) * r), .0006, 3)
	paint(BRASS.lightened(.1), .35); disc(.022, .03, Vector3(.17, .877, -.12)); rod(Vector3(.17, .912, -.12), Vector3(.15, .906, .06), .005); rod(Vector3(.15, .906, .06), Vector3(.10, .902, .10), .005); box(Vector3(.018, .01, .03), Vector3(.095, .900, .108), Vector3(0, 40, 0))
	for k: int in 2: disc(.014, .012, Vector3(.13 + k * .055, .877, .145))
	paint(TEAL.darkened(.1), .7); box(Vector3(.46, .30, .05), Vector3(0, 1.02, -.20), Vector3(-10, 0, 0))   # 열린 뚜껑
	done("Turntable", PAINTED, Transform3D(Basis(Vector3.UP, .05), c + Vector3(-.36, 0, .01)))
	# 진공관 라디오
	begin(); paint(WALNUT.lightened(.05), .5); box(Vector3(.42, .25, .2), Vector3(0, .885, 0)); tube(.1, .1, .25, Vector3(-.21, .76, 0), Vector3.ZERO, 18); tube(.1, .1, .25, Vector3(.21, .76, 0), Vector3.ZERO, 18)
	done("Radio", WOODEN, Transform3D(Basis(Vector3.UP, -.12), c + Vector3(.40, 0, -.03)))
	begin(); paint(IVORY.darkened(.35), .95)
	box(Vector3(.22, .17, .01), Vector3(-.09, .89, .101)); paint(WALNUT.darkened(.3), .7)
	for k: int in 9: box(Vector3(.22, .006, .008), Vector3(-.09, .815 + k * .0187, .107))
	paint(BRASS, .35)
	for k: int in 2: disc(.021, .02, Vector3(.10 + k * .075, .83, .1), Vector3(90, 0, 0))
	done("RadioFace", PAINTED, Transform3D(Basis(Vector3.UP, -.12), c + Vector3(.40, 0, -.03)))
	var dial := MeshInstance3D.new(); dial.name = "Dial"; var panel := BoxMesh.new(); panel.size = Vector3(.15, .06, .008); dial.mesh = panel
	var lit := StandardMaterial3D.new(); lit.albedo_color = Color(.9, .6, .3); lit.emission_enabled = true; lit.emission = Color(1, .62, .28); lit.emission_energy_multiplier = .7; dial.material_override = lit
	dial.position = c + Vector3(.525, .935, .088); dial.rotation.y = -.12; add(dial)
	var glow := OmniLight3D.new(); glow.name = "DialLight"; glow.position = c + Vector3(.5, .95, .25); glow.light_color = Color(1, .62, .3); glow.light_energy = .22; glow.omni_range = 1.1; glow.light_specular = .2; add(glow)
	# 기대어 세운 음반 한 장
	begin(); print_art(0, .31, .31); done("LeaningRecord", PAINTED, Transform3D(Basis.from_euler(Vector3(-.2, .1, 0)), c + Vector3(.02, .915, .06)))

	# 피아노 위쪽 벽의 액자 셋
	for k: int in 3:
		var art: int = [1, 2, 3][k]; var size: Vector2 = [Vector2(.42, .56), Vector2(.50, .50), Vector2(.36, .48)][k]
		var place := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-3.485, [2.02, 2.08, 1.98][k], [-.42, -1.08, -1.68][k]))
		begin(); paint(WALNUT.darkened(.2), .55)
		for s: float in [-1, 1]:
			box(Vector3(size.x + .05, .025, .03), Vector3(0, s * size.y * .5, .012)); box(Vector3(.025, size.y, .03), Vector3(s * size.x * .5, 0, .012))
		done("Frame%d" % k, WOODEN, place)
		begin(); paint(IVORY, .95); box(Vector3(size.x, size.y, .006), Vector3(0, 0, .001)); print_art(art, size.x * .78, size.y * .80); done("Print%d" % k, PAINTED, place)

	# 깔개: 바랜 기하 무늬
	begin(); paint(BRICK.darkened(.45).lerp(Color(.22, .18, .17), .4), 1); box(Vector3(2.5, .012, 3.3), Vector3(0, .006, 0))
	for i: int in 5:
		for j: int in 7:
			paint([TEAL.darkened(.35), IVORY.darkened(.55), BRICK.darkened(.4), MUSTARD.darkened(.5), INK.lightened(.06)][(i * 3 + j * 2) % 5].lerp(Color(.24, .20, .18), .45), 1)
			var s := Vector3(.40, .002, .38) if (i + j) % 3 else Vector3(.22, .002, .38)
			box(s, Vector3(-.94 + i * .47, .0125, -1.29 + j * .43))
	paint(IVORY.darkened(.5), 1)
	for s: float in [-1, 1]:
		for k: int in 42: box(Vector3(.016, .006, .07), Vector3(-1.22 + k * .0595, .004, s * 1.68), Vector3(0, rng.randf_range(-14, 14), 0))
	done("Rug", CLOTH, Transform3D(Basis(Vector3.UP, .06), Vector3(.25, 0, .55)))

	# 창가의 커튼과 라디에이터
	for s: float in [-1, 1]:
		begin(); paint(BRICK.darkened(.32), 1)
		var last := Vector3.ZERO; var n := 40
		for k: int in n + 1:
			var t := k / float(n); var p := Vector3(t * .46, 0, .055 * sin(t * 34.0) + .02 * sin(t * 11.0))
			if k > 0:
				var d := (p - last).normalized(); var out := Vector3(-d.z, 0, d.x)
				for face: float in [1, -1]:
					var a := last + out * .004 * face; var b := p + out * .004 * face
					if face > 0: quad(a, b, b + Vector3.UP * 2.5, a + Vector3.UP * 2.5, out)
					else: quad(b, a, a + Vector3.UP * 2.5, b + Vector3.UP * 2.5, -out)
			last = p
		done("CurtainLeft" if s < 0 else "CurtainRight", CLOTH, Transform3D(Basis.IDENTITY, Vector3(.06 if s < 0 else 2.70, .12, -3.84)))
	begin(); paint(BRASS.darkened(.25), .45); rod(Vector3(-.02, 2.66, -3.84), Vector3(3.24, 2.66, -3.84), .013, 10); ball(Vector3.ONE * .03, Vector3(-.03, 2.66, -3.84)); ball(Vector3.ONE * .03, Vector3(3.25, 2.66, -3.84))
	paint(IVORY.darkened(.35), .6)
	for k: int in 15:
		var x := .92 + k * .092
		tube(.03, .03, .56, Vector3(x, .1, -3.86), Vector3.ZERO, 10); tube(.03, .03, .56, Vector3(x, .1, -3.79), Vector3.ZERO, 10); box(Vector3(.06, .05, .12), Vector3(x, .67, -3.825)); box(Vector3(.06, .05, .12), Vector3(x, .11, -3.825))
	rod(Vector3(.9, .12, -3.82), Vector3(2.24, .12, -3.82), .018, 8); rod(Vector3(2.24, .12, -3.82), Vector3(2.42, .12, -3.82), .018, 8); rod(Vector3(2.42, 0, -3.82), Vector3(2.42, .2, -3.82), .018, 8)
	done("Radiator", PAINTED); wall_box("Radiator", Vector3(1.45, .7, .18), Vector3(1.57, .35, -3.83))

	# 악보와 책이 꽂힌 책장
	var b := Vector3(-2.3, 0, 3.78)
	begin(); paint(WALNUT, .6)
	for x: float in [-.72, .72]: box(Vector3(.035, 1.95, .32), Vector3(x, .975, 0))
	for y: float in [.06, .44, .82, 1.20, 1.58, 1.93]: box(Vector3(1.44, .03, .32), Vector3(0, y, 0))
	box(Vector3(1.44, 1.9, .015), Vector3(0, .98, .15)); done("Bookcase", WOODEN, Transform3D(Basis.IDENTITY, b)); wall_box("Bookcase", Vector3(1.5, 1.95, .34), b + Vector3.UP * .97)
	begin()
	for row: int in 5:
		var y := .075 + row * .38; var x := -.69
		while x < .62:
			if rng.randf() < .07: x += rng.randf_range(.06, .16)
			var t := rng.randf_range(.008, .045); var h := rng.randf_range(.20, .31)
			paint([INK, BRICK.darkened(.2), TEAL.darkened(.15), IVORY.darkened(.12), IVORY.darkened(.3), MUSTARD.darkened(.2), WALNUT][rng.randi() % 7], .9)
			box(Vector3(t * .92, h, rng.randf_range(.17, .23)), Vector3(x + t * .5, y + h * .5, -.03), Vector3(0, 0, rng.randf_range(-2, 2) if rng.randf() < .85 else -9.0))
			x += t
	done("Books", PAINTED, Transform3D(Basis.IDENTITY, b))

	# 작은 탁자: 식은 커피와 쌓인 책
	var q := Vector3(-3.0, 0, 2.15)
	begin(); paint(WALNUT.lightened(.04), .55); disc(.26, .025, Vector3(0, .5, 0))
	for k: int in 3: tube(.012, .02, .5, Vector3(cos(k * 2.09) * .2, 0, sin(k * 2.09) * .2), Vector3(sin(k * 2.09) * -10, 0, cos(k * 2.09) * 10), 10)
	done("SideTable", WOODEN, Transform3D(Basis.IDENTITY, q)); wall_box("SideTable", Vector3(.5, .55, .5), q + Vector3.UP * .27)
	begin(); paint(IVORY, .4); disc(.062, .008, Vector3(.07, .526, .06)); tube(.026, .04, .06, Vector3(.07, .534, .06), Vector3.ZERO, 20, false); paint(Color(.10, .06, .04), .2); disc(.036, .002, Vector3(.07, .583, .06)); paint(IVORY, .4)
	for k: int in 8: rod(Vector3(.07 + .04 + sin(PI * k / 8) * .022, .55 + k * .0042, .06), Vector3(.07 + .04 + sin(PI * (k + 1) / 8) * .022, .55 + (k + 1) * .0042, .06), .004, 6)
	for k: int in 3: paint([TEAL, BRICK.darkened(.1), IVORY.darkened(.2)][k], .85); box(Vector3(.17 - k * .015, .024, .23 - k * .02), Vector3(-.09, .538 + k * .025, -.05), Vector3(0, [8, -11, 20][k], 0))
	done("CoffeeAndBooks", PAINTED, Transform3D(Basis.IDENTITY, q))

	# 문가의 옷걸이: 젖은 외투와 모자
	var r := Vector3(.75, 0, 3.72)
	begin(); paint(WALNUT.darkened(.15), .5); tube(.02, .016, 1.75, Vector3.ZERO, Vector3.ZERO, 12); ball(Vector3.ONE * .03, Vector3(0, 1.77, 0))
	for k: int in 4:
		var a := k * PI / 2 + .4; rod(Vector3(0, .22, 0), Vector3(cos(a) * .24, 0, sin(a) * .24), .014, 8); rod(Vector3(0, 1.62, 0), Vector3(cos(a) * .13, 1.72, sin(a) * .13), .01, 8)
	done("CoatStand", WOODEN, Transform3D(Basis.IDENTITY, r)); wall_box("CoatStand", Vector3(.4, 1.8, .4), r + Vector3.UP * .9)
	begin(); paint(INK.lightened(.08), 1)
	for k: int in 18:
		var a := TAU * k / 18; var a2 := TAU * (k + 1) / 18
		var at_ring := func(g: float, v: float) -> Vector3:
			var w := lerpf(.05, .17, pow(v, .6)) * (1.0 + .16 * sin(g * 5.0) * v); return Vector3(cos(g) * w * 1.05, 1.62 - v * 1.02, sin(g) * w * .62 - .06)
		for m: int in 7: quad(at_ring.call(a2, (m + 1) / 7.0), at_ring.call(a, (m + 1) / 7.0), at_ring.call(a, m / 7.0), at_ring.call(a2, m / 7.0), Vector3(cos((a + a2) * .5), .15, sin((a + a2) * .5)))
	paint(WALNUT.darkened(.35), 1); tube(.15, .15, .01, Vector3(.1, 1.72, .07), Vector3(8, 0, -14), 24); tube(.082, .07, .10, Vector3(.105, 1.73, .07), Vector3(8, 0, -14), 24); paint(INK, 1); tube(.084, .083, .022, Vector3(.106, 1.732, .07), Vector3(8, 0, -14), 24)
	done("CoatAndHat", CLOTH, Transform3D(Basis(Vector3.UP, 2.6), r))

	# 책상: 메트로놈, 잉크병, 연필
	begin(); paint(WALNUT.lightened(.03), .5)
	var base := .058; var tip := .026
	for k: int in 4:
		var a := k * PI / 2; var n := Vector3(sin(a), 0, cos(a)); var w := n.cross(Vector3.UP)
		quad(n * base + w * -base, n * base + w * base, n * tip + w * tip + Vector3.UP * .22, n * tip + w * -tip + Vector3.UP * .22, (n + Vector3.UP * .15).normalized()); quad(n * base + w * base, n * base + w * -base, n * tip + w * -tip + Vector3.UP * .22, n * tip + w * tip + Vector3.UP * .22, (n + Vector3.UP * .15).normalized())
	box(Vector3(.06, .012, .06), Vector3(0, .222, 0)); box(Vector3(.135, .014, .135), Vector3(0, .006, 0))
	done("Metronome", WOODEN, Transform3D(Basis(Vector3.UP, -1.35), Vector3(3.28, .776, .78)))
	begin(); paint(BRASS, .35); rod(Vector3(0, .03, .062), Vector3(.018, .205, .040), .0022, 6); box(Vector3(.016, .012, .008), Vector3(.011, .14, .05)); done("MetronomeArm", PAINTED, Transform3D(Basis(Vector3.UP, -1.35), Vector3(3.28, .776, .78)))
	begin(); paint(Color(.06, .08, .12), .2); tube(.028, .024, .04, Vector3.ZERO, Vector3.ZERO, 16); paint(BRASS.darkened(.2), .4); disc(.016, .014, Vector3(0, .04, 0))
	for k: int in 3: paint([MUSTARD, BRICK, TEAL][k], .6); rod(Vector3(-.10 - k * .016, .004, .05 - k * .04), Vector3(-.17 + k * .05, .004, -.09 - k * .02), .0036, 6)
	done("InkAndPencils", PAINTED, Transform3D(Basis.IDENTITY, Vector3(3.37, .776, .06)))

	# 걸레받이와 벽의 띠
	begin(); paint(WALNUT.darkened(.3), .7)
	for s: float in [-1, 1]: box(Vector3(.03, .14, 8.0), Vector3(s * 3.486, .07, 0)); box(Vector3(.03, .045, 8.0), Vector3(s * 3.488, .965, 0)); box(Vector3(.05, .07, 8.0), Vector3(s * 3.478, 2.96, 0))
	box(Vector3(7.0, .14, .03), Vector3(0, .07, 3.986)); box(Vector3(1.35, .045, .03), Vector3(2.82, .965, 3.988)); box(Vector3(4.85, .045, .03), Vector3(-1.08, .965, 3.988)); box(Vector3(7.0, .07, .05), Vector3(0, 2.96, 3.978))
	box(Vector3(7.0, .14, .03), Vector3(0, .07, -3.986)); box(Vector3(3.95, .045, .03), Vector3(-1.52, .965, -3.988)); box(Vector3(.7, .045, .03), Vector3(3.15, .965, -3.988)); box(Vector3(7.0, .07, .05), Vector3(0, 2.96, -3.978))
	for x: float in [1.36, 2.44]: box(Vector3(.09, 2.16, .05), Vector3(x, 1.08, 3.975))
	box(Vector3(1.17, .09, .05), Vector3(1.9, 2.15, 3.975)); paint(BRASS, .35); ball(Vector3.ONE * .028, Vector3(1.50, 1.02, 3.92))
	done("Mouldings", WOODEN)
	# 천장의 꺼진 등
	begin(); paint(BRASS.darkened(.2), .4); rod(Vector3(0, 3.0, 0), Vector3(0, 2.72, 0), .006, 6); disc(.05, .02, Vector3(0, 2.98, 0)); tube(.03, .05, .05, Vector3(0, 2.68, 0), Vector3.ZERO, 14); paint(IVORY, .35); ball(Vector3(.15, .11, .15), Vector3(0, 2.58, 0), 12, 22)
	done("CeilingLamp", PAINTED, Transform3D(Basis.IDENTITY, Vector3(-.3, 0, .2)))

	var packed := PackedScene.new(); packed.pack(city)
	print("소품 저장: ", error_string(ResourceSaver.save(packed, "res://scenes/story/studio_props.tscn")), ", ", city.get_child_count(), "개")
	city.free(); quit()
