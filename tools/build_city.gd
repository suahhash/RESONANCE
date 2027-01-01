extends SceneTree
## 물에 잠긴 도시를 짓는 도구. 건물과 소품의 모델, 창문 자리, 충돌 상자를 만들어 저장한다.
## 실행: godot --headless --path . --script res://tools/build_city.gd
## 다시 실행하면 scenes/world/city.tscn을 새로 쓴다. 에디터에서 직접 옮긴 것은 사라지니 주의한다.

const MODELS: String = "res://assets/models/city/"
const DATA: String = "res://resources/world/"

const ROSE := Color(.62, .44, .42)
const OCHRE := Color(.70, .57, .40)
const SLATE := Color(.47, .51, .57)
const SAGE := Color(.47, .55, .48)
const CREAM := Color(.72, .67, .58)
const PLUM := Color(.49, .40, .50)
const STONE := Color(.52, .51, .50)
const IRON := Color(.15, .16, .18)
const WOOD := Color(.42, .30, .21)
const WHITE := Color(.80, .78, .74)

var rng := RandomNumberGenerator.new()
var city: Node3D
var solid: StaticBody3D
var skins: Array[Material] = []
var sets: Array[WindowSet] = [WindowSet.new(), WindowSet.new()]
# 지금 만드는 모델
var st: SurfaceTool
var tone: Color
var rough := .9
var plaster := 1.0
var at := Transform3D.IDENTITY


func _initialize() -> void:
	_build.call_deferred()


# --- 모양 만들기 ---

func begin() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	at = Transform3D.IDENTITY


func paint(color: Color, roughness := .9, stucco := 0.0) -> void:
	tone = color; rough = roughness; plaster = stucco


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, shade := 1.0) -> void:
	# a, b, c, d는 바깥에서 볼 때 왼쪽 아래부터 시계 반대 방향.
	var col := Color(tone.r * shade, tone.g * shade, tone.b * shade)
	for p: Vector3 in [a, c, b, a, d, c]:
		st.set_color(col); st.set_normal((at.basis * n).normalized()); st.set_uv(Vector2(rough, plaster)); st.add_vertex(at * p)


func box(size: Vector3, center: Vector3, turn := Vector3.ZERO) -> void:
	var keep := at
	at = at * Transform3D(Basis.from_euler(turn * PI / 180.0), center)
	var h := size * .5
	for axis: int in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[axis] = s
			var up := Vector3.UP if axis != 1 else Vector3.BACK
			var r := up.cross(n)
			var o := n * h[axis]
			var u := up * (h.dot(up.abs())); var w := r * (h.dot(r.abs()))
			quad(o - w - u, o + w - u, o + w + u, o - w + u, n)
	at = keep


func tube(r1: float, r2: float, h: float, base: Vector3, turn := Vector3.ZERO, sides := 14, cap := true) -> void:
	var keep := at
	at = at * Transform3D(Basis.from_euler(turn * PI / 180.0), base)
	for i: int in sides:
		var a := TAU * i / sides; var b := TAU * (i + 1) / sides
		var da := Vector3(cos(a), 0, sin(a)); var db := Vector3(cos(b), 0, sin(b))
		var col := tone
		for v: Array in [[da * r1, da], [db * r2 + Vector3.UP * h, db], [db * r1, db], [da * r1, da], [da * r2 + Vector3.UP * h, da], [db * r2 + Vector3.UP * h, db]]:
			st.set_color(col); st.set_normal((at.basis * v[1]).normalized()); st.set_uv(Vector2(rough, plaster)); st.add_vertex(at * v[0])
		if cap:
			for v: Array in [[Vector3.UP * h, Vector3.UP], [db * r2 + Vector3.UP * h, Vector3.UP], [da * r2 + Vector3.UP * h, Vector3.UP], [Vector3.ZERO, Vector3.DOWN], [da * r1, Vector3.DOWN], [db * r1, Vector3.DOWN]]:
				st.set_color(col); st.set_normal(at.basis * v[1]); st.set_uv(Vector2(rough, plaster)); st.add_vertex(at * v[0])
	at = keep


func rod(a: Vector3, b: Vector3, r: float, sides := 6) -> void:
	var keep := at
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < .9 else Vector3.RIGHT).normalized()
	at = at * Transform3D(Basis(x, y, x.cross(y)), a)
	tube(r, r, a.distance_to(b), Vector3.ZERO, Vector3.ZERO, sides, false)
	at = keep


func ball(r: Vector3, center: Vector3, rings := 7, sides := 10) -> void:
	for i: int in rings:
		for j: int in sides:
			var ps: Array[Vector3] = []
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var v := PI * q.x / rings; var u := TAU * q.y / sides
				ps.append(Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u)))
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(tone); st.set_normal((at.basis * ps[k]).normalized()); st.set_uv(Vector2(rough, plaster)); st.add_vertex(at * (ps[k] * r + center))


func finish(name: String, region: int, place := Transform3D.IDENTITY, parent: Node = null) -> MeshInstance3D:
	var mesh := st.commit()
	mesh.surface_set_material(0, skins[region])
	var path := MODELS + name.to_snake_case() + ".res"
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = load(path)
	node.transform = place
	add(node, parent)
	return node


func add(node: Node, parent: Node = null) -> void:
	(parent if parent != null else city).add_child(node)
	node.owner = city


