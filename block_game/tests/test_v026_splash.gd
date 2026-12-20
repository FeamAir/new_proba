extends SceneTree
## Тест 0.26: заставка студии OWLIGHT Games (scripts/studio_intro.gd) и картинка загрузки движка.
##   картинки заставки на месте и импортированы WebP с потерями; картинка загрузки (assets/splash.png) —
##   тот же знак в том же месте и размере, что первый кадр заставки, фон совпадает (перехода не видно);
##   кривые времени (проступает → блик → глаза → надпись → в темноту), долгий кадр не перескакивает;
##   игра стартует с заставки, сама уходит в «Дом» / выбор героя, касание — пропуск, узел заставки удаляется.
## Запуск: godot --headless --path block_game -s tests/test_v026_splash.gd

const StudioIntro := preload("res://scripts/studio_intro.gd")
const SAVE := "user://save.cfg"

var failed := 0
var frame := 0
var g
var g2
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
		_finish()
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
	var want := StudioIntro.MEDAL * StudioIntro.BOOT_SCALE * 460.0 / 512.0  # кольцо: радиус 460 из 512 в мастере
	check(x0 > 0 and absf((x1 - x0) - want) < 10.0, "кольцо на картинке загрузки того же размера, что в первом кадре (%d≈%d)" % [x1 - x0, int(want)])
	check(absf((x0 + x1) / 2.0 - 360.0) < 6.0, "и по центру")
	var it := StudioIntro.new()
	it.layout(Vector2(720, 1280))
	check(it.center() == Vector2(360, y), "центр знака в заставке = на картинке загрузки")
	var r: Rect2 = it._medal_rect()
	check(absf(r.size.x - StudioIntro.MEDAL * StudioIntro.BOOT_SCALE) < 0.5, "первый кадр: масштаб как на картинке загрузки")
	check(absf(it._mat.get_shader_parameter("bright") - StudioIntro.BOOT_DIM) < 0.001, "первый кадр: яркость как на картинке загрузки")
	it.layout(Vector2(720, 1600))
	check(it.center() == Vector2(360, 800 + StudioIntro.MEDAL_DY), "длинный экран: знак от центра (как картинка загрузки)")
	it.free()


func _test_curves() -> void:
	var it := StudioIntro.new()
	check(it.eyes_lit() == 0.0 and it.word_alpha() == 0.0 and it.glow_power() == 0.0, "в начале глаза погашены, надписи нет")
	check(it.sweep_pos() < -2.0, "в начале блика нет")
	it.t = 0.65
	check(it.appear() > 0.99 and absf(it.sweep_pos()) < 0.8, "0.65 с: сова видна, блик идёт по знаку")
	check(it.eyes_lit() == 0.0, "0.65 с: глаза ещё не горят")
	it.t = 1.1
	check(it.eyes_lit() > 0.7 and it.glow_power() > 0.7, "1.1 с: глаза загораются, сияние")
	check(it.word_alpha() > 0.0 and it.word_alpha() < 1.0, "1.1 с: надпись проявляется")
	it.t = 1.52
	check(it.eyes_lit() == 1.0 and it.word_alpha() > 0.95 and it.fade_out() == 1.0, "1.52 с: всё на месте, пауза")
	it.t = 0.0
	check(not it.advance(5.0) and absf(it.t - 0.05) < 0.0001, "долгий кадр не перескакивает через заставку")
	var n := 0
	while not it.advance(1.0 / 30.0):
		n += 1
	check(n >= 50 and n <= 60, "заставка идёт ~1.8 с (%d кадров по 1/30)" % n)
	check(it.fade_out() == 0.0 and it.glow_power() == 0.0 and it.word_alpha() == 0.0, "в конце — темнота")
	it.free()


func _test_start_and_finish() -> void:
	check(g.state == g.State.SPLASH, "игра стартует с заставки")
	check(g.intro != null and g.get_node_or_null("StudioIntro") == g.intro, "узел заставки на месте")
	check(g.intro.tex_off != null and g.intro.tex_on != null and g.intro.tex_word != null, "картинки заставки загружены")
	var steps := 0
	while g.state == g.State.SPLASH and steps < 200:
		g.step(1.0 / 30.0)
		steps += 1
	check(g.state in [g.State.HOME, g.State.PICK_HERO], "после заставки — «Дом» или выбор героя")
	check(steps <= 60, "сама уходит за ~1.8 с (%d кадров)" % steps)
	check(g.intro == null, "ссылка на заставку убрана")


func _test_tap_skips() -> void:
	check(g2.state == g2.State.SPLASH, "вторая игра на заставке")
	g2._touch_down(0, Vector2(360, 640))
	check(g2.state in [g2.State.HOME, g2.State.PICK_HERO], "касание пропускает заставку")
	check(g2.intro == null, "касание: заставка убрана")


func _finish() -> void:
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	print("Итог: ", "ВСЁ ОК" if failed == 0 else "%d ошибок" % failed)
	quit(1 if failed else 0)
