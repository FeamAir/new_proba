extends SceneTree
## Тест 0.26: заставка студии OWLIGHT Games (scripts/studio_intro.gd) и картинка загрузки движка.
##   картинки заставки на месте и импортированы WebP с потерями; картинка загрузки (assets/splash.png) —
##   сова с горящими глазами в полную яркость и надпись, там же и того же размера, что первый кадр заставки,
##   фон совпадает (перехода не видно); кривые времени (сияние → блик → моргание → в темноту),
##   hold — пока игра грузится, заставка живёт по кругу; долгий кадр не перескакивает;
##   первая сцена — scripts/boot.gd: заставка с первого кадра, игра грузится в фоне и забирает заставку;
##   игра стартует с заставки, сама уходит в «Дом» / выбор героя, касание — пропуск, узел заставки удаляется.
## Запуск: godot --headless --path block_game -s tests/test_v026_splash.gd

const StudioIntro := preload("res://scripts/studio_intro.gd")
const SAVE := "user://save.cfg"

var failed := 0
var frame := 0
var g
var g2
var boot
var boot_game
var boot_intro
var boot_t0 := 0
var boot_done := false
var had_save := false
var save_bytes := PackedByteArray()


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		failed += 1
		printerr("  FAIL ", msg)


func _initialize() -> void:
	had_save = FileAccess.file_exists(SAVE)
	save_bytes = FileAccess.get_file_as_bytes(SAVE) if had_save else PackedByteArray()
	g = load("res://scripts/game.gd").new()
	root.add_child(g)
	g2 = load("res://scripts/game.gd").new()
	root.add_child(g2)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		_test_assets()
		_test_boot_splash()
		_test_curves()
		_test_start_and_finish()
		_test_tap_skips()
	if frame == 4:
		check(not is_instance_valid(g.intro) and g.get_node_or_null("StudioIntro") == null, "после заставки узел удалён")
		check(g2.get_node_or_null("StudioIntro") == null, "после пропуска касанием узел удалён")
		_boot_start()
	if frame > 4 and not boot_done:
		_boot_poll()
	return false


func _test_assets() -> void:
	for p in [StudioIntro.TEX_OFF, StudioIntro.TEX_ON, StudioIntro.TEX_WORD]:
		check(ResourceLoader.exists(p), "картинка есть: " + p)
		var tex = load(p)
		check(tex is CompressedTexture2D, "импортирована как текстура: " + p)
		var cfg := ConfigFile.new()
		check(cfg.load(p + ".import") == OK and int(cfg.get_value("params", "compress/mode", -1)) == 1,
			"импорт WebP с потерями: " + p)
		check(absf(float(cfg.get_value("params", "compress/lossy_quality", 0.0)) - 0.85) < 0.01, "качество 0.85: " + p)
	var on: Texture2D = load(StudioIntro.TEX_ON)
	var off: Texture2D = load(StudioIntro.TEX_OFF)
	check(on.get_size() == Vector2(StudioIntro.MEDAL, StudioIntro.MEDAL) and off.get_size() == on.get_size(),
		"знак 600x600, обе картинки одного размера (глаза совпадают при смене)")
	var w: Texture2D = load(StudioIntro.TEX_WORD)
	check(w.get_width() >= StudioIntro.WORD_W and w.get_height() > 80, "надпись не мельче, чем рисуется")
	# в игре — только маленькие исходники
	var total := 0
	for p in [StudioIntro.TEX_OFF, StudioIntro.TEX_ON, StudioIntro.TEX_WORD, "res://assets/splash.png"]:
		total += FileAccess.get_file_as_bytes(p).size()
	check(total < 250 * 1024, "новые картинки игры меньше 250 КБ (%d КБ)" % (total / 1024))


