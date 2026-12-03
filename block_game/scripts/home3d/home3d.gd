extends Node
## 3D-дом на экране «Дом» и в гардеробе (вкладка «Дом») — Cascado 0.12.
## Отдельный мир 3D рисуется в SubViewport; его картинка рисуется на экране игры (game.gd) первой,
## а кнопки, счётчики и надписи — поверх, как раньше.
##
## Жизненный цикл (по состоянию игры):
##   заставка — дом строится заранее и пару кадров рисуется невидимо: «прогрев» шейдеров;
##   «Дом» — рисуется на весь экран; гардероб, вкладка «Дом» — в окне сцены, камера у выбранного места;
##   карта, гардероб (другие вкладки), выбор героя — дом стоит на паузе (не рисуется, не считается);
##   уровень (игра, пауза, победа, поражение) — 3D полностью освобождается.
## Качество: "high" (тени, сияние, сглаживание MSAA ×4, полное разрешение),
##   "simple" (без теней и сияния, без MSAA, картинка 0,75), "2d" — прежний 2D-дом (scripts/home.gd).
## Если 3D недоступно (нет видеокарты, сервер без экрана) — 2D-дом. Если игра дважды подряд закрылась
## аварийно в первую секунду показа 3D-дома («предохранитель»), включается «Графика: 2D» — игрок может
## вернуть 3D в паузе.

const Meta := preload("res://scripts/meta.gd")
const HomeLoader := preload("res://scripts/home3d/home_loader.gd")
const HomeWatch := preload("res://scripts/home3d/home3d_watch.gd")
const ROOMS := {
	"owl": preload("res://scripts/home3d/room_owl.gd"),
	"axolotl": preload("res://scripts/home3d/room_axolotl.gd"),
	"puppy": preload("res://scripts/home3d/room_puppy.gd"),
	"kitten": preload("res://scripts/home3d/room_kitten.gd"),
}
const QUALITIES := ["high", "simple", "2d"]
const SIMPLE_SCALE := 0.75
## Ниже этого среднего FPS в первые секунды показа дома — автоматически «простое» качество
const AUTO_FPS := 40.0
## Кадр длиннее этого в замер FPS идёт как этот (возврат приложения, сборка шейдера — не «медленный телефон»)
const FPS_MAX_DT := 0.25
const GUARD_PATH := "user://home3d_guard.cfg"
## Сколько секунд после касания места камера летит к нему, прежде чем открыть гардероб
const OPEN_DELAY := 0.5
## 0.14: через сколько секунд после входа в дом камера сама летит к полке показать новые кубки
const REVEAL_AFTER := 1.1
## Сколько секунд длится подпись «Новый кубок!» после начала показа
const REVEAL_LEN := 4.5
## 0.18: сдвиг картинки в обзоре полки (середина полки — между подписью сверху и кнопками снизу)
const LOOK_V_OFFSET := 0.0

## Для тестов: строить 3D даже без экрана (headless)
static var force := false
## 0.19: постройка по частям с экраном загрузки (scripts/home3d/home_loader.gd): -1 — сама (на экране — да,
## без экрана и в тестах с force — нет, дом строится сразу), 0 — никогда, 1 — всегда (тест экрана загрузки)
static var stage_load := -1

var g                       # узел игры (scripts/game.gd)
var vp: SubViewport
var room                    # scripts/home3d/room_*.gd
var mode := "off"           # off / prewarm / home / stage / idle
var kind := ""
var stage := -1
var quality := "high"
var quality_manual := false
var unavailable := false    # 3D нельзя: всегда 2D
var fade := 0.0             # затемнение при смене дома (1 — темно)
var builds := 0             # сколько раз строился дом (для тестов и замеров)
var last_build_ms := 0.0

var _pending_spot := ""
## 0.14: при возврате из гардероба на экран «Дом» камера летит к этому месту (новое украшение), а не к герою
var show_spot := ""
var _pending_t := 0.0
var _stage_spot := ""
var _auto_done := false
var _fps_time := 0.0
var _fps_frames := 0
var _home_time := 0.0
var _frames_ok := 0
var _guard_armed := false
var _prewarm_frames := 0


