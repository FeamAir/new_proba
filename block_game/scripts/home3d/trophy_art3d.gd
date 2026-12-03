extends "res://scripts/home3d/kit.gd"
## 3D-короны глав с самоцветами залов (Cascado 0.22; до 0.22 — 10 кубков залов) — тот же замысел,
## что у 2D-рисунков (scripts/trophies.gd). Корона строится из простых фигур и тел вращения; размеры —
## в «единицах» 2D-рисунка (100 единиц = 0,32 м).
##
## Как кубки остаются лёгкими для телефона:
##   * свои материалы-шейдеры БЕЗ источников света: металл, камень, стекло, силуэт — блеск, грани,
##     «бегущий» отблеск и мерцание граней считаются в шейдере по нормали (как matcap), свечение — яркостью;
##   * цвет каждой детали записан в цвет вершин, поэтому все неподвижные детали всех кубков с одним
##     материалом склеиваются в ОДНУ сетку (merge_static): вся полка — несколько вызовов отрисовки;
##   * сетки и материалы создаются один раз за игру (статический кэш).
## Цвет вершины .a — «характер» поверхности: металл 1.0, эмаль 0.55, бархат 0.15; у камня a < 0.6 — радуга.

const U := 0.0032
## Высота кубка (м) при масштабе 1
const TROPHY_H := 100.0 * U

static var _tm := {}
static var _paint := {}

## Силуэт непройденного зала: все детали — этим цветом и материалом «призрака»
var _ghost := false
var _ghost_col := Color(1, 1, 1)
## Детали, которые двигаются (их не склеиваем): узлы
var moving := []
## Высокое качество: ореолы и анимации деталей (в простом — без них)
var high_fx := true


# ---------- Материалы ----------

const SH_METAL := """
shader_type spatial;
render_mode unshaded;
uniform float glint = 1.0;
uniform float light = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 base = COLOR.rgb;
	float sh = COLOR.a;
	// «хром» как у игрушки: светлое небо сверху, тонкая линия горизонта, тёмная полоса под ней, отсвет пола
	float up = n.y + 0.3 * n.x;
	vec3 ground = base * mix(0.62, 0.7, sh);
	vec3 dark = base * mix(0.55, 0.22, sh);
	vec3 sky = mix(base, vec3(1.0), 0.42 * sh);
	vec3 c = mix(ground, dark, smoothstep(-0.65, -0.25, up));
	c = mix(c, base * mix(0.85, 0.92, sh), smoothstep(-0.12, 0.18, up));
	c = mix(c, sky, smoothstep(0.38, 0.82, up));
	c += mix(base, vec3(1.0), 0.6) * 0.42 * sh * smoothstep(0.07, 0.0, abs(up + 0.05));
	vec3 hv = normalize(vec3(-0.35, 0.55, 0.75) + vec3(0.0, 0.0, 1.0));
	c += vec3(1.0) * pow(max(dot(n, hv), 0.0), mix(6.0, 70.0, sh)) * mix(0.12, 0.9, sh);
	float fr = 1.0 - clamp(n.z, 0.0, 1.0);
	c += mix(base, vec3(1.0), 0.3) * fr * fr * mix(0.5, 0.22, sh);
	float sweep = fract(TIME * 0.1 + (wp.x * 0.8 + wp.y * 0.55 + wp.z * 0.35) * 0.32);
	c += vec3(1.0, 0.95, 0.82) * smoothstep(0.03, 0.0, abs(sweep - 0.5)) * glint * sh;
	ALBEDO = min(c * light, vec3(1.25));
}
"""