func _test_boot_splash() -> void:
	check(ProjectSettings.get_setting("application/boot_splash/image") == "res://assets/splash.png", "картинка загрузки — assets/splash.png")
	var bg: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	var c := StudioIntro.BG
	check(absf(bg.r - c.r) < 0.003 and absf(bg.g - c.g) < 0.003 and absf(bg.b - c.b) < 0.003, "фон загрузки = фон заставки")
	check(int(ProjectSettings.get_setting("application/boot_splash/stretch_mode")) == 1, "картинка загрузки вписывается в экран (Keep)")
	var img := Image.new()  # движок при загрузке читает сам PNG (не импорт) — так же читаем и мы
	img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/splash.png"))
	check(img.get_width() == 720 and img.get_height() == 1280, "картинка загрузки 720x1280")
	if img.is_empty():
		return
	img.convert(Image.FORMAT_RGB8)
	var corner := img.get_pixel(5, 5)
	check(absf(corner.r - c.r) < 0.01 and absf(corner.g - c.g) < 0.01, "угол картинки загрузки = фон")
	# где на картинке загрузки кольцо: по средней строке знака ищем крайние светлые точки
	var y := 1280 / 2 + int(StudioIntro.MEDAL_DY)
	var x0 := -1
	var x1 := -1
	for x in 720:
		if img.get_pixel(x, y).get_luminance() > 0.12:
			if x0 < 0:
				x0 = x
			x1 = x
	var want := StudioIntro.MEDAL * 460.0 / 512.0  # кольцо: радиус 460 из 512 в мастере, масштаб 1
	check(x0 > 0 and absf((x1 - x0) - want) < 10.0, "кольцо на картинке загрузки того же размера, что в первом кадре (%d≈%d)" % [x1 - x0, int(want)])
	check(absf((x0 + x1) / 2.0 - 360.0) < 6.0, "и по центру")
	# знак на картинке загрузки = картинка «глаза горят» в полную яркость (не притушен, не погашен)
	var on := Image.new()
	on.load_webp_from_buffer(FileAccess.get_file_as_bytes(StudioIntro.TEX_ON))
	on.convert(Image.FORMAT_RGB8)
	var off := Image.new()
	off.load_webp_from_buffer(FileAccess.get_file_as_bytes(StudioIntro.TEX_OFF))
	off.convert(Image.FORMAT_RGB8)
	var o := Vector2i(360 - 300, y - 300)
	var d_on := 0.0
	var n := 0
	for sy in range(20, 600, 12):
		for sx in range(20, 600, 12):
			var a := img.get_pixel(o.x + sx, o.y + sy)
			var b := on.get_pixel(sx, sy)
			d_on += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			n += 1
	d_on /= n * 3.0
	check(d_on < 0.03, "знак на картинке загрузки = сова с горящими глазами, полная яркость (разница %.3f)" % d_on)
	for e in StudioIntro.EYES:
		var ep := Vector2i(Vector2(300, 300) + e * 600.0)
		var lum_boot := img.get_pixel(o.x + ep.x, o.y + ep.y).get_luminance()
		var lum_off := off.get_pixel(ep.x, ep.y).get_luminance()
		var ring := 0.0
		for k in 12:  # светящийся ободок глаза
			var q := Vector2i(Vector2(ep) + Vector2.from_angle(TAU * k / 12.0) * StudioIntro.EYE_R * 600.0 * 0.8)
			ring = maxf(ring, img.get_pixel(o.x + q.x, o.y + q.y).get_luminance() - off.get_pixel(q.x, q.y).get_luminance())
		check(ring > 0.15 or lum_boot > lum_off + 0.15, "глаз на картинке загрузки горит (%.2f)" % ring)
	var it := StudioIntro.new()
	it.layout(Vector2(720, 1280))
	check(it.center() == Vector2(360, y), "центр знака в заставке = на картинке загрузки")
	var r: Rect2 = it._medal_rect()
	check(absf(r.size.x - StudioIntro.MEDAL) < 0.5, "первый кадр: знак в масштабе 1, как на картинке загрузки")
	check(absf(it._mat.get_shader_parameter("bright") - 1.0) < 0.001 and it._mat.get_shader_parameter("lit") == 1.0,
		"первый кадр: полная яркость, глаза горят")
	check(it.word_alpha() == 1.0 and it.glow_power() == 0.0, "первый кадр: надпись видна, лишнего сияния нет (как на картинке)")
	# надпись: на картинке загрузки светлые точки есть внутри word_rect и нет над ним / под ним
	var wr: Rect2 = it.word_rect()
	var inside := 0
	for x in range(int(wr.position.x), int(wr.end.x), 2):
		if img.get_pixel(x, int(wr.position.y + wr.size.y * 0.3)).get_luminance() > 0.35:
			inside += 1
	check(inside > 20, "надпись OWLIGHT на картинке загрузки на своём месте (%d точек)" % inside)
	var outside := 0
	for x in range(0, 720, 2):
		for yy in [int(wr.end.y) + 12, int(wr.end.y) + 60, 40, 200]:
			if img.get_pixel(x, yy).get_luminance() > 0.1:
				outside += 1
	check(outside == 0, "ниже надписи и выше знака — чистый фон")
	it.layout(Vector2(720, 1600))
	check(it.center() == Vector2(360, 800 + StudioIntro.MEDAL_DY), "длинный экран: знак от центра (как картинка загрузки)")
	check(absf(it.word_rect().position.y - (it.center().y + 330.0)) < 0.5, "длинный экран: надпись тоже от центра")
	it.free()