var _guard_tripped := false
## 0.19: дом строится / прогревается по частям (экран загрузки); null — нет
var loader = null
## Экран загрузки после готовности ещё чуть-чуть гаснет поверх дома (1 -> 0)
var load_fade := 0.0
## Последняя загрузка: кадров, мс постройки и прогрева, групп прогрева (для тестов и замеров)
var last_load := {}
## 0.19: сторож — проверяет, что 3D-дом на экране «Дом» правда рисуется, и тихо чинит (scripts/home3d/home3d_watch.gd)
var watch = HomeWatch.new(self)
## 0.19: сторож трижды подряд не смог починить 3D — до конца запуска запасной 2D-дом (в сохранение не пишется)
var safe_2d := false

## 0.14: полка славы. trophy_focus — к какому кубку подлетела камера (подпись на экране; 0 — нет),
## shelf_focus — камера у полки; reveal_halls / reveal_t — показ новых кубков (-1 — нет показа)
## 0.18: у полки — обзор от первого лица (orbit_camera.gd look_mode): палец поворачивает «голову»,
## trophy_focus — кубок, выбранный касанием (его название в подписи)
var trophy_focus := 0
var shelf_focus := false
var reveal_halls: Array = []
var reveal_t := -1.0
## 0.22: этот показ — первый после перехода кубков в самоцветы (подпись «Кубки стали самоцветами короны»)
var reveal_converted := false


func setup(game) -> void:
	g = game
	unavailable = not _available()
	if is_inside_tree() and not get_viewport().size_changed.is_connected(_on_resize):
		get_viewport().size_changed.connect(_on_resize)
	if not unavailable and not force:
		var cfg := ConfigFile.new()
		_guard_tripped = cfg.load(GUARD_PATH) == OK and int(cfg.get_value("guard", "fails", 0)) >= 2


func _available() -> bool:
	if force:
		return true
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() in ["", "dummy"]:
		return false
	return true


## «Предохранитель»: started — 3D начинает показываться (+1 к счётчику), иначе — всё хорошо (сброс)
func _guard(started: bool) -> void:
	if force:
		return
	var cfg := ConfigFile.new()
	cfg.load(GUARD_PATH)
	var fails := int(cfg.get_value("guard", "fails", 0))
	cfg.set_value("guard", "fails", fails + 1 if started else 0)
	cfg.save(GUARD_PATH)


## Игрок сам закрыл или свернул игру в первую секунду — это не авария
func _notification(what: int) -> void:
	if _guard_armed and what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST]:
		_guard_armed = false
		_guard(false)
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_reset_fps()  # 0.19: время «вне игры» — не в замер FPS
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
		_reset_fps()
		on_resume()


## 0.19: приложение вернулось (Android: свернули и развернули, разблокировали экран): картонку героя
## перерисовать (она рисуется один раз, а не каждый кадр), 3D-дом — проверить при показе
func on_resume() -> void:
	if room != null and room.card != null and is_instance_valid(room.card):
		room.card._sig = ""
	watch.request("resume")


func _on_resize() -> void:
	watch.request("resize")


# ---------- Настройка качества (сохраняется в save.cfg, раздел [settings]) ----------

func load_from(cfg: ConfigFile) -> void:
	var q = cfg.get_value("settings", "graphics", "high")
	quality = q if q is String and QUALITIES.has(q) else "high"
	quality_manual = bool(cfg.get_value("settings", "graphics_manual", false))
	if _guard_tripped:
		# 3D дважды подряд не пережило первую секунду — безопасный 2D-дом (вернуть 3D можно в паузе)
		_guard_tripped = false
		quality = "2d"
		_guard(false)


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("settings", "graphics", quality)
	cfg.set_value("settings", "graphics_manual", quality_manual)


## Кнопка в паузе: высокое -> простое -> 2D -> высокое
func cycle_quality() -> String:
	var i := QUALITIES.find(quality)
	set_quality(QUALITIES[(i + 1) % QUALITIES.size()], true)
	return quality