const SH_GEM := """
shader_type spatial;
render_mode unshaded;
uniform float sparkle = 1.0;
uniform float light = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
vec3 hue(float h) { return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 base = COLOR.rgb;
	if (COLOR.a < 0.6) {
		base = mix(hue(fract(TIME * 0.07 + lp.x * 2.5 + lp.y * 1.5)), vec3(1.0), 0.22);
	}
	float f = dot(n, normalize(vec3(-0.35, 0.6, 0.7)));
	vec3 c = base * (0.5 + 0.7 * max(f, 0.0)) + base * 0.3;
	float fr = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.0);
	c = mix(c, base * 1.6 + 0.12, fr * 0.6);
	float h = fract(sin(dot(floor(n * 4.0 + 0.5), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float tw = pow(max(0.0, sin(TIME * (1.1 + h * 2.0) + h * 40.0)), 18.0);
	c += vec3(1.0) * tw * 1.5 * sparkle;
	c += vec3(1.0) * pow(max(dot(n, normalize(vec3(-0.3, 0.45, 1.0))), 0.0), 36.0) * 1.1;
	ALBEDO = min(c * light, vec3(1.25));
}
"""

const SH_GLASS := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back;
uniform float light = 1.0;
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 base = COLOR.rgb;
	float fr = pow(1.0 - clamp(abs(n.z), 0.0, 1.0), 1.4);
	vec3 c = base * 0.9 + vec3(0.5) * fr;
	float sp = pow(max(dot(n, normalize(vec3(-0.4, 0.5, 0.9))), 0.0), 28.0);
	float streak = smoothstep(0.07, 0.0, abs(n.x + 0.5)) * smoothstep(-0.2, 0.3, n.z);
	c += vec3(1.0) * (sp * 1.4 + streak * 0.7);
	ALBEDO = min(c * light, vec3(1.25));
	ALPHA = clamp(COLOR.a * (0.55 + 0.45 * fr) + sp + streak * 0.5, 0.0, 1.0);
}
"""

const SH_GHOST := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform float light = 1.0;
void fragment() {
	vec3 n = normalize(NORMAL);
	float fr = pow(1.0 - clamp(n.z, 0.0, 1.0), 1.6);
	ALBEDO = (COLOR.rgb * 0.7 + vec3(0.3) * fr) * light;
	ALPHA = 0.2 + 0.5 * fr;
}
"""


static func _shader_mat(code: String, key: String) -> ShaderMaterial:
	if _tm.has(key):
		return _tm[key]
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_meta("merge", true)
	_tm[key] = m
	return m


## Тонкая обводка кубков (у домов — 0.012 м; кубок маленький — тоньше)
static func trophy_outline() -> StandardMaterial3D:
	if _tm.has("outline"):
		return _tm["outline"]
	var o := StandardMaterial3D.new()
	o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	o.cull_mode = BaseMaterial3D.CULL_FRONT
	o.grow = true
	o.grow_amount = 0.0045
	o.albedo_color = OUT
	_tm["outline"] = o
	return o


static func metal_mat() -> ShaderMaterial:
	var m := _shader_mat(SH_METAL, "metal")
	if m.next_pass == null:
		m.next_pass = trophy_outline()
	return m


static func gem_mat() -> ShaderMaterial:
	var m := _shader_mat(SH_GEM, "gem")
	if m.next_pass == null:
		m.next_pass = trophy_outline()
	return m


static func glass_mat() -> ShaderMaterial:
	return _shader_mat(SH_GLASS, "glass")


static func ghost_mat() -> ShaderMaterial:
	return _shader_mat(SH_GHOST, "ghost")


## Качество и яркость комнаты: в простом качестве без бегущего отблеска и мерцания граней
static func set_trophy_quality(high: bool, light := 1.0) -> void:
	metal_mat().set_shader_parameter("glint", 1.0 if high else 0.0)
	gem_mat().set_shader_parameter("sparkle", 1.0 if high else 0.35)
	for k in ["metal", "gem", "glass", "ghost"]:
		if _tm.has(k):
			(_tm[k] as ShaderMaterial).set_shader_parameter("light", light)


# ---------- Сетки с цветом в вершинах ----------