func _test_curves() -> void:
	var it := StudioIntro.new()
	check(it.eyes_lit() == 1.0 and it.word_alpha() == 1.0 and it.fade_out() == 1.0, "в начале глаза горят, надпись видна")
	check(it.sweep_pos() < -2.0 and it.glow_power() == 0.0, "в начале блика и лишнего сияния нет (= картинка загрузки)")
	it.advance(1.0 / 30.0)
	check(it.glow_power() > 0.0, "уже во втором кадре сияние у глаз начинает разгораться")
	it.t = 0.4
	it.clock = 0.4
	check(absf(it.sweep_pos()) < 0.8 and it.glow_power() > 0.5, "0.4 с: блик идёт по знаку, глаза сияют")
	it.t = 0.97
	it.clock = 0.97
	check(it.eyes_lit() < 0.2 and it.glow_power() < 0.15, "0.97 с: сова моргнула — глаза погашены")
	it.t = 1.17
	it.clock = 1.17
	check(it.eyes_lit() == 1.0 and it.glow_power() > 0.9, "1.17 с: глаза снова горят, вспышка")
	it.t = 1.29
	check(it.fade_out() == 1.0 and it.medal_scale() == 1.0, "1.29 с: всё ещё на месте")
	it.t = 0.0
	it.clock = 0.0
	check(not it.advance(5.0) and absf(it.t - 0.05) < 0.0001, "долгий кадр не перескакивает через заставку")
	var n := 0
	while not it.advance(1.0 / 30.0):
		n += 1
	check(n >= 46 and n <= 54, "заставка идёт ~1.7 с (%d кадров по 1/30)" % n)
	check(it.fade_out() == 0.0 and it.glow_power() == 0.0 and it.word_alpha() == 0.0, "в конце — темнота")
	check(it.medal_scale() > 1.0, "при уходе знак чуть приближается")
	it.free()
	# hold: игра грузится — заставка не кончается и не темнеет, блик и моргание повторяются
	var h := StudioIntro.new()
	h.hold = true
	var dark := false
	var blinks := 0
	var was_open := true
	for i in 240:  # 8 с
		check_quiet(not h.advance(1.0 / 30.0))
		if h.fade_out() < 1.0:
			dark = true
		var open := h.eyes_lit() > 0.5
		if was_open and not open:
			blinks += 1
		was_open = open
	check(not h.done() and not dark, "hold: 8 с ожидания — заставка не кончается и не гаснет")
	check(h.loops >= 5 and blinks >= 5, "hold: по кругу (%d кругов, %d морганий)" % [h.loops, blinks])
	h.hold = false
	n = 0
	while not h.advance(1.0 / 30.0) and n < 100:
		n += 1
	check(h.done() and n <= 52, "без hold — уходит за ≤1.7 с (%d кадров)" % n)
	h.free()