func set_quality(q: String, manual := false) -> void:
	if not QUALITIES.has(q):
		return
	quality = q
	if manual:
		quality_manual = true
		safe_2d = false  # игрок сам выбрал — пробуем снова
		watch.fails = 0
	if q == "2d":
		_free()
		return
	if loader != null and not loader.rewarm:
		_free()  # дом ещё строился со старым качеством — построится заново с новым
		return
	if room:
		room.set_quality(q == "high")
		if loader == null and _staged() and not HomeLoader.is_warmed(kind, stage, q):
			# 0.19: другое качество — другие шейдеры (без теней): собрать их за экраном «Настраиваем графику»
			_start_load(HomeLoader.new(self, kind, stage, q, true))
		_apply_viewport()


func is_3d() -> bool:
	return not unavailable and quality != "2d" and not safe_2d


## Рисования нет (сервер без экрана, тесты): картинку SubViewport не прочитать
func headless_render() -> bool:
	return DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() in ["", "dummy"]


## 0.19: починка по просьбе сторожа (scripts/home3d/home3d_watch.gd): n — какая беда подряд
func repair(n: int) -> void:
	if n >= 3:
		safe_2d = true  # 3D на этом устройстве сейчас не рисуется — до перезапуска 2D-дом
	elif n == 2 and quality == "high":
		quality = "simple"
		if g != null and g.has_method("_save"):
			g._save()
	_free()  # следующий кадр построит дом заново (на телефоне — через экран загрузки)
	fade = 0.0


# ---------- Что показываем ----------

## Дом в 3D на весь экран «Дом» (иначе — 2D-дом)
func showing() -> bool:
	return is_3d() and room != null and mode == "home" and loader == null


## Дом в 3D в окне гардероба (вкладка «Дом»)
func showing_stage() -> bool:
	return is_3d() and room != null and mode == "stage" and loader == null


## 0.19: идёт постройка или прогрев дома — вместо дома рисуется экран загрузки (scripts/loading_ui.gd)
func loading() -> bool:
	return loader != null and mode in ["home", "stage"]


func load_progress() -> float:
	return loader.progress() if loader != null else 1.0


## Экран загрузки — «строим» (новый дом) или «настраиваем графику» (только прогрев после смены качества)
func load_text_key() -> String:
	return "loading_gfx" if loader != null and loader.rewarm else "loading_home"


func _staged() -> bool:
	if stage_load >= 0:
		return stage_load == 1
	return not force and DisplayServer.get_name() != "headless"


func _wanted() -> String:
	if not is_3d() or g == null:
		return "off"
	var S = g.State
	match g.state:
		S.SPLASH:
			return "prewarm" if g.meta.hero != "" else "off"
		S.HOME:
			return "home" if g.meta.hero != "" else "off"
		S.WARDROBE:
			return "stage" if g.screens.tab == "home" else "idle"
		S.MAP, S.PICK_HERO:
			return "idle" if room != null else "off"
	return "off"


func _process(delta: float) -> void:
	if g == null:
		return
	var want := _wanted()
	if want != "home":
		watch.reset_frame()
	if want == "off":
		if room != null or loader != null:
			_free()
		mode = "off"
		return
	if want == "idle":
		if loader != null and not loader.rewarm:
			_free()  # ушли посреди постройки — построится заново, когда понадобится
		if room != null:
			_pause(true)
		mode = "idle"
		return
	var k: String = g.meta.hero
	var st: int = Meta.home_stage(g.max_level)
	var prev := mode
	if want == "home":
		if prev != "home":
			watch.request("show")  # 0.19: каждый показ главного экрана — проверить, что 3D-дом рисуется
		watch.begin_frame()
	load_fade = maxf(0.0, load_fade - delta * 3.0)
	if loader != null and not loader.rewarm and (loader.kind != k or loader.stage != st):
		_free()  # пока строился, сменился герой или ступень
	if loader == null and (room == null or k != kind or st != stage):
		if _staged() and ROOMS.has(k):
			# 0.19: по частям: в этом кадре — только экран загрузки, работа — со следующего
			_free()
			_start_load(HomeLoader.new(self, k, st, quality))
			mode = want
			watch.reset_frame()
			return
		_build(k, st)
		if want != "prewarm":
			# смена дома / вход после уровня: из темноты, камера плавно влетает
			fade = 1.0
			room.cam.intro()
	elif loader == null and prev == "prewarm" and want == "home":
		fade = 0.7
		room.cam.intro()
	if loader != null:
		mode = want
		if g.state == g.State.HOME:
			g.state_time = 0.0  # экскурсия, подсказки, автопоказ кубков — после загрузки
		if not loader.step():
			watch.reset_frame()
			return
		_finish_load(want)
	mode = want
	_pause(false)
	_apply_viewport()
	_sync(delta)
	fade = maxf(0.0, fade - delta * 2.2)
	if mode == "prewarm":
		_prewarm_frames += 1
	if mode == "home":
		_watch_fps(delta)
		_reveal_step(delta)
	# предохранитель: дом показан и прожил секунду — значит, 3D на этом телефоне работает
	if mode in ["home", "stage"]:
		_frames_ok += 1
		if _guard_armed and _frames_ok > 45:
			_guard_armed = false
			_guard(false)
	if mode == "home":
		watch.end_frame(delta)


