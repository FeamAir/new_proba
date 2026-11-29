extends RefCounted
## Cascado 0.19: «сторож» 3D-дома — страховка от чёрного экрана вместо дома (жалоба закрытого теста:
## планшет Samsung, после возврата с уровня 3D-картинка стала чёрной, кнопки поверх работали, помог только
## перезапуск игры).
##
## Когда проверяем: при каждом показе главного экрана (вход в режим «home»: после уровня, карты, гардероба,
## кузницы, экрана загрузки), после возврата приложения (APPLICATION_RESUMED / FOCUS_IN), после смены размера
## окна. Проверка идёт не сразу, а когда дом уже спокойно показан: загрузки нет, затемнение и фон загрузки
## погасли, прошло CHECK_FRAMES кадров (и не меньше CHECK_SEC секунд) — картинка точно успела нарисоваться.
##
## Что проверяем (по порядку, первая же беда — причина):
##   «устройство»: SubViewport и комната есть и в дереве, дом построен (room.built), размер картинки — какой
##     нужен (home3d.wanted_size()) и не больше MAX_SIDE, картинка обновляется каждый кадр (UPDATE_ALWAYS),
##     комната считается (не выключена), камера дома — главная и её положение — числа (не NaN / бесконечность);
##   «шаг дома не доходит до конца»: home3d._process начинается (begin_frame), но не доходит до конца
##     (end_frame) STALL_FRAMES кадров подряд — так бывает при ошибке скрипта каждый кадр, и тогда дом
##     навсегда остаётся под тёмным затемнением (fade = 1);
##   «картинка»: текстура SubViewport читается (раз за проверку, это недорого) и уменьшается до 24×40 точек:
##     если она одного цвета (разброс яркости < FLAT) или вся тёмная (ярче DARK нет ни точки) — 3D не рисуется.
##     Если картинку прочитать нельзя (тесты без экрана) — этот шаг пропускается.
##
## Что делаем, если беда (тихо, без сообщений игроку):
##   1-й раз — дом пересоздаётся: старый освобождается, новый строится через экран загрузки 0.19;
##   2-й раз подряд — то же, но в «простом» качестве (другие шейдеры, без MSAA, меньше картинка);
##   3-й раз подряд — до конца этого запуска игры запасной 2D-дом (в сохранение не пишется: при следующем
##     запуске снова 3D). Удачная проверка обнуляет счёт. Игрок сам сменил качество в паузе — тоже.

## Через сколько кадров спокойного показа проверять картинку (и не раньше чем через CHECK_SEC секунд)
const CHECK_FRAMES := 12
const CHECK_SEC := 0.25
## Сколько кадров подряд шаг дома может не доходить до конца
const STALL_FRAMES := 30
## Картинка «одного цвета»: разброс яркости точек меньше этого
const FLAT := 0.004
## Картинка «вся тёмная»: ни одной точки ярче этого
const DARK := 0.05
## Больше этой стороны картинки дома не бывает (любая видеокарта держит текстуры 4096)
const MAX_SIDE := 4096

var h                       # scripts/home3d/home3d.gd
## Проверка запрошена (причина: "show", "resume", "resize", "repair") и ждёт спокойного показа
var pending := ""
var _wait_frames := 0
var _wait_sec := 0.0
var _begun := 0             # кадров подряд, где шаг дома начался, но не закончился
var _in_frame := false
## Сколько бед подряд (сбрасывается удачной проверкой)
var fails := 0
## Для тестов и отчётов: проверок, удачных, починок, последняя беда, история
var checks := 0
var passed := 0
var repairs := 0
var last_reason := ""
var history: Array = []
## Для тестов: вместо чтения картинки — своя функция (vp) -> 1 хорошо / 0 плохо / -1 неизвестно
var probe_override := Callable()


func _init(home) -> void:
	h = home


## Попросить проверку (при показе дома, после возврата приложения и т.п.)
func request(why: String) -> void:
	if pending == "" or why == "repair":
		pending = why
	_wait_frames = 0
	_wait_sec = 0.0