## Копия сетки с цветом col в каждой вершине (кэш)
static func painted(mesh: Mesh, col: Color) -> ArrayMesh:
	var key := [mesh, col, "p"]
	if _paint.has(key):
		return _paint[key]
	var am := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var cols := PackedColorArray()
		cols.resize(n)
		cols.fill(col)
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_TANGENT] = null
		_ensure_index(arr, n)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_paint[key] = am
	return am


## У всех сеток кубков — массив индексов (склейка merge_static теряет треугольники, если у одних
## сеток индексы есть, а у других нет)
static func _ensure_index(arr: Array, n: int) -> void:
	var idx = arr[Mesh.ARRAY_INDEX]
	if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
		return
	var ix := PackedInt32Array()
	ix.resize(n)
	for i in n:
		ix[i] = i
	arr[Mesh.ARRAY_INDEX] = ix


## Гранёная копия сетки: каждая грань плоская (камни), цвет col (кэш)
static func faceted(mesh: Mesh, col: Color) -> ArrayMesh:
	var key := [mesh, col, "f"]
	if _paint.has(key):
		return _paint[key]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nv = arr[Mesh.ARRAY_NORMAL]
		var idx = arr[Mesh.ARRAY_INDEX]
		var order := PackedInt32Array()
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			order = idx
		else:
			for i in v.size():
				order.append(i)
		for i in range(0, order.size() - 2, 3):
			var a := v[order[i]]
			var b := v[order[i + 1]]
			var c := v[order[i + 2]]
			var fn := (b - a).cross(c - a)
			if fn.length() < 1e-10:
				continue
			fn = fn.normalized()
			if nv is PackedVector3Array and (nv as PackedVector3Array).size() == v.size():
				var avg: Vector3 = nv[order[i]] + nv[order[i + 1]] + nv[order[i + 2]]
				if avg.dot(fn) < 0.0:
					fn = -fn
			for p in [a, b, c]:
				verts.append(p)
				norms.append(fn)
	var cols := PackedColorArray()
	cols.resize(verts.size())
	cols.fill(col)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	_ensure_index(out, verts.size())
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	_paint[key] = am
	return am


## Профиль 2D-рисунка [Vector2(радиус, y2d)] (y2d вниз, основание 50) -> профиль для lathe (м, снизу вверх)
static func prof(pts: Array) -> Array:
	var out := []
	for p in pts:
		out.append(Vector2(p.x * U, (50.0 - p.y) * U))
	return out


static func lathe_u(pts: Array, segs := 24) -> ArrayMesh:
	var key := ["lu", pts, segs]
	if _tm.has(key):
		return _tm[key]
	var m := lathe(prof(pts), segs)
	_tm[key] = m
	return m


## Точка 2D-рисунка (x, y2d) в 3D (z — вперёд)
static func p3(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x * U, (50.0 - y) * U, z * U)


# ---------- Детали ----------