func _build(k: String, st: int) -> void:
	_free()
	if not ROOMS.has(k):
		return
	if not _guard_armed and builds == 0:
		_guard_armed = true
		_guard(true)
	var t0 := Time.get_ticks_usec()
	vp = SubViewport.new()
	vp.name = "Home3DViewport"
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.gui_disable_input = true
	vp.handle_input_locally = false
	vp.audio_listener_enable_3d = false
	add_child(vp)
	room = make_room(k, st)
	vp.add_child(room)
	room.build()
	_adopt(k, st)
	last_build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_apply_viewport()


## Комната героя k (ещё не построена): украшения, наряд, качество, кубки — из сохранения
func make_room(k: String, st: int):
	var r = ROOMS[k].new()
	r.setup(k, st, g.meta.decor_placed.get(k, {}), g.meta.outfit(), quality == "high", g.meta.decor_rot.get(k, {}), g.meta.room_of(k))
	r.trophies_done = Meta.gems(g.max_level)  # 0.22: самоцветы залов в коронах глав
	r.trophies_hidden = g.meta.gems_pending(g.max_level)
	r.veteran = g.meta.veteran_levels
	return r


## Построенная комната стала домом на экране
func _adopt(k: String, st: int) -> void:
	reveal_halls = []
	reveal_t = -1.0
	trophy_focus = 0
	shelf_focus = false
	room.cam.tapped.connect(_on_tap)
	room.cam.double_tapped.connect(_on_double_tap)
	kind = k
	stage = st
	builds += 1
	_stage_spot = ""
	_pending_spot = ""
	_home_time = 0.0
	_frames_ok = 0


## 0.19: начать постройку / прогрев по частям
func _start_load(l) -> void:
	loader = l
	if not l.rewarm and not _guard_armed and builds == 0:
		_guard_armed = true
		_guard(true)


## Постройка и прогрев закончились: дом — на экран (из затемнения, камера влетает)
func _finish_load(want: String) -> void:
	var l = loader
	loader = null
	last_load = {"frames": l.frames, "build_ms": l.build_ms, "warm_ms": l.warm_ms, "groups": l.groups.size(), "warm": l.needs_warm(), "rewarm": l.rewarm}
	if not l.rewarm:
		vp = l.vp
		room = l.room
		_adopt(l.kind, l.stage)
		last_build_ms = l.build_ms
	_apply_viewport()
	if l.needs_warm() or l.frames > 2:
		load_fade = 1.0
	if want != "prewarm" and not l.rewarm:
		fade = 1.0
		room.cam.intro()


func _free() -> void:
	if loader != null:
		var l = loader
		loader = null
		l.cancel()
	if vp != null:
		remove_child(vp)
		vp.queue_free()
	vp = null
	room = null
	kind = ""
	stage = -1
	if mode != "off":
		mode = "off"


func _pause(on: bool) -> void:
	if vp == null:
		return
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
	room.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if on:
		room.cam.release_all()