## Начало шага дома в режиме «home» (home3d._process)
func begin_frame() -> void:
	if _in_frame:
		_begun += 1  # прошлый шаг не дошёл до end_frame
	_in_frame = true
	if _begun >= STALL_FRAMES:
		_begun = 0
		_in_frame = false
		_fail("stalled")


## Шаг дома дошёл до конца
func end_frame(delta: float) -> void:
	_in_frame = false
	_begun = 0
	if pending == "":
		return
	if h.loader != null or h.fade > 0.05 or h.load_fade > 0.0 or not h.showing():
		_wait_frames = 0
		_wait_sec = 0.0
		return
	_wait_frames += 1
	_wait_sec += delta
	if _wait_frames < CHECK_FRAMES or _wait_sec < CHECK_SEC:
		return
	check_now()


## Шаг дома вне режима «home» (уровень, карта...): незаконченный шаг дома не считается
func reset_frame() -> void:
	_in_frame = false
	_begun = 0


## Проверить сейчас. Возвращает "" (всё хорошо) или причину беды (и уже начата починка).
func check_now() -> String:
	var why := pending
	pending = ""
	checks += 1
	var bad := diagnose()
	if bad == "":
		passed += 1
		fails = 0
		_note("ok (%s)" % why)
		return ""
	_fail(bad)
	return bad


## Что не так с 3D-домом на экране «Дом» ("" — всё хорошо)
func diagnose() -> String:
	var vp: SubViewport = h.vp
	var room = h.room
	if vp == null or not is_instance_valid(vp) or not vp.is_inside_tree():
		return "no_viewport"
	if room == null or not is_instance_valid(room) or not room.is_inside_tree() or room.get_parent() != vp:
		return "no_room"
	if not room.built:
		return "not_built"
	var want: Vector2i = h.wanted_size()
	if vp.size != want:
		return "size %s != %s" % [vp.size, want]
	if vp.size.x < 64 or vp.size.y < 64 or vp.size.x > MAX_SIDE or vp.size.y > MAX_SIDE:
		return "bad_size %s" % vp.size
	if vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		return "not_updating"
	if room.process_mode == Node.PROCESS_MODE_DISABLED:
		return "room_paused"
	var cam: Camera3D = room.cam
	if cam == null or not is_instance_valid(cam) or not cam.current or cam.get_viewport() != vp:
		return "no_camera"
	if not _finite(cam.global_transform):
		return "camera_nan"
	var pic := probe(vp)
	if pic == 0:
		return "black_picture"
	return ""


static func _finite(t: Transform3D) -> bool:
	for v in [t.origin, t.basis.x, t.basis.y, t.basis.z]:
		if not (is_finite(v.x) and is_finite(v.y) and is_finite(v.z)):
			return false
	return true


## Картинка дома: 1 — нарисована, 0 — пустая (одного цвета / вся тёмная), -1 — прочитать нельзя
func probe(vp: SubViewport) -> int:
	if probe_override.is_valid():
		return probe_override.call(vp)
	if h.headless_render():
		return -1
	var tex := vp.get_texture()
	if tex == null:
		return 0
	return picture_state(tex.get_image())


## Оценка картинки: 1 — что-то нарисовано, 0 — одного цвета или вся тёмная, -1 — нет картинки
static func picture_state(img: Image) -> int:
	if img == null or img.is_empty():
		return -1
	var im := img.duplicate() as Image
	if im.is_compressed():
		return -1
	im.convert(Image.FORMAT_RGBA8)
	im.resize(24, 40, Image.INTERPOLATE_BILINEAR)
	var n := 0
	var s := 0.0
	var s2 := 0.0
	var mx := 0.0
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
			s += l
			s2 += l * l
			mx = maxf(mx, l)
			n += 1
	var mean := s / n
	var sd := sqrt(maxf(0.0, s2 / n - mean * mean))
	if sd < FLAT or mx < DARK:
		return 0
	return 1


func _fail(reason: String) -> void:
	fails += 1
	repairs += 1
	last_reason = reason
	_note("FAIL %s -> repair %d" % [reason, fails])
	push_warning("Cascado: 3D-дом не рисуется (%s) — пересоздаём (%d)" % [reason, fails])
	h.repair(fails)
	request("repair")


func _note(s: String) -> void:
	history.append(s)
	if history.size() > 20:
		history.pop_front()