## Деталь кубка: kind — "metal" / "enamel" / "velvet" / "gem" (гранёный) / "gem_s" (гладкий) /
## "rainbow" / "glass" / "glow"
func part(p: Node3D, mesh: Mesh, kind: String, col: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var m: Mesh
	var mt: Material
	if _ghost:
		m = painted(mesh, _ghost_col)
		mt = ghost_mat()
	else:
		match kind:
			"metal":
				m = painted(mesh, Color(col, 1.0))
				mt = metal_mat()
			"enamel":
				m = painted(mesh, Color(col, 0.55))
				mt = metal_mat()
			"velvet":
				m = painted(mesh, Color(col, 0.15))
				mt = metal_mat()
			"gem":
				m = faceted(mesh, Color(col, 1.0))
				mt = gem_mat()
			"gem_s":
				m = painted(mesh, Color(col, 1.0))
				mt = gem_mat()
			"rainbow":
				m = faceted(mesh, Color(col, 0.3))
				mt = gem_mat()
			"glass":
				m = painted(mesh, col)
				mt = glass_mat()
			"glow_soft":
				m = mesh
				mt = glow_mat(col, 0.9)
			_:
				m = mesh
				mt = glow_mat(col, 1.5)
	var mi := put(p, m, mt, pos, rot, scl)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Камень «бриллиант» (круглый, 8 граней), площадкой к зрителю (+Z)
static func brilliant(segs := 8) -> ArrayMesh:
	var key := ["brill", segs]
	if _tm.has(key):
		return _tm[key]
	var m := lathe([Vector2(0, -0.55), Vector2(1, 0), Vector2(0.92, 0.16), Vector2(0.58, 0.34), Vector2(0, 0.34)], segs)
	_tm[key] = m
	return m


## Кристалл: шестигранная призма с острым верхом (высота 1, радиус 1)
static func crystal_mesh() -> ArrayMesh:
	if _tm.has("cryst"):
		return _tm["cryst"]
	var m := lathe([Vector2(0, 0), Vector2(0.85, 0), Vector2(1, 0.12), Vector2(1, 0.7), Vector2(0, 1.0)], 6)
	_tm["cryst"] = m
	return m


func gem(p: Node3D, pos: Vector3, r: float, col: Color, kind := "gem", tilt := Vector3.ZERO, segs := 8) -> MeshInstance3D:
	return part(p, brilliant(segs), kind, col, pos, Vector3(PI / 2.0, 0, 0) + tilt, Vector3(r, r, r))


func crystal3(p: Node3D, base: Vector3, h: float, r: float, rot: Vector3, col: Color, kind := "gem") -> MeshInstance3D:
	return part(p, crystal_mesh(), kind, col, base, rot, Vector3(r, h, r))


## Плоская фигура с объёмом (из 2D-контура в единицах рисунка), лицом к +Z
func flat(p: Node3D, poly: PackedVector2Array, depth: float, kind: String, col: Color, pos: Vector3, rot := Vector3.ZERO, key := "") -> MeshInstance3D:
	var mesh: ArrayMesh
	var k := ["flat", key if key != "" else str(poly), depth]
	if _tm.has(k):
		mesh = _tm[k]
	else:
		var pts := PackedVector2Array()
		for q in poly:
			pts.append(Vector2(q.x * U, -q.y * U))
		mesh = extrude(pts, depth * U)
		_tm[k] = mesh
	return part(p, mesh, kind, col, pos, rot)


## Гранёная фигура с фаской (сердце): контур на «поясе», спереди и сзади — уменьшенная площадка
func beveled(p: Node3D, poly: PackedVector2Array, depth: float, inset: float, kind: String, col: Color, pos: Vector3, key: String) -> MeshInstance3D:
	var k := ["bev", key, depth, inset]
	var mesh: ArrayMesh
	if _tm.has(k):
		mesh = _tm[k]
	else:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c2 := Vector2.ZERO
		for q in poly:
			c2 += q
		c2 /= poly.size()
		var outer := []
		var front := []
		var back := []
		for q in poly:
			outer.append(Vector3(q.x * U, -q.y * U, 0))
			var iq := c2 + (q - c2) * inset
			front.append(Vector3(iq.x * U, -iq.y * U, depth * U * 0.5))
			back.append(Vector3(iq.x * U, -iq.y * U, -depth * U * 0.5))
		var idx := Geometry2D.triangulate_polygon(poly)
		for i in range(0, idx.size(), 3):
			_ftri(st, front[idx[i]], front[idx[i + 1]], front[idx[i + 2]], Vector3(0, 0, 1))
			_ftri(st, back[idx[i]], back[idx[i + 1]], back[idx[i + 2]], Vector3(0, 0, -1))
		var cc := Vector3(c2.x * U, -c2.y * U, 0)
		for i in poly.size():
			var j := (i + 1) % poly.size()
			for side in [front, back]:
				var a: Vector3 = outer[i]
				var b: Vector3 = outer[j]
				var cq: Vector3 = side[j]
				var d: Vector3 = side[i]
				var outd: Vector3 = ((a + b) * 0.5 - cc).normalized() + Vector3(0, 0, signf(d.z)) * 0.6
				_ftri(st, a, b, cq, outd)
				_ftri(st, a, cq, d, outd)
		mesh = st.commit()
		_tm[k] = mesh
	return part(p, mesh, kind, col, pos)


static func _ftri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-12:
		return
	if n.dot(outward) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	# Godot: лицевая сторона — по часовой (как в kit.tri): нормаль против (b-a)x(c-a)
	n = n.normalized()
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(c)
	st.set_normal(n)
	st.add_vertex(b)


## Ручка: трубка по точкам 2D-рисунка (z — вперёд/назад)
func handle(p: Node3D, pts2: Array, r: float, col: Color, z := 0.0, kind := "metal") -> MeshInstance3D:
	var key := ["h", pts2, r, z]
	var mesh: ArrayMesh
	if _tm.has(key):
		mesh = _tm[key]
	else:
		var pts := []
		for q in pts2:
			pts.append(p3(q.x, q.y, z))
		mesh = tube(pts, r * U, r * U, 7)
		_tm[key] = mesh
	return part(p, mesh, kind, col)


static func arc2(c: Vector2, rx: float, ry: float, a0: float, a1: float, n := 10) -> Array:
	var out := []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out


# ---------- 0.22: корона главы и самоцветы ----------

## Радиус обруча короны и высота подушки (единицы рисунка)
const CROWN_R := 33.0
const CROWN_BASE := 18.0
const CROWN_BAND := 13.0
## Передние зубцы с гнёздами: углы от -FRONT_ARC до +FRONT_ARC (к зрителю — +Z)
const FRONT_ARC := 1.2


## Угол зубца с гнездом k (1..10): слева направо, как в 2D (scripts/trophies.gd)
static func socket_angle(k: int) -> float:
	return lerpf(-FRONT_ARC, FRONT_ARC, (clampi(k, 1, 10) - 1) / 9.0)


## Построить корону главы ch в узле p: основание — в начале координат, «лицо» — к +Z.
## filled — сколько гнёзд с самоцветами (1..filled); appearing — гнёзда, где самоцвет сейчас «вскочит»
## (узел gem_k создаётся, но двигается отдельно — его масштаб задаёт полка); ghost — силуэт цвета col.
func crown(p: Node3D, ch: int, filled: int, ghost := false, col := Color(1, 1, 1), appearing := []) -> void:
	_ghost = ghost
	_ghost_col = col
	var metal := Chapters.crown_metal(ch)
	var cush: Color = Trophies2D.CUSHIONS[(maxi(1, ch) - 1) % Trophies2D.CUSHIONS.size()]
	# бархатная подушка с золотыми кисточками
	part(p, sphere(1.0, 22), "velvet", cush, Vector3(0, 9.5 * U, 0), Vector3.ZERO, Vector3(40, 10, 34) * U)
	for i in 4:
		var c := Vector3([-1, 1, 1, -1][i] * 32, 7, [-1, -1, 1, 1][i] * 26) * U
		part(p, sphere(2.6 * U, 8), "metal", metal, c)
		part(p, cyl(0.9 * U, 2.6 * U, 7 * U, 8), "metal", metal.darkened(0.1), c + Vector3(0, -4.5, 0) * U)
	var cr := node(p, Vector3(0, CROWN_BASE * U, 0))
	cr.name = "crown"
	# обруч: кольцо с толщиной (тело вращения)
	part(cr, lathe([Vector2(CROWN_R * U, 0), Vector2((CROWN_R + 1.6) * U, 0.0), Vector2((CROWN_R + 1.6) * U, CROWN_BAND * U),
		Vector2(CROWN_R * U, CROWN_BAND * U), Vector2((CROWN_R - 1.0) * U, CROWN_BAND * 0.5 * U), Vector2(CROWN_R * U, 0.0001)], 28), "metal", metal)
	# кант снизу и сверху
	for y in [0.6, CROWN_BAND - 0.6]:
		part(cr, torus((CROWN_R + 0.6) * U, (CROWN_R + 2.6) * U, 28), "metal", metal.lightened(0.12), Vector3(0, y * U, 0))
	var tooth_hi := PackedVector2Array([Vector2(-4.4, 0), Vector2(4.4, 0), Vector2(4.4, -13), Vector2(1.8, -22), Vector2(0, -26), Vector2(-1.8, -22), Vector2(-4.4, -13)])
	var tooth_lo := PackedVector2Array([Vector2(-4.4, 0), Vector2(4.4, 0), Vector2(4.4, -8), Vector2(1.6, -14), Vector2(0, -17), Vector2(-1.6, -14), Vector2(-4.4, -8)])
	# передние зубцы с гнёздами самоцветов
	for k in range(1, 11):
		var b := socket_angle(k)
		var tall := k % 2 == 0
		var t := node(cr, Vector3(sin(b) * (CROWN_R + 0.8) * U, (CROWN_BAND - 1.0) * U, cos(b) * (CROWN_R + 0.8) * U))
		t.rotation = Vector3(-0.08, b, 0)
		t.name = "tooth_%d" % k
		flat(t, tooth_hi if tall else tooth_lo, 2.6, "metal", metal, Vector3.ZERO, Vector3.ZERO, "c_tooth_hi" if tall else "c_tooth_lo")
		var top := 26.0 if tall else 17.0
		part(t, sphere(1.7 * U, 8), "metal", Color("#FFF6E8") if not tall else metal.lightened(0.35), Vector3(0, (top + 1.2) * U, 0))
		var sy := (12.0 if tall else 7.0) * U
		# гнездо: ободок и тёмная лунка
		part(t, torus(3.9 * U, 5.5 * U, 14), "metal", metal.darkened(0.2), Vector3(0, sy, 1.5 * U), Vector3(PI / 2.0, 0, 0))
		part(t, cyl(4.0 * U, 4.0 * U, 1.0 * U, 12), "enamel", Color("#1A0F2E"), Vector3(0, sy, 1.4 * U), Vector3(PI / 2.0, 0, 0))
		if k <= filled and not _ghost:
			var gn := node(t, Vector3(0, sy, 2.2 * U))
			gn.name = "gem_%d" % k
			gem(gn, Vector3.ZERO, 4.3 * U, Chapters.gem_color(Chapters.gem_id(ch, k)), "gem", Vector3.ZERO, 8)
			if appearing.has(k):
				gn.scale = Vector3.ONE * 0.001
				moving.append(gn)
	# задние зубцы (без гнёзд)
	for i in 7:
		var b := lerpf(FRONT_ARC + 0.42, TAU - FRONT_ARC - 0.42, i / 6.0)
		var t := node(cr, Vector3(sin(b) * (CROWN_R + 0.4) * U, (CROWN_BAND - 1.0) * U, cos(b) * (CROWN_R + 0.4) * U))
		t.rotation = Vector3(0.08, b, 0)
		flat(t, tooth_lo, 2.4, "metal", metal.darkened(0.08), Vector3.ZERO, Vector3.ZERO, "c_tooth_lo_b")
	# корона собрана — мягкое сияние
	if filled >= 10 and not _ghost and high_fx:
		halo(p, Vector3(0, (CROWN_BASE + 14.0) * U, 4.0 * U), 0.34, Color(Trophies2D.crown_glow(ch), 0.4))
	_ghost = false


## Анимация детали; в простом качестве детали неподвижны (склеиваются с остальными)
func _anim(n: Node3D, k: String, params := {}) -> void:
	if _ghost or not high_fx:
		return
	anim(n, k, params)
	moving.append(n)


func _leaf_poly() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 9:
		var u := i / 8.0
		pts.append(Vector2(u * 16.0, sin(u * PI) * 4.5))
	for i in range(7, 0, -1):
		var u := i / 8.0
		pts.append(Vector2(u * 16.0, -sin(u * PI) * 4.5))
	return pts


const Chapters := preload("res://scripts/chapters.gd")
const Trophies2D := preload("res://scripts/trophies.gd")