## Размер картинки, сглаживание — по качеству и месту показа
func _apply_viewport() -> void:
	if vp == null:
		return
	var r := target_rect()
	var sz := wanted_size()
	if vp.size != sz:
		vp.size = sz
	vp.msaa_3d = Viewport.MSAA_4X if quality == "high" else Viewport.MSAA_DISABLED
	room.cam.px_scale = float(sz.x) / maxf(1.0, r.size.x)
	# на весь экран интерфейс закрывает верх и низ: опускаем «горизонт», чтобы герой был в середине видимой части
	# (0.14: у полки славы камера близко — сдвиг меньше, кубок посередине между подписью и кнопками)
	room.cam.v_offset = _v_offset_goal() if mode != "stage" else 0.0


## Какого размера картинка 3D (по качеству и месту показа; не меньше 64 и не больше 4096 точек)
func wanted_size() -> Vector2i:
	var r := target_rect()
	var k := 1.0 if quality == "high" else SIMPLE_SCALE
	return Vector2i(clampi(int(r.size.x * k), 64, HomeWatch.MAX_SIDE), clampi(int(r.size.y * k), 64, HomeWatch.MAX_SIDE))


## Где на экране игры картинка 3D
func target_rect() -> Rect2:
	if mode == "stage" and g.screens.has_method("_wr_layout"):
		return g.screens._wr_layout().stage
	return Rect2(0, 0, g.W, g.H)


## Украшения, наряд, метки и кольцо примерки — каждый кадр (дёшево: меняется только то, что изменилось)
func _sync(delta: float) -> void:
	var sc = g.screens
	var du = g.decor_ui
	var decorating: bool = du != null and du.active and mode == "home"
	if mode == "stage":
		room.set_placed(sc.tryon.placed(g.meta, kind), g.meta.decor_rot.get(kind, {}))
		room.set_style(g.meta.room_of(kind))
		if room.highlight != sc.spot:
			room.set_highlight(sc.spot)
		if _stage_spot != sc.spot:
			_stage_spot = sc.spot
			room.focus_spot(sc.spot)
		room.cam.idle_sway = 0.12
	elif decorating:
		# 0.15: режим украшения: примерка вещи / стиля комнаты, выбранное место подсвечено кольцом
		if room.cam.look_mode:
			room.cam.fly_home()  # 0.18: украшать — из обычного обзора, не из обзора полки
		room.set_placed(du.tryon.placed(g.meta, kind), du.tryon.rots(g.meta, kind))
		room.set_style(du.tryon.room(g.meta, kind))
		if room.highlight != du.spot:
			room.set_highlight(du.spot)
		_stage_spot = ""
		show_spot = ""
		room.cam.idle_sway = 0.0
	else:
		room.set_placed(g.meta.decor_placed.get(kind, {}), g.meta.decor_rot.get(kind, {}))
		room.set_style(g.meta.room_of(kind))
		if room.highlight != "":
			room.set_highlight("")
		if show_spot != "" and mode == "home":
			room.focus_spot(show_spot)
			show_spot = ""
			_stage_spot = ""
		elif _stage_spot != "":
			_stage_spot = ""
			if _pending_spot == "":
				room.cam.fly_home()
		room.cam.idle_sway = 0.0
	room.set_markers(decorating or mode == "stage")  # 0.15: метки «+» — только в режиме украшения
	room.set_outfit(g.meta.outfit())
	# 0.14: кубки (общие для всех героев) и что сейчас в фокусе камеры
	var hid: Array = g.meta.gems_pending(g.max_level).filter(func(n): return not reveal_halls.has(n))
	room.set_trophies(Meta.gems(g.max_level), hid)
	if room.veteran != g.meta.veteran_levels:
		room.set_veteran(g.meta.veteran_levels)
	trophy_focus = room.focused_trophy()
	shelf_focus = room.focused_shelf()
	if _pending_spot != "":
		_pending_t -= delta
		if _pending_t <= 0.0:
			var s := _pending_spot
			_pending_spot = ""
			if mode == "home" and du != null and not du.active:
				g.play("click")
				du.open(s)  # 0.15: касание по вещи — режим украшения, место выбрано


# ---------- Рисование ----------