var _quiet_fail := false


func check_quiet(cond: bool) -> void:
	if not cond and not _quiet_fail:
		_quiet_fail = true
		check(false, "hold: заставка кончилась, пока ждала игру")


func _test_start_and_finish() -> void:
	check(g.state == g.State.SPLASH, "игра стартует с заставки")
	check(g.intro != null and g.get_node_or_null("StudioIntro") == g.intro, "узел заставки на месте")
	check(g.intro.tex_off != null and g.intro.tex_on != null and g.intro.tex_word != null, "картинки заставки загружены")
	var steps := 0
	while g.state == g.State.SPLASH and steps < 200:
		g.step(1.0 / 30.0)
		steps += 1
	check(g.state in [g.State.HOME, g.State.PICK_HERO], "после заставки — «Дом» или выбор героя")
	check(steps <= 54, "сама уходит за ~1.7 с (%d кадров)" % steps)
	check(g.intro == null, "ссылка на заставку убрана")


func _test_tap_skips() -> void:
	check(g2.state == g2.State.SPLASH, "вторая игра на заставке")
	g2._touch_down(0, Vector2(360, 640))
	check(g2.state in [g2.State.HOME, g2.State.PICK_HERO], "касание пропускает заставку")
	check(g2.intro == null, "касание: заставка убрана")


# ---------- первая сцена: scripts/boot.gd ----------

func _boot_start() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://main.tscn", "главная сцена — main.tscn")
	var ps: PackedScene = load("res://main.tscn")
	boot = ps.instantiate()
	check(boot.get_script() != null and boot.get_script().resource_path == "res://scripts/boot.gd",
		"первая сцена — лёгкая scripts/boot.gd (не вся игра)")
	root.add_child(boot)
	boot_intro = boot.intro
	check(boot_intro != null and boot_intro.get_parent() == boot, "boot: заставка — с первого кадра")
	check(boot_intro.hold, "boot: пока игра грузится — заставка ждёт (hold)")
	check(boot.game == null, "boot: игра ещё не создана (грузится в фоне)")
	boot._unhandled_input(_touch(true))
	check(boot.skip_asked, "boot: касание во время загрузки запомнено")
	boot_t0 = Time.get_ticks_msec()


func _touch(pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.pressed = pressed
	e.position = Vector2(360, 640)
	return e


func _boot_poll() -> void:
	if is_instance_valid(boot) and boot.game == null:
		if Time.get_ticks_msec() - boot_t0 > 30000:
			check(false, "boot: игра не загрузилась за 30 с")
			boot_done = true
			_finish()
		return
	if boot_game == null:
		boot_game = root.get_node_or_null("Game")
		check(boot_game != null and boot_game.get_script() != null and boot_game.get_script().resource_path == "res://scripts/game.gd",
			"boot: игра загрузилась и встала в корень как /root/Game")
		if boot_game == null:
			boot_done = true
			_finish()
			return
		check(current_scene == boot_game, "boot: игра — текущая сцена")
		check(boot_game.intro == boot_intro and boot_intro.get_parent() == boot_game, "boot: игра забрала ту же заставку (без мигания)")
		check(not boot_intro.hold, "boot: игра загрузилась — заставке можно уходить")
		check(boot_intro.done(), "boot: касание во время загрузки — заставка пропускается")
		return
	boot_done = true
	check(not is_instance_valid(boot), "boot: узел первой сцены удалён")
	check(boot_game.state in [boot_game.State.HOME, boot_game.State.PICK_HERO], "boot: после пропуска — «Дом» или выбор героя")
	check(not is_instance_valid(boot_intro), "boot: заставка удалена")
	boot_game.queue_free()
	_finish()


func _finish() -> void:
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	print("Итог: ", "ВСЁ ОК" if failed == 0 else "%d ошибок" % failed)
	quit(1 if failed else 0)