func wall_box(name: String, size: Vector3, center: Vector3, turn := Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	shape.name = name
	shape.position = center
	shape.rotation_degrees = turn
	add(shape, solid)


# --- 건물 ---

## side: 0 +Z, 1 +X, 2 -Z, 3 -X. windows에 든 쪽에만 창문이 있다.
func house(name: String, region: int, x0: float, x1: float, z0: float, z1: float, height: float, color: Color,
		sides: Array, opts := {}) -> void:
	begin()
	rng.seed = hash(name)
	var base: float = opts.get("base", 0.0)
	var cw: float = opts.get("cell", 1.9)
	var fh: float = opts.get("floor", 2.9)
	var plain: bool = opts.get("plain", false)
	var faces := [
		[Vector3(x0, 0, z1), Vector3.RIGHT, x1 - x0, Vector3.BACK], [Vector3(x1, 0, z1), Vector3.FORWARD, z1 - z0, Vector3.RIGHT],
		[Vector3(x1, 0, z0), Vector3.LEFT, x1 - x0, Vector3.FORWARD], [Vector3(x0, 0, z0), Vector3.BACK, z1 - z0, Vector3.LEFT]]
	for s: int in 4:
		var f: Array = faces[s]
		paint(color, .92, 1.0)
		var P := func(u: float, v: float, d: float) -> Vector3: return f[0] + f[1] * u + Vector3.UP * v + f[3] * d
		if s not in sides:
			quad(P.call(0, base, 0), P.call(f[2], base, 0), P.call(f[2], height, 0), P.call(0, height, 0), f[3], opts.get("inner", .95) if s == opts.get("inner_side", -1) else .95)
			continue
		facade(P, f[1], f[3], f[2], base, height, cw, fh, region, color, plain, opts)
	# 처마와 지붕
	var w := Vector3(x1 - x0, 0, z1 - z0); var mid := Vector3((x0 + x1) * .5, 0, (z0 + z1) * .5)
	paint(color.darkened(.12), .9, .6)
	if opts.get("roof", "flat") == "flat":
		box(Vector3(w.x + .36, .22, w.z + .36), mid + Vector3.UP * (height - .25))
		box(Vector3(w.x + .16, .5, .22), mid + Vector3(0, height + .2, w.z * .5)); box(Vector3(w.x + .16, .5, .22), mid + Vector3(0, height + .2, -w.z * .5))
		box(Vector3(.22, .5, w.z), mid + Vector3(w.x * .5, height + .2, 0)); box(Vector3(.22, .5, w.z), mid + Vector3(-w.x * .5, height + .2, 0))
		paint(Color(.30, .30, .32), .95)
		box(Vector3(w.x, .1, w.z), mid + Vector3.UP * (height - .02))
		rooftop(mid, w, height)
	else:
		box(Vector3(w.x + .4, .2, w.z + .4), mid + Vector3.UP * (height - .08))
		paint(Color(.36, .25, .24) if color.r > color.b else Color(.24, .28, .35), .8, .4)
		gable(mid, w, height, opts.get("rise", 2.4))
	finish(name, region)
	if not opts.get("ghost", false):
		wall_box(name, Vector3(w.x, height - base, w.z), mid + Vector3.UP * (height + base) * .5)


func facade(P: Callable, right: Vector3, out: Vector3, width: float, base: float, height: float, cw: float, fh: float,
		region: int, color: Color, plain: bool, opts: Dictionary) -> void:
	var cols := maxi(int(width / cw), 1)
	var w := width / cols
	var ground: float = base if base > 0.0 or plain else base + 3.25
	var rows := int((height - ground - .55) / fh)
	var top := ground + rows * fh
	quad(P.call(0, top, 0), P.call(width, top, 0), P.call(width, height, 0), P.call(0, height, 0), out)
	var hw: float = opts.get("win_w", .48); var hh: float = opts.get("win_h", 1.55)
	for r: int in rows:
		for c: int in cols:
			hole(P, right, out, w * c, ground + r * fh, w, fh, hw, .85, hh, region, color, plain)
	if ground > base:
		for c: int in cols:
			var pick := rng.randf()
			if pick < .22:
				door(P, right, out, w * c, base, w, ground - base, color)
			elif pick < .42:
				paint(color, .92, 1.0)
				quad(P.call(w * c, base, 0), P.call(w * (c + 1), base, 0), P.call(w * (c + 1), ground, 0), P.call(w * c, ground, 0), out)
			else:
				hole(P, right, out, w * c, base, w, ground - base, hw * 1.15, 1.15, 1.45, region, color, false, pick > .8)
		# 1층과 2층 사이의 띠
		paint(color.lightened(.10), .9, .7)
		strip(P, right, out, 0, width, ground - .09, .2, .09)
	# 층마다 얇은 띠, 모서리 돌, 물받이 홈통
	if not plain:
		for r: int in range(1, rows):
			if fh > 2.95 or r == rows - 1:
				strip(P, right, out, 0, width, ground + r * fh - .05, .1, .05)
		paint(IRON.lightened(.08), .5)
		for u: float in ([] if base > 0.0 else [.18, width - .18]):
			rod(P.call(u, base + .2, .08), P.call(u, height - .2, .08), .045)
		# 발코니와 실외기
		for i: int in int(cols * rows / 9.0):
			var c := rng.randi_range(0, cols - 1); var r := rng.randi_range(0, rows - 1)
			var u := w * (c + .5); var v := ground + r * fh
			if rng.randf() < .55:
				paint(STONE, .9, .5); strip(P, right, out, u - .82, u + .82, v + .56, .12, .75)
				paint(IRON, .5)
				for k: int in 9:
					rod(P.call(u - .78 + k * .195, v + .68, .7), P.call(u - .78 + k * .195, v + 1.5, .7), .012, 4)
				for d: float in [-.78, .78]:
					rod(P.call(u + d, v + 1.5, 0), P.call(u + d, v + 1.5, .7), .016, 4); rod(P.call(u + d, v + 1.1, 0), P.call(u + d, v + 1.1, .7), .012, 4)
				rod(P.call(u - .78, v + 1.5, .7), P.call(u + .78, v + 1.5, .7), .02, 4)
			elif w > 1.7:
				paint(WHITE.darkened(.12), .6); strip(P, right, out, u + .58, u + .92, v + 1.1, .42, .3)


## 벽에 붙은 상자. u0~u1, 아래 높이 v, 두께 h, 튀어나온 정도 d.
func strip(P: Callable, right: Vector3, out: Vector3, u0: float, u1: float, v: float, h: float, d: float) -> void:
	quad(P.call(u0, v, d), P.call(u1, v, d), P.call(u1, v + h, d), P.call(u0, v + h, d), out)
	quad(P.call(u0, v + h, d), P.call(u1, v + h, d), P.call(u1, v + h, 0), P.call(u0, v + h, 0), Vector3.UP)
	quad(P.call(u0, v, 0), P.call(u1, v, 0), P.call(u1, v, d), P.call(u0, v, d), Vector3.DOWN)
	quad(P.call(u0, v, 0), P.call(u0, v, d), P.call(u0, v + h, d), P.call(u0, v + h, 0), -right)
	quad(P.call(u1, v, d), P.call(u1, v, 0), P.call(u1, v + h, 0), P.call(u1, v + h, d), right)


func hole(P: Callable, right: Vector3, out: Vector3, u: float, v: float, w: float, h: float, hw: float, sill: float, hh: float,
		region: int, color: Color, plain: bool, shut := false) -> void:
	var a := u + w * .5 - hw; var b := u + w * .5 + hw; var lo := v + sill; var hi := lo + hh
	paint(color, .92, 1.0)
	quad(P.call(u, v, 0), P.call(u + w, v, 0), P.call(u + w, lo, 0), P.call(u, lo, 0), out)
	quad(P.call(u, hi, 0), P.call(u + w, hi, 0), P.call(u + w, v + h, 0), P.call(u, v + h, 0), out)
	quad(P.call(u, lo, 0), P.call(a, lo, 0), P.call(a, hi, 0), P.call(u, hi, 0), out)
	quad(P.call(b, lo, 0), P.call(u + w, lo, 0), P.call(u + w, hi, 0), P.call(b, hi, 0), out)
	var deep := -.06 if plain else -.17
	quad(P.call(a, lo, deep), P.call(b, lo, deep), P.call(b, lo, 0), P.call(a, lo, 0), Vector3.UP, .7)
	quad(P.call(a, hi, 0), P.call(b, hi, 0), P.call(b, hi, deep), P.call(a, hi, deep), Vector3.DOWN, .5)
	quad(P.call(a, lo, 0), P.call(a, lo, deep), P.call(a, hi, deep), P.call(a, hi, 0), right, .6)
	quad(P.call(b, lo, deep), P.call(b, lo, 0), P.call(b, hi, 0), P.call(b, hi, deep), -right, .6)
	if shut:
		paint(color.darkened(.35), .7)
		for k: int in 9:
			strip(P, right, out, a, b, lo + k * hh / 9.0, hh / 9.0 - .03, -.05)
		quad(P.call(a, lo, deep), P.call(b, lo, deep), P.call(b, hi, deep), P.call(a, hi, deep), out, .4)
		return
	sets[region].centers.append(P.call((a + b) * .5, (lo + hi) * .5, deep))
	sets[region].normals.append(out)
	sets[region].sizes.append(Vector2(b - a, hh))
	if not plain:
		paint(color.lightened(.14), .85, .4)
		strip(P, right, out, a - .1, b + .1, lo - .1, .1, .12)
		strip(P, right, out, a - .06, b + .06, hi, .13, .06)


func door(P: Callable, right: Vector3, out: Vector3, u: float, v: float, w: float, h: float, color: Color) -> void:
	var a := u + w * .5 - .55; var b := a + 1.1; var hi := v + 2.35
	paint(color, .92, 1.0)
	quad(P.call(u, v, 0), P.call(a, v, 0), P.call(a, hi, 0), P.call(u, hi, 0), out)
	quad(P.call(b, v, 0), P.call(u + w, v, 0), P.call(u + w, hi, 0), P.call(b, hi, 0), out)
	quad(P.call(u, hi, 0), P.call(u + w, hi, 0), P.call(u + w, v + h, 0), P.call(u, v + h, 0), out)
	quad(P.call(a, v, 0), P.call(a, v, -.22), P.call(a, hi, -.22), P.call(a, hi, 0), right, .6)
	quad(P.call(b, v, -.22), P.call(b, v, 0), P.call(b, hi, 0), P.call(b, hi, -.22), -right, .6)
	quad(P.call(a, hi, 0), P.call(b, hi, 0), P.call(b, hi, -.22), P.call(a, hi, -.22), Vector3.DOWN, .5)
	paint([Color(.30, .17, .15), Color(.16, .24, .25), Color(.22, .22, .34), WOOD.darkened(.3)][rng.randi() % 4], .5)
	quad(P.call(a, v, -.22), P.call(b, v, -.22), P.call(b, hi, -.22), P.call(a, hi, -.22), out)
	for k: int in 2:
		strip(P, right, out, a + .12 + k * .46, a + .52 + k * .46, v + .3, .8, -.18)
		strip(P, right, out, a + .12 + k * .46, a + .52 + k * .46, v + 1.25, .9, -.18)
	paint(STONE, .9, .5)
	strip(P, right, out, a - .2, b + .2, v, .12, .45)
	strip(P, right, out, a - .14, b + .14, hi, .16, .14)


func gable(mid: Vector3, w: Vector3, y: float, rise: float) -> void:
	var along_x := w.x > w.z
	var hx := w.x * .5 + .3; var hz := w.z * .5 + .3
	var A := mid + Vector3(-hx, y, hz); var B := mid + Vector3(hx, y, hz); var C := mid + Vector3(hx, y, -hz); var D := mid + Vector3(-hx, y, -hz)
	if along_x:
		var L := mid + Vector3(-hx, y + rise, 0); var R := mid + Vector3(hx, y + rise, 0)
		quad(A, B, R, L, Vector3(0, hz, rise).normalized()); quad(C, D, L, R, Vector3(0, hz, -rise).normalized())
		quad(D, A, L, L, Vector3.LEFT, .8); quad(B, C, R, R, Vector3.RIGHT, .8)
	else:
		var F := mid + Vector3(0, y + rise, hz); var K := mid + Vector3(0, y + rise, -hz)
		quad(B, C, K, F, Vector3(rise, hx, 0).normalized()); quad(D, A, F, K, Vector3(-rise, hx, 0).normalized())
		quad(A, B, F, F, Vector3.BACK, .8); quad(C, D, K, K, Vector3.FORWARD, .8)
	paint(STONE.darkened(.2), .9, .6)
	for k: int in 2:
		var p := mid + (Vector3(rng.randf_range(-.35, .35) * w.x, 0, .22 * w.z) if along_x else Vector3(.22 * w.x, 0, rng.randf_range(-.35, .35) * w.z))
		box(Vector3(.6, 1.9, .6), p + Vector3.UP * (y + rise * .62 + .4)); box(Vector3(.76, .14, .76), p + Vector3.UP * (y + rise * .62 + 1.4))


func rooftop(mid: Vector3, w: Vector3, y: float) -> void:
	for k: int in rng.randi_range(1, 3):
		var p := mid + Vector3(rng.randf_range(-.36, .36) * w.x, y, rng.randf_range(-.3, .3) * w.z)
		paint(STONE.darkened(.2), .9, .6); box(Vector3(.7, 1.5, .7), p + Vector3.UP * .75); box(Vector3(.86, .14, .86), p + Vector3.UP * 1.55)
	if rng.randf() < .6:  # 안테나
		var p := mid + Vector3(rng.randf_range(-.3, .3) * w.x, y, rng.randf_range(-.3, .3) * w.z)
		paint(IRON, .5); rod(p, p + Vector3.UP * 2.6, .03)
		for k: int in 4:
			rod(p + Vector3(-.5 + k * .08, 1.5 + k * .28, 0), p + Vector3(.5 - k * .08, 1.5 + k * .28, 0), .014, 4)
	if rng.randf() < .4 and w.x > 6:  # 물탱크
		var p := mid + Vector3(rng.randf_range(-.25, .25) * w.x, y, 0)
		paint(WOOD.darkened(.1), .9); tube(.95, .95, 1.7, p + Vector3.UP * 1.0, Vector3.ZERO, 16); tube(1.05, .05, .7, p + Vector3.UP * 2.7, Vector3.ZERO, 16)
		paint(IRON, .6)
		for q: Vector3 in [Vector3(.6, 0, .6), Vector3(-.6, 0, .6), Vector3(.6, 0, -.6), Vector3(-.6, 0, -.6)]:
			rod(p + q, p + q + Vector3.UP, .05)


# --- 소품 ---

func lamp(name: String, region: int, pos: Vector3, h: float, lit := 2.4, idle := 0.0, color := Color(1, .72, .42), reach := 9.0) -> void:
	begin(); paint(IRON, .45)
	tube(.24, .2, .12, Vector3.ZERO); tube(.15, .11, .5, Vector3.UP * .12); tube(.075, .055, h - .6, Vector3.UP * .6)
	tube(.1, .1, .06, Vector3.UP * (h * .45)); tube(.05, .17, .14, Vector3.UP * h); tube(.33, .06, .22, Vector3.UP * (h + .56)); tube(.035, .0, .22, Vector3.UP * (h + .78))
	for k: int in 4:
		var d := Vector3(cos(k * PI / 2 + .78), 0, sin(k * PI / 2 + .78))
		rod(d * .16 + Vector3.UP * (h + .12), d * .25 + Vector3.UP * (h + .58), .014, 4)
	lamp_node(name, region, pos, Vector3.UP * (h + .34), Vector3(.13, .17, .13), lit, idle, color, reach)
	wall_box(name, Vector3(.4, h, .4), pos + Vector3.UP * h * .5)


func lamp_node(name: String, region: int, pos: Vector3, bulb_at: Vector3, bulb_size: Vector3, lit: float, idle: float, color: Color, reach: float, turn := 0.0) -> Node3D:
	var node := Node3D.new(); node.name = name; node.position = pos; node.rotation_degrees.y = turn
	node.set_script(load("res://scripts/world/city_lamp.gd"))
	add(node)
	finish(name + "Body", region, Transform3D.IDENTITY, node)
	var bulb := MeshInstance3D.new(); bulb.name = "Bulb"; bulb.position = bulb_at
	var sphere := SphereMesh.new(); sphere.radius = .5; sphere.height = 1; sphere.radial_segments = 12; sphere.rings = 6
	bulb.mesh = sphere; bulb.scale = bulb_size * 2.0
	add(bulb, node)
	var light := OmniLight3D.new(); light.name = "Light"; light.position = bulb_at; light.omni_range = reach; light.omni_attenuation = 1.3; light.light_specular = .25
	add(light, node)
	node.set("bulb", bulb); node.set("lit_energy", lit); node.set("idle_energy", idle); node.set("color", color)
	node.set("region", region)
	return node


func afloat(name: String, region: int, pos: Vector3, turn: Vector3, bob := .025, sway := 1.6, drift := .08) -> Node3D:
	var node := Node3D.new(); node.name = name; node.position = pos; node.rotation_degrees = turn
	node.set_script(load("res://scripts/world/floating.gd"))
	node.set("bob_height", bob); node.set("sway_degrees", sway); node.set("drift", drift)
	add(node); finish(name + "Body", region, Transform3D.IDENTITY, node)
	return node


func chair(p: Vector3, yaw: float, tip := 0.0) -> void:
	var keep := at
	at = Transform3D(Basis.from_euler(Vector3(deg_to_rad(tip), deg_to_rad(yaw), 0)), p)
	paint(IRON.lightened(.1), .5)
	for x: float in [-.19, .19]:
		rod(Vector3(x, 0, .18), Vector3(x, .46, .18), .014); rod(Vector3(x, 0, -.2), Vector3(x, .92, -.24), .014)
	paint(WOOD, .6)
	box(Vector3(.44, .035, .42), Vector3(0, .47, 0))
	for y: float in [.66, .8]:
		box(Vector3(.42, .07, .025), Vector3(0, y, -.23), Vector3(-5, 0, 0))
	at = keep


func boat(name: String, region: int, pos: Vector3, turn: float, color: Color) -> void:
	begin()
	var n := 14; var half := 1.7
	var rib := func(i: int, depth: float, wide: float) -> Array:
		var t := -1.0 + 2.0 * i / n
		var w := .62 * wide * pow(1.0 - pow(absf(t), 2.6), .6)
		var lift := .16 * t * t
		return [Vector3(-w, .42 + lift, t * half), Vector3(-w * .72, .05 - depth * .2 + lift * .6, t * half * .97), Vector3(w * .72, .05 - depth * .2 + lift * .6, t * half * .97), Vector3(w, .42 + lift, t * half)]
	for i: int in n:
		var a: Array = rib.call(i, 1.0, 1.0); var b: Array = rib.call(i + 1, 1.0, 1.0)
		for k: int in 3:
			var nn: Vector3 = [Vector3(-1, -.35, 0), Vector3(0, -1, 0), Vector3(1, -.35, 0)][k]
			paint(color, .6); quad(a[k], b[k], b[k + 1], a[k + 1], nn.normalized())
			paint(WOOD.lightened(.05), .75); quad(b[k] + Vector3.UP * .03, a[k] + Vector3.UP * .03, a[k + 1] + Vector3.UP * .03, b[k + 1] + Vector3.UP * .03, -nn.normalized())
		paint(WOOD.darkened(.15), .6)
		rod(a[0], b[0], .032, 5); rod(a[3], b[3], .032, 5)
	for z: float in [-.75, .2, 1.0]:
		box(Vector3(1.0 - absf(z) * .22, .04, .24), Vector3(0, .3, z))
	paint(WOOD, .6)
	rod(Vector3(-.3, .36, -1.2), Vector3(.2, .42, 1.25), .022); box(Vector3(.14, .02, .5), Vector3(.24, .43, 1.5), Vector3(4, 11, 0))
	afloat(name, region, pos, Vector3(0, turn, 0), .03, 2.2, .06)
	wall_box(name, Vector3(1.2, .9, 3.3), pos + Vector3.UP * .4, Vector3(0, turn, 0))


func tree(name: String, region: int, pos: Vector3, h := 4.2) -> void:
	begin(); rng.seed = hash(name)
	paint(STONE, .9, .8)
	for s: float in [-1, 1]:
		box(Vector3(1.5, .5, .16), Vector3(0, .25, s * .67)); box(Vector3(.16, .5, 1.18), Vector3(s * .67, .25, 0))
	paint(Color(.20, .16, .13), 1); box(Vector3(1.2, .1, 1.2), Vector3(0, .4, 0))
	paint(Color(.27, .22, .20), .95)
	tube(.13, .085, h * .5, Vector3(0, .4, 0))
	var tips: Array[Vector3] = []
	for k: int in 8:
		var a := k * 2.4; var s := Vector3(0, .4 + h * (.36 + .018 * k), 0)
		var e := s + Vector3(cos(a) * rng.randf_range(.7, 1.15), rng.randf_range(.7, 1.5), sin(a) * rng.randf_range(.7, 1.15))
		rod(s, e, .038)
		for j: int in 3:
			var q := s.lerp(e, .5 + j * .22); var g := q + Vector3(rng.randf_range(-.5, .5), rng.randf_range(.3, .75), rng.randf_range(-.5, .5))
			rod(q, g, .016, 4); tips.append(g)
	finish(name, region, Transform3D(Basis.IDENTITY, pos))
	wall_box(name, Vector3(1.5, 3, 1.5), pos + Vector3.UP * 1.5)
	var leaves := grow(name + "Leaves", region, pos)
	for part: int in 3:
		begin(); paint([Color(.72, .46, .47), Color(.80, .58, .54), Color(.64, .40, .46)][part], .9)
		for i: int in range(part, tips.size(), 3):
			for j: int in 5:
				ball(Vector3.ONE * rng.randf_range(.09, .2), tips[i] + Vector3(rng.randf_range(-.28, .28), rng.randf_range(-.18, .25), rng.randf_range(-.28, .28)), 4, 6)
		finish(name + "Leaves%d" % part, region, Transform3D.IDENTITY, leaves)


func grow(name: String, region: int, pos: Vector3) -> Node3D:
	var node := Node3D.new(); node.name = name; node.position = pos
	node.set_script(load("res://scripts/world/awakening.gd"))
	node.set("region", region); add(node)
	return node


func wires(name: String, region: int, a: Vector3, b: Vector3, sag: float, count: int, gap: float) -> void:
	begin(); paint(IRON.darkened(.3), .7)
	for i: int in count:
		var last := a + Vector3.UP * gap * i
		for k: int in range(1, 25):
			var t := k / 24.0
			var p := a.lerp(b, t) + Vector3.UP * (gap * i - 4.0 * sag * t * (1.0 - t))
			rod(last, p, .013, 4); last = p
	finish(name, region)


func on_wire(a: Vector3, b: Vector3, sag: float, t: float, lift: float) -> Vector3:
	return a.lerp(b, t) + Vector3.UP * (lift - 4.0 * sag * t * (1.0 - t))


func _build() -> void:
	for dir: String in [MODELS, DATA, "res://scenes/world/"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var mats := {}
	for r: String in ["a", "b"]:
		for kind: String in ["surface", "water", "gate"]:
			var m := ShaderMaterial.new(); m.shader = load("res://shaders/city_%s.gdshader" % kind)
			if kind == "surface" and r == "b": m.set_shader_parameter("dead_tint", Color(.92, .94, 1.0))
			if kind == "surface":
				m.set_shader_parameter("stroke_map", load("res://assets/textures/brush_strokes.png"))
				m.set_shader_parameter("noise_map", load("res://assets/textures/noise_grid.png"))
			ResourceSaver.save(m, DATA + "city_%s_%s.tres" % [kind, r]); mats[kind + r] = load(DATA + "city_%s_%s.tres" % [kind, r])
		skins.append(mats["surface" + r])
	var pane := ShaderMaterial.new(); pane.shader = load("res://shaders/city_window.gdshader")
	ResourceSaver.save(pane, DATA + "city_window.tres")
	city = Node3D.new(); city.name = "City"
	solid = StaticBody3D.new(); solid.name = "Solid"; city.add_child(solid); solid.owner = city

	# 바닥과 물
	wall_box("Floor", Vector3(48, 1, 40), Vector3(0, -.5, 0)); wall_box("FloorSecond", Vector3(40, 1, 31), Vector3(0, -.5, -35.5))
	for r: int in 2:
		var water := MeshInstance3D.new(); water.name = ["Water", "WaterSecond"][r]
		var plane := PlaneMesh.new(); plane.size = Vector2(240, 120) if r == 0 else Vector2(360, 240)
		plane.subdivide_depth = 20; plane.subdivide_width = 20
		water.mesh = plane; water.material_override = mats["water" + "ab"[r]]
		water.position = Vector3(0, .012, -17.4 + 60) if r == 0 else Vector3(0, .012, -17.4 - 120)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add(water)

	# 첫 구역을 둘러싼 집들
	house("GatehouseLeft", 0, -11.5, -1.5, -17.4, -11.5, 11.4, CREAM, [0], {cell = 2.0, inner = .55, inner_side = 1})
	house("GatehouseRight", 0, 1.5, 11.0, -17.4, -11.5, 11.4, CREAM, [0], {cell = 1.9, inner = .55, inner_side = 3})
	house("GatehouseMiddle", 0, -1.5, 1.5, -17.4, -11.5, 11.4, CREAM, [0], {base = 3.5, cell = 1.5})
	house("HouseNorthWest", 0, -23, -11.5, -17.4, -11.5, 14.6, ROSE, [0], {cell = 1.9, roof = "gable"})
	house("HouseNorthEast", 0, 11.0, 23, -17.4, -11.5, 18.2, SLATE, [0], {cell = 2.0, floor = 3.0})
	house("HouseWestA", 0, -24, -16.2, -11.5, 1.2, 12.0, SAGE, [1], {cell = 1.95})
	house("HouseWestB", 0, -25, -15.6, 1.2, 11.6, 16.6, OCHRE, [1], {cell = 1.85, floor = 3.0})
	house("HouseWestC", 0, -24, -16.6, 11.6, 21, 10.2, PLUM, [1], {cell = 2.1, roof = "gable"})
	house("HouseEastA", 0, 12.75, 22, -11.5, 8.4, 13.2, ROSE.lerp(OCHRE, .5), [3], {cell = 2.0})
	house("HouseEastB", 0, 14.4, 23, 8.4, 20, 9.6, SAGE.lerp(SLATE, .5), [3, 2], {cell = 1.9, roof = "gable"})
	house("HouseSouthA", 0, -22, -6.2, 19.6, 26, 12.2, SLATE.lerp(CREAM, .4), [2, 0], {cell = 1.9})
	house("HouseSouthB", 0, -6.2, 6.0, 19.9, 27, 15.4, OCHRE.lerp(CREAM, .3), [2, 0], {cell = 2.0, floor = 3.0})
	house("HouseSouthC", 0, 6.0, 23, 19.6, 26, 11.0, PLUM.lerp(ROSE, .5), [2, 0], {cell = 2.0, roof = "gable"})
	# 둘째 구역
	house("HouseCanalA", 1, -24, -14.6, -30, -17.4, 15.2, SLATE, [1], {cell = 1.9})
	house("HouseCanalB", 1, -23, -14.9, -43.2, -30, 11.2, ROSE, [1, 2], {cell = 2.0, roof = "gable"})
	house("HouseCanalC", 1, 14.6, 24, -28, -17.4, 12.2, OCHRE, [3], {cell = 1.9})
	house("HouseCanalD", 1, 14.9, 23, -43.2, -28, 17.8, CREAM.lerp(SAGE, .5), [3, 2], {cell = 1.95, floor = 3.0})
	house("SeaGateLeft", 1, -15.5, -1.5, -45.6, -43.5, 7.0, STONE.lerp(CREAM, .5), [0, 2], {cell = 2.1})
	house("SeaGateRight", 1, 1.5, 6.6, -45.6, -43.5, 7.0, STONE.lerp(CREAM, .5), [0, 2], {cell = 1.9})
	house("SeaGateMiddle", 1, -1.5, 1.5, -45.6, -43.5, 7.0, STONE.lerp(CREAM, .5), [0, 2], {base = 3.5, cell = 1.5, win_h = 1.3})
	house("SeaGateEnd", 1, 10.4, 15.5, -45.6, -43.5, 7.0, STONE.lerp(CREAM, .5), [0, 2], {cell = 1.9})
	house("ClockTower", 1, 6.6, 10.4, -47.0, -43.3, 15.0, STONE.lerp(ROSE, .3), [0, 2], {cell = 1.9, roof = "gable", rise = 3.4, win_w = .36})
	# 멀리 보이는 집들: 안쪽은 보이지 않으므로 간단하게
	var far := [[-36, -27, -12, -2, 21., SLATE], [-38, -28, 6, 17, 24., ROSE], [26, 36, -6, 6, 23., CREAM], [27, 37, 12, 23, 19., OCHRE], [-34, -25, -32, -20, 22., PLUM],
		[27, 36, -36, -24, 25., SAGE], [-14, -3, 31, 39, 22., PLUM], [3, 14, 33, 41, 26., SLATE], [-36, -24, 29, 38, 19., CREAM], [22, 32, 30, 39, 21., ROSE], [-36, -26, -50, -38, 17., OCHRE], [26, 36, -52, -40, 15., SLATE]]
	for i: int in far.size():
		var q: Array = far[i]
		var region := 1 if q[2] < -18 else 0
		house("Far%02d" % i, region, q[0], q[1], q[2], q[3], q[4], (q[5] as Color).darkened(.1), [1, 2, 0] if q[0] < -20 else ([3, 2, 0] if q[0] > 20 else [2, 0]), {cell = 2.3, floor = 3.2, plain = true, ghost = true})

	# 물가의 단상과 오르막
	begin(); paint(STONE, .9, .8)
	box(Vector3(4, 2, 5), Vector3(-10, 1, -2.5)); box(Vector3(4, .4, 6.3246), Vector3(-10, .8103, 2.9368), Vector3(18.435, 0, 0))
	for s: float in [-12.02, -7.98]:
		box(Vector3(.16, .3, 5.1), Vector3(s, 2.0, -2.5))
		var a := Vector3(s, 0, 6); var b := Vector3(s, 2, 0); quad(Vector3(s, 0, 0), a, b, b, Vector3(signf(s + 10), 0, 0), .9); quad(a, Vector3(s, 0, 0), b, b, Vector3(-signf(s + 10), 0, 0), .9)
	paint(STONE.lightened(.1), .85, .6); box(Vector3(4.3, .14, .5), Vector3(-10, 1.96, -4.9))
	for k: int in 13:
		box(Vector3(3.9, .03, .07), Vector3(-10, .225 + k * .145, 5.85 - k * .44), Vector3(18.435, 0, 0))
	paint(IRON, .5)
	for s: float in [-11.9]:
		for k: int in 6:
			rod(Vector3(s, 2, -4.8 + k * .96), Vector3(s, 3, -4.8 + k * .96), .025)
			if k < 5: rod(Vector3(s, 1.9 - k * .4, .3 + k * 1.2), Vector3(s, 2.9 - k * .4, .3 + k * 1.2), .025)
		rod(Vector3(s, 3, -4.9), Vector3(s, 3, 0), .03); rod(Vector3(s, 3, 0), Vector3(s, 1.2, 5.4), .03); rod(Vector3(s, 2.5, -4.9), Vector3(s, 2.5, 0), .016); rod(Vector3(s, 2.5, 0), Vector3(s, .7, 5.4), .016)
	for k: int in 5: rod(Vector3(-11.8 + k * .9, 2, -4.95), Vector3(-11.8 + k * .9, 3, -4.95), .025)
	rod(Vector3(-11.9, 3, -4.95), Vector3(-8.1, 3, -4.95), .03)
	# 배를 묶는 말뚝과 구명환
	paint(WOOD.darkened(.2), .9)
	for p: Vector3 in [Vector3(-12.6, 0, 4.6), Vector3(-12.6, 0, 8.6), Vector3(-12.6, 0, .6)]: tube(.13, .12, 1.15, p)
	finish("Quay", 0)
	wall_box("Quay", Vector3(4, 2, 5), Vector3(-10, 1, -2.5)); wall_box("Slope", Vector3(4, .4, 6.3246), Vector3(-10, .8103, 2.9368), Vector3(18.435, 0, 0))
	begin(); paint(Color(.70, .25, .20), .6)
	for k: int in 16:
		if k % 4 == 0: paint(WHITE, .6)
		elif k % 4 == 1: paint(Color(.70, .25, .20), .6)
		var a := TAU * k / 16; var b := TAU * (k + 1) / 16
		rod(Vector3(cos(a), sin(a), 0) * .3, Vector3(cos(b), sin(b), 0) * .3, .075, 8)
	finish("LifeRing", 0, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-11.8, 2.62, -1.5)))

	# 문틀과 골목 담장
	begin(); paint(STONE.lightened(.08), .85, .7)
	for s: float in [-1, 1]:
		box(Vector3(.5, 3.6, .5), Vector3(s * 1.78, 1.8, -11.35)); box(Vector3(.7, .3, .7), Vector3(s * 1.78, 3.6, -11.35)); box(Vector3(.66, .4, .66), Vector3(s * 1.78, .2, -11.35))
	box(Vector3(4.6, .5, .6), Vector3(0, 4.0, -11.3)); box(Vector3(4.9, .14, .8), Vector3(0, 4.3, -11.25))
	paint(CREAM, .9, 1); quad(Vector3(-1.5, 3.5, -17.4), Vector3(1.5, 3.5, -17.4), Vector3(1.5, 3.5, -11.5), Vector3(-1.5, 3.5, -11.5), Vector3.DOWN, .6)
	finish("FirstGateFrame", 0)
	begin(); paint(STONE.lightened(.08), .85, .7)
	for s: float in [-1, 1]:
		box(Vector3(.5, 3.6, .5), Vector3(s * 1.78, 1.8, -43.35)); box(Vector3(.7, .3, .7), Vector3(s * 1.78, 3.6, -43.35)); box(Vector3(.66, .4, .66), Vector3(s * 1.78, .2, -43.35))
	box(Vector3(4.6, .5, .6), Vector3(0, 4.0, -43.3)); box(Vector3(4.9, .14, .8), Vector3(0, 4.3, -43.25))
	paint(STONE, .9, 1); quad(Vector3(-1.5, 3.5, -45.6), Vector3(1.5, 3.5, -45.6), Vector3(1.5, 3.5, -43.5), Vector3(-1.5, 3.5, -43.5), Vector3.DOWN, .6)
	finish("SeaGateFrame", 1)
	begin(); paint(ROSE.darkened(.15), .95, 1); box(Vector3(.5, 3.7, 9), Vector3(10, 1.85, 3))
	paint(STONE, .9, .6); box(Vector3(.72, .2, 9.2), Vector3(10, 3.8, 3))
	for z: float in [-1.45, 3, 7.45]: box(Vector3(.74, 4.1, .5), Vector3(10, 2.05, z))
	finish("AlleyWall", 0); wall_box("AlleyWall", Vector3(.5, 4, 9), Vector3(10, 2, 3))
	# 골목 위의 빨랫줄
	begin()
	for z: float in [.6, 4.4]:
		paint(IRON, .6); rod(Vector3(10, 4.9, z), Vector3(12.8, 4.9, z), .012, 4); rod(Vector3(10, 3.9, z), Vector3(10, 4.95, z), .03)
		for k: int in 4:
			paint([WHITE, SLATE, ROSE, OCHRE][(k + int(z)) % 4], .95)
			var x := 10.45 + k * .6; var l := [.75, .55, .95, .6][k] as float
			quad(Vector3(x - .22, 4.88 - l, z), Vector3(x + .22, 4.88 - l, z + .04), Vector3(x + .22, 4.88, z), Vector3(x - .22, 4.88, z), Vector3.BACK); quad(Vector3(x + .22, 4.88 - l, z + .03), Vector3(x - .22, 4.88 - l, z - .01), Vector3(x - .22, 4.88, z - .01), Vector3(x + .22, 4.88, z - .01), Vector3.FORWARD)
	finish("Laundry", 0)

	# 가로등. 첫 막대로 가는 길의 하나만 희미하게 살아 있다.
	lamp("LampQuay", 0, Vector3(-4, 0, 4), 4.0, 2.6, .85); lamp("LampSquare", 0, Vector3(5, 0, -3), 4.9); lamp("LampGate", 0, Vector3(-4, 0, -7), 3.8); lamp("LampStart", 0, Vector3(6.5, 0, 15.5), 4.2)
	lamp("LampCanalA", 1, Vector3(9, 0, -25), 4.4); lamp("LampCanalB", 1, Vector3(-10.5, 0, -21.5), 4.2); lamp("LampCanalC", 1, Vector3(8.4, 0, -40.4), 4.0)
	lamp("LampSeaA", 1, Vector3(-4.5, 0, -49.5), 3.6, 2.0); lamp("LampSeaB", 1, Vector3(6.5, 0, -50), 3.6, 2.0)

	# 광장의 물건들
	begin(); paint(WOOD, .6)
	for k: int in 4: box(Vector3(2, .04, .11), Vector3(0, .48, -.2 + k * .135))
	for k: int in 3: box(Vector3(2, .11, .035), Vector3(0, .66 + k * .15, -.31 - k * .025), Vector3(-9, 0, 0))
	paint(IRON, .5)
	for s: float in [-.85, .85]: box(Vector3(.06, .48, .5), Vector3(s, .24, -.02)); box(Vector3(.06, .62, .06), Vector3(s, .72, -.34), Vector3(-9, 0, 0)); box(Vector3(.06, .05, .5), Vector3(s, .68, -.05))
	paint(Color(.45, .27, .18), .6); box(Vector3(.62, .42, .2), Vector3(.55, .72, 0), Vector3(-6, 12, 0)); paint(Color(.75, .62, .35), .4); box(Vector3(.06, .05, .22), Vector3(.42, .78, .03), Vector3(-6, 12, 0))
	finish("BenchWithSuitcase", 0, Transform3D(Basis(Vector3.UP, -.24), Vector3(3, 0, 7))); wall_box("Bench", Vector3(2, .9, .7), Vector3(3, .45, 7), Vector3(0, 166, 0))
	# 버려진 우산
	begin()
	for k: int in 8:
		var a := TAU * k / 8; var b := TAU * (k + 1) / 8
		paint([Color(.72, .24, .22), Color(.66, .20, .19)][k % 2], .6)
		for j: int in 3:
			var r0 := j / 3.0; var r1 := (j + 1) / 3.0
			var p := func(r: float, g: float) -> Vector3: return Vector3(cos(g) * r * .62, .32 * (1.0 - r * r), sin(g) * r * .62)
			var n := Vector3(cos((a + b) * .5) * (r0 + .2), .8, sin((a + b) * .5) * (r0 + .2)).normalized()
			quad(p.call(r1, b), p.call(r1, a), p.call(r0, a), p.call(r0, b), n); quad(p.call(r1, a), p.call(r1, b), p.call(r0, b), p.call(r0, a), -n, .7)
	paint(IRON, .4); rod(Vector3(0, .36, 0), Vector3(0, -.55, 0), .012); rod(Vector3(0, -.55, 0), Vector3(.07, -.6, 0), .018); rod(Vector3(.07, -.6, 0), Vector3(.09, -.5, 0), .018)
	afloat("Umbrella", 0, Vector3(1.9, .42, 4.3), Vector3(118, 30, 0), .02, 2.5, .25)
	# 물에 반쯤 잠긴 피아노
	begin(); var black := Color(.13, .11, .11)
	paint(black, .22); box(Vector3(1.5, 1.2, .5), Vector3(0, .62, -.1)); box(Vector3(1.56, .05, .62), Vector3(0, 1.24, -.06)); box(Vector3(1.5, .12, .34), Vector3(0, .68, .3)); box(Vector3(1.5, .05, .1), Vector3(0, .8, .46))
	for s: float in [-.71, .71]: box(Vector3(.08, .68, .1), Vector3(s, .34, .42)); box(Vector3(.06, .2, .4), Vector3(s, .8, .28))
	box(Vector3(1.3, .36, .02), Vector3(0, 1.04, .17), Vector3(-12, 0, 0))
	paint(WHITE, .3)
	for k: int in 36:
		if k not in [11, 24, 25]: box(Vector3(.035, .02, .2), Vector3(-.65 + k * .0372, .752 - (.012 if k % 7 == 3 else 0.0), .33))
	paint(Color(.05, .05, .05), .3)
	for k: int in 35:
		if k % 7 in [0, 1, 3, 4, 5] and k != 17: box(Vector3(.02, .03, .12), Vector3(-.631 + k * .0372, .775, .29))
	paint(WHITE, .9); box(Vector3(.22, .3, .004), Vector3(-.14, 1.04, .2), Vector3(-12, 3, 0)); box(Vector3(.22, .3, .004), Vector3(.1, 1.03, .2), Vector3(-12, -4, 3))
	finish("SunkenPiano", 0, Transform3D(Basis.from_euler(Vector3(.05, -2.25, .06)), Vector3(8.6, -.13, 12.2))); wall_box("SunkenPiano", Vector3(1.6, 1.3, .9), Vector3(8.6, .6, 12.2), Vector3(0, -129, 0))
	begin(); paint(black, .3); tube(.19, .19, .07, Vector3(0, .46, 0), Vector3.ZERO, 18); paint(Color(.30, .10, .10), .9); tube(.18, .17, .05, Vector3(0, .53, 0), Vector3.ZERO, 18); paint(black, .3)
	for k: int in 3: rod(Vector3(0, .46, 0), Vector3(cos(k * 2.1) * .2, 0, sin(k * 2.1) * .2), .022)
	finish("PianoStool", 0, Transform3D(Basis.from_euler(Vector3(1.4, .4, .3)), Vector3(7.3, .16, 11.2)))
	# 떠다니는 악보
	rng.seed = 77
	var spots := [Vector3(7.5, 0, 12.9), Vector3(6.6, 0, 11.6), Vector3(7.8, 0, 10.6), Vector3(5.4, 0, 12.6), Vector3(6.1, 0, 9.9), Vector3(4.6, 0, 9.6), Vector3(7.1, 0, 8.7), Vector3(-2.3, 0, 10.9), Vector3(-5.6, 0, 9.3), Vector3(-6.4, 0, -4.2), Vector3(2.4, 0, -7.5)]
	for i: int in spots.size():
		begin(); paint(WHITE, .85)
		quad(Vector3(-.15, .012, .21), Vector3(.15, .006, .21), Vector3(.15, .02, -.21), Vector3(-.15, .008, -.21), Vector3.UP)
		paint(Color(.30, .29, .30), .9)
		for k: int in 5:
			for j: int in 4:
				var z := -.16 + k * .075 + j * .009
				quad(Vector3(-.12, .0165, z + .0022), Vector3(.12, .0165, z + .0022), Vector3(.12, .0205, z - .0022), Vector3(-.12, .0205, z - .0022), Vector3.UP)
		afloat("Sheet%02d" % i, 0, spots[i] + Vector3.UP * .018, Vector3(0, rng.randf() * 360, 0), .003, 1.0, .35)
	# 카페
	begin()
	for p: Vector3 in [Vector3(7.3, 0, 4.7), Vector3(8.2, 0, 1.2)]:
		paint(IRON, .5); tube(.2, .2, .03, p); tube(.03, .03, .7, p); paint(STONE.lightened(.2), .35); tube(.36, .36, .03, p + Vector3.UP * .7, Vector3.ZERO, 20)
	chair(Vector3(7.95, 0, 4.9), -100); chair(Vector3(6.75, 0, 4.35), 60); chair(Vector3(8.1, 0, 1.95), 172); chair(Vector3(8.95, 0, .9), -75); chair(Vector3(6.6, .22, 2.3), 35, -93)
	paint(WHITE, .3); tube(.03, .04, .07, Vector3(7.42, .73, 4.62)); tube(.075, .075, .012, Vector3(7.42, .73, 4.62))
	paint(WOOD.darkened(.1), .7)   # 접힌 차양막과 메뉴판
	box(Vector3(.6, .9, .05), Vector3(9.2, .5, 5.9), Vector3(-14, -70, 0)); paint(Color(.14, .17, .16), .9); box(Vector3(.5, .74, .06), Vector3(9.19, .52, 5.9), Vector3(-14, -70, 0))
	finish("Cafe", 0); wall_box("CafeTableA", Vector3(.7, .75, .7), Vector3(7.3, .37, 4.7)); wall_box("CafeTableB", Vector3(.7, .75, .7), Vector3(8.2, .37, 1.2))
	# 전화 부스
	begin(); paint(Color(.20, .33, .36), .45)
	box(Vector3(1.0, .14, 1.0), Vector3(0, .07, 0)); box(Vector3(1.06, .22, 1.06), Vector3(0, 2.42, 0)); box(Vector3(.9, .1, .9), Vector3(0, 2.58, 0))
	for x: float in [-.46, .46]:
		for z: float in [-.46, .46]: box(Vector3(.08, 2.3, .08), Vector3(x, 1.2, z))
	for y: float in [.35, .9, 1.45, 2.0]:
		for s: float in [-.46, .46]:
			box(Vector3(.9, .035, .03), Vector3(0, y, s * (1 if s < 0 else 0) - (0 if s < 0 else 10))); box(Vector3(.03, .035, .9), Vector3(s, y, 0))
	box(Vector3(.86, 2.2, .03), Vector3(0, 1.25, -.44)); box(Vector3(.5, .04, .3), Vector3(0, 1.0, -.3)); paint(Color(.1, .1, .11), .35); box(Vector3(.26, .38, .14), Vector3(0, 1.42, -.36)); rod(Vector3(-.16, 1.3, -.26), Vector3(-.16, 1.55, -.26), .03)
	rod(Vector3(-.16, 1.3, -.26), Vector3(-.05, .5, -.1), .01, 4)
	lamp_node("PhoneBooth", 0, Vector3(8.2, 0, -9.6), Vector3(0, 2.2, 0), Vector3(.16, .05, .16), 1.6, 0.0, Color(1, .87, .66), 5.5, -14)
	wall_box("PhoneBooth", Vector3(1.05, 2.6, 1.05), Vector3(8.2, 1.3, -9.6), Vector3(0, -14, 0))
	# 자전거
	begin()
	for x: float in [-.52, .52]:
		paint(IRON.darkened(.3), .8)
		for k: int in 20: rod(Vector3(x + cos(TAU * k / 20) * .33, .34 + sin(TAU * k / 20) * .33, 0), Vector3(x + cos(TAU * (k + 1) / 20) * .33, .34 + sin(TAU * (k + 1) / 20) * .33, 0), .018, 5)
		paint(STONE.lightened(.2), .3)
		for k: int in 9: rod(Vector3(x, .34, 0), Vector3(x + cos(TAU * k / 9) * .32, .34 + sin(TAU * k / 9) * .32, 0), .003, 3)
	paint(Color(.24, .42, .44), .35)
	for e: Array in [[Vector3(-.52, .34, 0), Vector3(-.22, .78, 0)], [Vector3(-.22, .78, 0), Vector3(.36, .8, 0)], [Vector3(-.05, .3, 0), Vector3(.38, .74, 0)], [Vector3(-.05, .3, 0), Vector3(-.25, .9, 0)], [Vector3(-.52, .34, 0), Vector3(-.05, .3, 0)], [Vector3(.52, .34, 0), Vector3(.34, .98, 0)]]: rod(e[0], e[1], .018)
	paint(WOOD.darkened(.3), .7); box(Vector3(.24, .05, .12), Vector3(-.26, .93, 0)); paint(IRON, .4); rod(Vector3(.33, 1.0, -.26), Vector3(.33, 1.0, .26), .014); paint(WOOD, .8); box(Vector3(.26, .22, .34), Vector3(.56, .86, 0))
	finish("Bicycle", 0, Transform3D(Basis.from_euler(Vector3(-.2, .04, 0)), Vector3(-7.4, .0, -11.05)))
	# 우체통과 나무 상자
	begin(); paint(Color(.62, .22, .18), .45); box(Vector3(.5, .95, .42), Vector3(0, .85, 0)); tube(.25, .25, .42, Vector3(0, 1.32, -.21), Vector3(90, 0, 0), 18); paint(IRON, .5); box(Vector3(.3, .035, .02), Vector3(0, 1.2, .215)); rod(Vector3(-.17, 0, 0), Vector3(-.17, .4, 0), .03); rod(Vector3(.17, 0, 0), Vector3(.17, .4, 0), .03)
	finish("Mailbox", 0, Transform3D(Basis(Vector3.UP, .12), Vector3(3.1, 0, -10.9))); wall_box("Mailbox", Vector3(.55, 1.5, .5), Vector3(3.1, .75, -10.9))
	begin()
	for e: Array in [[Vector3(0, .35, 0), 8.0, .7], [Vector3(.85, .3, .15), -15.0, .6], [Vector3(.3, .95, .05), 25.0, .5]]:
		var keep := at; at = Transform3D(Basis(Vector3.UP, deg_to_rad(e[1])), e[0]); var s: float = e[2]
		paint(WOOD.darkened(.1), .85); box(Vector3.ONE * s * .94, Vector3.ZERO); paint(WOOD.lightened(.08), .8)
		for q: float in [-.5, .5]:
			for w: float in [-.5, .5]:
				box(Vector3(s, .07, .07), Vector3(0, q * (s - .07), w * (s - .07))); box(Vector3(.07, s, .07), Vector3(q * (s - .07), 0, w * (s - .07))); box(Vector3(.07, .07, s), Vector3(q * (s - .07), w * (s - .07), 0))
		at = keep
	finish("Crates", 0, Transform3D(Basis.IDENTITY, Vector3(-14.6, 0, -9.6))); wall_box("Crates", Vector3(1.7, 1.3, .9), Vector3(-14.2, .6, -9.6))
	boat("RowboatQuay", 0, Vector3(-14.1, .02, 6.6), 5, Color(.25, .40, .46)); boat("RowboatCanal", 1, Vector3(-12.2, .02, -34.2), -24, Color(.56, .30, .25))
	tree("TreeSquare", 0, Vector3(-8.2, 0, 14.2)); tree("TreeEast", 0, Vector3(11.6, 0, 16.6), 3.8); tree("TreeCanal", 1, Vector3(-8.6, 0, -40.8)); tree("TreeCanalB", 1, Vector3(12.3, 0, -20.4), 4.6)

	# 광장을 가로지르는 다섯 가닥의 전깃줄과, 음표처럼 내려앉는 새
	var wa := Vector3(-16.2, 7.6, -1.5); var wb := Vector3(12.75, 8.2, -5.5)
	wires("StaffWires", 0, wa, wb, 1.3, 5, .42)
	var birds := grow("Birds", 0, Vector3.ZERO)
	var tune := [[.30, 1], [.36, 3], [.41, 2], [.49, 0], [.55, 1], [.60, 4], [.68, 3]]
	for i: int in tune.size():
		begin(); paint(Color(.16, .17, .22), .8)
		ball(Vector3(.085, .09, .15), Vector3(0, .1, 0)); ball(Vector3.ONE * .065, Vector3(0, .2, .1)); rod(Vector3(0, .1, -.1), Vector3(0, .07, -.3), .03); paint(OCHRE, .6); rod(Vector3(0, .2, .15), Vector3(0, .19, .21), .012)
		finish("Bird%d" % i, 0, Transform3D(Basis(Vector3.UP, -.2 + .5 * (i % 3)), on_wire(wa, wb, 1.3, tune[i][0], .42 * tune[i][1])), birds)
	wires("WiresSouth", 0, Vector3(-15.6, 9.5, 8), Vector3(14.4, 7.5, 13), 1.6, 2, .5); wires("WiresCanal", 1, Vector3(-14.6, 9.0, -24), Vector3(14.6, 8.4, -21), 1.5, 3, .42); wires("WiresCanalB", 1, Vector3(-14.9, 8.2, -38), Vector3(14.9, 9.8, -34), 1.7, 2, .5)

	# 둘째 구역: 멈춘 전차, 정류장, 빈 광고 기둥
	begin(); var body := Color(.64, .48, .28)
	paint(body, .45); box(Vector3(2.1, 1.0, 7.4), Vector3(0, .75, 0)); paint(CREAM, .45); box(Vector3(2.1, .5, 7.4), Vector3(0, 2.55, 0)); paint(body.darkened(.3), .5); box(Vector3(2.0, .14, 7.2), Vector3(0, 2.88, 0)); box(Vector3(1.1, .22, 4.4), Vector3(0, 3.05, 0))
	paint(CREAM, .45)
	for s: float in [-1, 1]:
		for k: int in 8: box(Vector3(.1, 1.1, .14), Vector3(s, 1.78, -3.63 + k * 1.037))
		for k: int in 3: box(Vector3(.14, 1.1, .1), Vector3(-1 + k, 1.78, s * 3.65))
	paint(IRON, .5); box(Vector3(1.9, .4, 5.6), Vector3(0, .2, 0)); rod(Vector3(0, 3.1, .6), Vector3(0, 4.3, -.6), .025); rod(Vector3(0, 4.3, -.6), Vector3(0, 4.9, .5), .025); rod(Vector3(-.6, 4.9, .5), Vector3(.6, 4.9, .5), .025)
	paint(WHITE, .3); tube(.15, .15, .08, Vector3(0, .95, 3.7), Vector3(90, 0, 0), 16); tube(.15, .15, .08, Vector3(0, .95, -3.78), Vector3(90, 0, 0), 16)
	paint(WOOD, .7)
	for k: int in 5: box(Vector3(.7, .08, .4), Vector3(.5, 1.28, -2.6 + k * 1.3)); box(Vector3(.7, .5, .06), Vector3(.5, 1.52, -2.8 + k * 1.3))
	var tram := Transform3D(Basis.from_euler(Vector3(.02, .05, .045)), Vector3(12.4, -.22, -34.2))
	finish("Tram", 1, tram); wall_box("Tram", Vector3(2.2, 3.2, 7.5), Vector3(12.4, 1.5, -34.2), Vector3(0, 2.9, 0))
	for s: float in [-1, 1]:
		for k: int in 7:
			sets[1].centers.append(tram * Vector3(s * 1.0, 1.78, -3.11 + k * 1.037)); sets[1].normals.append((tram.basis * Vector3(s, 0, 0)).normalized()); sets[1].sizes.append(Vector2(.9, 1.08))
	begin(); paint(IRON.lightened(.06), .5)
	for p: Vector3 in [Vector3(-1.4, 0, -.5), Vector3(1.4, 0, -.5), Vector3(-1.4, 0, .5), Vector3(1.4, 0, .5)]: rod(p, p + Vector3.UP * 2.45, .04)
	box(Vector3(3.2, .08, 1.5), Vector3(0, 2.5, 0), Vector3(4, 0, 0)); box(Vector3(2.8, .05, .05), Vector3(0, .9, -.5)); box(Vector3(2.8, .05, .05), Vector3(0, 2.0, -.5)); paint(WOOD, .7); box(Vector3(2.2, .06, .38), Vector3(0, .5, -.25)); paint(IRON, .5); box(Vector3(.06, .5, .3), Vector3(-.9, .25, -.25)); box(Vector3(.06, .5, .3), Vector3(.9, .25, -.25))
	# 벽에 기대 둔 첼로 가방
	paint(Color(.17, .13, .12), .5); var keep2 := at; at = Transform3D(Basis.from_euler(Vector3(-.16, .2, .05)), Vector3(1.0, .0, .12))
	ball(Vector3(.25, .32, .12), Vector3(0, .34, 0)); ball(Vector3(.2, .24, .11), Vector3(0, .78, 0)); ball(Vector3(.07, .36, .07), Vector3(0, 1.15, 0)); at = keep2
	finish("TramStop", 1, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-12.9, 0, -27))); wall_box("TramStop", Vector3(1.1, 2.5, 3.0), Vector3(-13.1, 1.25, -27))
	begin(); paint(SAGE.darkened(.3), .6); tube(.62, .62, .3, Vector3.ZERO, Vector3.ZERO, 24); paint(WHITE.darkened(.2), .95, .6); tube(.55, .55, 2.5, Vector3.UP * .3, Vector3.ZERO, 24)
	paint(SAGE.darkened(.3), .6); tube(.68, .68, .14, Vector3.UP * 2.8, Vector3.ZERO, 24); tube(.6, .12, .5, Vector3.UP * 2.94, Vector3.ZERO, 24); ball(Vector3.ONE * .12, Vector3.UP * 3.5)
	for k: int in 7:
		var a := k * .9; paint([ROSE, OCHRE, SLATE, WHITE][k % 4], .9); box(Vector3(.42, .6, .02), Vector3(sin(a) * .56, 1.15 + .75 * (k % 2), cos(a) * .56), Vector3(0, rad_to_deg(a), rng.randf_range(-5, 5)))
	finish("PosterColumn", 1, Transform3D(Basis.IDENTITY, Vector3(-10, 0, -38 + 1.2))); wall_box("PosterColumn", Vector3(1.1, 3, 1.1), Vector3(-10, 1.5, -36.8))
	# 시계탑의 문자판
	var clock := Node3D.new(); clock.name = "Clock"; clock.position = Vector3(8.5, 12.9, -43.22); clock.set_script(load("res://scripts/world/tower_clock.gd")); clock.set("region", 1); add(clock)
	begin(); paint(STONE, .8); tube(1.16, 1.16, .12, Vector3(0, 0, -.1), Vector3(90, 0, 0), 36); paint(WHITE, .6); tube(1.02, 1.02, .05, Vector3(0, 0, .02), Vector3(90, 0, 0), 36); paint(IRON, .6)
	for k: int in 12:
		var a := TAU * k / 12; box(Vector3(.05, .2 if k % 3 == 0 else .11, .03), Vector3(sin(a) * .86, cos(a) * .86, .09), Vector3(0, 0, -rad_to_deg(a)))
	finish("ClockFace", 1, Transform3D.IDENTITY, clock)
	for e: Array in [["HourHand", .5, .075], ["MinuteHand", .8, .05]]:
		begin(); paint(IRON.darkened(.3), .5); box(Vector3(e[2], e[1] + .12, .02), Vector3(0, e[1] * .5 - .06, .12 if e[0] == "HourHand" else .15)); finish(e[0], 1, Transform3D.IDENTITY, clock)
	# 바다: 등대와 부표
	begin(); paint(WHITE, .8, .6); tube(2.1, 1.4, 15, Vector3.ZERO, Vector3.ZERO, 24)
	paint(Color(.62, .24, .22), .8, .6); tube(1.93, 1.76, 3.0, Vector3.UP * 3.4, Vector3.ZERO, 24); tube(1.66, 1.5, 3.0, Vector3.UP * 9.2, Vector3.ZERO, 24)
	paint(IRON, .5); tube(1.9, 1.9, .3, Vector3.UP * 15, Vector3.ZERO, 24); tube(1.35, .1, 1.3, Vector3.UP * 17.2, Vector3.ZERO, 20); paint(STONE, .9, .8); tube(5, 3.6, .9, Vector3.UP * -.3, Vector3.ZERO, 18)
	lamp_node("Lighthouse", 1, Vector3(-17, 0, -96), Vector3(0, 16.3, 0), Vector3(.85, .85, .85), 3.0, .7, Color(1, .84, .58), 26)
	begin(); paint(Color(.68, .26, .2), .5); tube(.45, .3, .5, Vector3(0, -.12, 0), Vector3.ZERO, 16); rod(Vector3(0, .3, 0), Vector3(0, 1.4, 0), .035); ball(Vector3.ONE * .13, Vector3(0, 1.45, 0)); afloat("Buoy", 1, Vector3(-7, 0, -58), Vector3(0, 0, 6), .06, 5.0, .2)

	# 창문
	for r: int in 2:
		ResourceSaver.save(sets[r], DATA + "windows_%s.res" % "ab"[r], ResourceSaver.FLAG_COMPRESS)
		var panes := MultiMeshInstance3D.new(); panes.name = ["Windows", "WindowsSecond"][r]; panes.set_script(load("res://scripts/world/city_windows.gd"))
		panes.set("windows", load(DATA + "windows_%s.res" % "ab"[r])); panes.set("glass", load(DATA + "city_window.tres")); panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; panes.set("region", r)
		add(panes)
	var packed := PackedScene.new(); packed.pack(city)
	var error := ResourceSaver.save(packed, "res://scenes/world/city.tscn")
	print("도시 저장: ", error_string(error), ", 물건 ", city.get_child_count(), ", 창문 ", sets[0].centers.size(), " + ", sets[1].centers.size())
	city.free()
	quit()