func draw(ci: CanvasItem, r: Rect2) -> void:
	if vp == null:
		return
	ci.draw_texture_rect(vp.get_texture(), r, false)
	if fade > 0.0:
		ci.draw_rect(r, Color(0.05, 0.03, 0.1, fade))


## Где место украшения на экране игры (для касаний в гардеробе); за камерой — (-1, -1)
func spot_screen(spot: String) -> Vector2:
	if room == null or vp == null:
		return Vector2(-1, -1)
	var p: Vector2 = room.spot_screen(spot)
	if p.x < 0.0:
		return p
	var r := target_rect()
	var q := r.position + p * r.size / Vector2(vp.size)
	if not r.has_point(q):
		return Vector2(-1, -1)
	return q


# ---------- Касания (только на экране «Дом», мимо кнопок) ----------

func _to_vp(pos: Vector2) -> Vector2:
	var r := target_rect()
	return (pos - r.position) * Vector2(vp.size) / r.size


func touch(idx: int, pos: Vector2, pressed: bool) -> void:
	if room == null or vp == null:
		return
	if pressed:
		if not showing():
			return
		# новое касание отменяет отложенное открытие гардероба (второй тап двойного — это «подлёт»)
		_pending_spot = ""
	room.cam.touch(idx, _to_vp(pos), pressed)


func drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	if not showing():
		return
	var k := float(vp.size.x) / target_rect().size.x
	room.cam.drag(idx, _to_vp(pos), rel * k)


func _on_tap(p: Vector2) -> void:
	if mode != "home":
		return
	if in_shelf() and not (g.decor_ui and g.decor_ui.active):
		# 0.18: обзор полки: кубок — его название в подписи (взгляд плавно к нему); мимо — ничего
		var t: Dictionary = room.pick_trophy(p, 110.0 * room.cam.px_scale)
		if not t.is_empty():
			focus_trophy(t.hall)
		return
	var c: Dictionary = room.pick(p, 110.0 * room.cam.px_scale)
	if g.decor_ui and g.decor_ui.active:
		g.decor_ui.tap_3d(c)  # 0.15: место — выбрать; мимо — снять выбор (из режима не выходим)
		return
	if c.is_empty():
		return
	if c.type == "hero":
		room.poke_hero()
		g.play("crystal", randf_range(0.9, 1.15), -6.0)
	elif c.type == "trophy":
		# 0.14: кубок на полке — камера встаёт к полке, на экране подпись (scripts/trophy_ui.gd)
		focus_trophy(c.hall)
	elif c.type == "spot":
		# камера подлетает к месту, потом открывается выбор украшения (вкладка «Дом» гардероба)
		room.focus_spot(c.spot)
		_pending_spot = c.spot
		_pending_t = OPEN_DELAY


func _on_double_tap(p: Vector2) -> void:
	if mode != "home":
		return
	if g.decor_ui and g.decor_ui.active:
		_on_tap(p)
		return
	if in_shelf():
		_on_tap(p)  # 0.18: у полки двойной тап — как тап (быстрые касания из обзора не выкидывают)
		return
	_pending_spot = ""
	var c: Dictionary = room.pick(p, 130.0 * room.cam.px_scale)
	if c.is_empty() or room.is_focused_on(c.at) or (c.get("spot", "") != "" and room.cam.focused and room.cam.goal_pivot.distance_to(room.spot_focus.get(c.spot, [c.at])[0]) < 0.05):
		room.cam.fly_home()
		return
	if c.type == "trophy":
		focus_trophy(c.hall)
		return
	room.focus(c)


# ---------- Полка славы (0.14) ----------

## Камера — к полке славы (кнопка «Кубки» на экране «Дом»): обзор от первого лица; уже у полки — обратно к обзору
func focus_shelf() -> void:
	if room == null or room.shelf == null:
		return
	if room.focused_shelf():
		close_shelf()
		return
	room.focus_shelf()
	g.play("click")


## Кубок зала n: подпись с названием, взгляд к нему (из обычного обзора — сначала к полке)
func focus_trophy(n: int) -> void:
	if room == null or room.shelf == null:
		return
	room.focus_trophy(n)
	g.play("crystal", 1.2 if room.shelf.has_trophy(n) else 0.8, -4.0)


## 0.18: камера у полки кубков (обзор от первого лица)
func in_shelf() -> bool:
	return room != null and room.shelf != null and room.focused_shelf()


## 0.18: кнопка «Прямо»: взгляд плавно в середину полки
func look_center() -> void:
	if not in_shelf():
		return
	room.look_center()
	g.play("click")


## 0.18: кнопка «Закрыть», «Назад» телефона и повторное «Кубки»: от полки — к обычному обзору дома
func close_shelf() -> void:
	if room == null:
		return
	room.cam.fly_home()
	g.play("click", 0.9)


## Сдвиг картинки по вертикали: в обзоре — как раньше; у полки — небольшой (плавно)
func _v_offset_goal() -> float:
	var goal := -0.42
	if g.decor_ui and g.decor_ui.active:
		# 0.15: режим украшения: снизу панель выше — центр видимой части дома выше середины экрана
		goal = -0.26 * room.cam.dist
	elif room.focused_shelf():
		goal = LOOK_V_OFFSET
	var cur: float = room.cam.v_offset
	if cur == 0.0 or absf(cur - goal) < 0.002:
		return goal
	return lerpf(cur, goal, 1.0 - exp(-6.0 * get_process_delta_time()))


## Новые кубки (или все — после обновления старого сохранения): после входа в дом камера летит к полке,
## кубки появляются с блеском. Сразу запоминается, что показ был (выход из дома посреди показа — не повтор).
func _reveal_step(delta: float) -> void:
	if reveal_t >= 0.0:
		reveal_t += delta
		if reveal_t > REVEAL_LEN + 0.45 * reveal_halls.size():
			reveal_t = -1.0
			reveal_halls = []
		return
	if _home_time < REVEAL_AFTER or room.shelf == null or room.cam.is_touching() or _pending_spot != "" or (g.decor_ui and g.decor_ui.active):
		return
	if g.chapter_ui and g.chapter_ui.active():
		return  # 0.22: сначала — окно ветерана / «Новая глава скоро»
	var p: Array = g.meta.gems_pending(g.max_level)
	if p.is_empty():
		return
	reveal_halls = p
	reveal_converted = g.meta.gems_converted
	reveal_t = 0.0
	room.reveal_trophies(p)
	g.meta.mark_gems_seen(g.max_level)
	if g.has_method("_save"):
		g._save()
	g.play("levelup", 1.15, -4.0)


func revealing() -> bool:
	return reveal_t >= 0.0


# ---------- Автовыбор качества по FPS ----------

func _watch_fps(delta: float) -> void:
	_home_time += delta
	if _auto_done or quality_manual or quality != "high":
		return
	# первая секунда — не считаем (строится, грузится)
	if _home_time < 1.0:
		return
	# 0.19: долгий кадр (возврат приложения после сворачивания, сборка шейдера) — не больше FPS_MAX_DT:
	# раньше один кадр «в минуту» после возврата сразу давал FPS < 40 и переключал качество
	_fps_time += minf(delta, FPS_MAX_DT)
	_fps_frames += 1
	if _fps_time >= 2.5:
		_auto_done = true
		var fps := _fps_frames / _fps_time
		if fps < AUTO_FPS:
			set_quality("simple")
			if g.has_method("_save"):
				g._save()


## 0.19: замер FPS — заново (свернули / вернули приложение)
func _reset_fps() -> void:
	_fps_time = 0.0
	_fps_frames = 0
	_home_time = minf(_home_time, 0.5)  # после возврата полсекунды не считаем


## Для тестов и замеров
func debug_info() -> Dictionary:
	return {"mode": mode, "kind": kind, "stage": stage, "built": room != null, "builds": builds,
		"vp": vp.size if vp else Vector2i.ZERO, "quality": quality, "build_ms": last_build_ms,
		"loading": loading(), "load": last_load, "safe_2d": safe_2d,
		"watch": {"checks": watch.checks, "passed": watch.passed, "repairs": watch.repairs, "last": watch.last_reason}}
