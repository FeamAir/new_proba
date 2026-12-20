extends SceneTree
## Тесты версии 0.22: прогрессия «залы → главы → короны» (docs/plan_0_21_hook.md, scripts/chapters.gd).
##   главы и залы (сквозная нумерация, «скоро» для глав без уровней), самоцветы и короны из max_level,
##   вручение самоцвета и «Корона собрана!» на экране победы; конец готовых уровней — экран
##   «Новая глава скоро» вместо повторов 95–100; миграция сохранений до 0.22 (1336 и 57 уровней, ровно 100,
##   испорченные данные), совместимость сохранения; полка: короны в 4 домах, медаль ветерана, больше 10 корон —
##   «Зал славы»; тексты на en/ru влезают; всё рисуется без ошибок.
## Запуск: godot --headless --path block_game -s tests/test_v022_progression.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
var drawn := 0
const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Chapters := preload("res://scripts/chapters.gd")
const Trophies := preload("res://scripts/trophies.gd")
const Home3D := preload("res://scripts/home3d/home3d.gd")
const Art := preload("res://scripts/home3d/trophy_art3d.gd")
const SAVE := "user://save.cfg"


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		failed += 1
		printerr("  FAIL ", msg)


func _initialize() -> void:
	had_save = FileAccess.file_exists(SAVE)
	save_bytes = FileAccess.get_file_as_bytes(SAVE) if had_save else PackedByteArray()
	Home3D.force = true
	g = load("res://scripts/game.gd").new()
	root.add_child(g)


func _process(_d: float) -> bool:
	frame += 1
	if frame < 3:
		return false
	if frame == 3:
		I18n.set_lang("ru")
		g.tut.enabled = false
		g.tour.enabled = false
		g.assist.track = false
		_test_chapters()
		_test_gems()
		_test_texts()
		_test_meta_save()
		_test_migrate_rules()
		_test_migrate_1336(g)
		_test_migrate_57(g)
		_test_content_end(g)
		_test_win(g)
		_test_crown_3d()
		_test_shelf_rooms()
		_test_many_crowns(g)
		_test_fit()
		_start_drawing()
		return false
	if frame == 5:
		# «Новая глава скоро», полка 2D и «Зал славы» поверх запасного 2D-дома
		g.home3d.set_quality("2d", true)
		g.go_home()
		g.chapter_ui.mode = "end"
		g.chapter_ui.node.queue_redraw()
		g.trophy_ui.panel_open = true
		g.trophy_ui.album_open = true
		g.queue_redraw()
		return false
	if frame < 8:
		return false
	g.trophy_ui.panel_open = false
	g.trophy_ui.album_open = false
	g.chapter_ui.mode = ""
	if drawn > 0:
		check(true, "короны, самоцветы, медаль, окна ветерана и «Новая глава скоро», экран победы, полка 2D и «Зал славы» нарисованы без ошибок")
	else:
		print("  (рисование в режиме без экрана пропущено)")
	Chapters.content_override = -1
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Итог: ", "ВСЁ ОК" if failed == 0 else "%d ошибок" % failed)
	quit(1 if failed else 0)
	return true


func _step(gm, secs: float) -> void:
	var t := 0.0
	while t < secs:
		gm._process(1.0 / 30.0)
		gm.home3d._process(1.0 / 30.0)
		if gm.home3d.room:
			gm.home3d.room._process(1.0 / 30.0)
			gm.home3d.room.cam._process(1.0 / 30.0)
			if gm.home3d.room.shelf:
				gm.home3d.room.shelf._process(1.0 / 30.0)
		t += 1.0 / 30.0


# ---------- Главы и залы ----------

func _test_chapters() -> void:
	print("— главы: нумерация и «скоро»")
	Chapters.content_override = -1
	check(Chapters.content_levels() == 400 and Chapters.last_level() == 400 and Chapters.count() == 4 and Chapters.is_available(4), "0.26: готовы четыре главы — уровни 1–400 (Главы 2–4 — levels_ch2.gd, levels_ch3.gd, levels_ch4.gd)")
	check(Chapters.playable(301) and Chapters.playable(400) and not Chapters.playable(401) and Chapters.is_content_end(401) and not Chapters.is_content_end(400), "по умолчанию играть можно до 400-го, конец — после 400")
	# как было, когда готова только глава 1 (уровни 1–100)
	Chapters.content_override = 100
	check(Chapters.content_levels() == 100 and Chapters.last_level() == 100 and Chapters.count() == 1, "готова одна глава: уровни 1–100")
	check(Chapters.chapter_of(1) == 1 and Chapters.chapter_of(100) == 1 and Chapters.chapter_of(101) == 2 and Chapters.chapter_of(200) == 2 and Chapters.chapter_of(201) == 3, "глава 1 — уровни 1–100, глава 2 — 101–200, глава 3 — с 201")
	check(Chapters.first_level(2) == 101 and Chapters.last_level_of(2) == 200, "границы главы 2")
	check(Chapters.is_available(1) and not Chapters.is_available(2) and not Chapters.is_available(0), "глава 2 без уровней — «скоро»")
	check(Chapters.playable(100) and not Chapters.playable(101) and not Chapters.playable(0), "в уровень 101 пока играть нельзя")
	check(not Chapters.is_content_end(100) and Chapters.is_content_end(101), "max_level 101 — все готовые уровни пройдены (ждём главу 2)")
	check(Chapters.hall_of(1) == 1 and Chapters.hall_of(10) == 1 and Chapters.hall_of(11) == 2 and Chapters.hall_of(101) == 11, "сквозные номера залов")
	check(Chapters.hall_in_chapter(11) == 1 and Chapters.hall_in_chapter(20) == 10 and Chapters.chapter_of_hall(11) == 2 and Chapters.gem_id(2, 3) == 13, "зал внутри главы и номер самоцвета")
	# дизайнер дописал уровни 101–200 — глава 2 сама становится доступной
	Chapters.content_override = 200
	check(Chapters.count() == 2 and Chapters.is_available(2) and not Chapters.is_available(3), "уровни 101–200 есть — глава 2 доступна, глава 3 «скоро»")
	check(Chapters.playable(150) and not Chapters.is_content_end(101) and Chapters.is_content_end(201), "можно играть уровень 150; конец — после 200")
	Chapters.content_override = 150
	check(Chapters.is_available(2) and Chapters.playable(150) and not Chapters.playable(151), "глава 2 наполовину готова — играть до 150-го")
	Chapters.content_override = -1


func _test_gems() -> void:
	print("— самоцветы и короны")
	Chapters.content_override = 100  # готова только глава 1
	check(Chapters.gems_count(1) == 0 and Chapters.gems_count(10) == 0 and Chapters.gems_count(11) == 1, "самоцвет зала 1 — после 10-го уровня")
	check(Chapters.gems_count(58) == 5 and Chapters.gems(35) == [1, 2, 3], "57 уровней — 5 самоцветов")
	check(Chapters.gems_count(101) == 10 and Chapters.gems_count(250) == 10, "больше 10 самоцветов, чем готовых залов, не бывает")
	check(Chapters.chapter_gems(1, 58) == 5 and Chapters.chapter_gems(2, 58) == 0 and not Chapters.crown_done(1, 58), "корона главы 1: 5 из 10")
	check(Chapters.crown_done(1, 101) and Chapters.crowns_done(101) == 1 and Chapters.chapters_started(101) == 1, "10 самоцветов — корона главы 1 собрана")
	check(Chapters.gem_for_win(10, 10) == 1 and Chapters.gem_for_win(100, 100) == 10, "вручение: 10-й → самоцвет 1, 100-й → 10")
	check(Chapters.gem_for_win(10, 11) == 0 and Chapters.gem_for_win(15, 15) == 0 and Chapters.gem_for_win(110, 110) == 0, "повтор, середина зала, уровень без раскладки — без самоцвета")
	check(Chapters.completes_crown(10) and Chapters.completes_crown(20) and not Chapters.completes_crown(15) and not Chapters.completes_crown(0), "10-й самоцвет главы собирает корону")
	Chapters.content_override = 200
	check(Chapters.gem_for_win(110, 110) == 11 and Chapters.chapter_gems(2, 121) == 2 and Chapters.gems_count(250) == 20, "глава 2 готова: самоцветы 11–20 в короне главы 2")
	Chapters.content_override = -1
	var m = Meta.new()
	check(m.award_gem(30, 30, "2026-11-25") == 3 and m.gem_date(3) == "2026-11-25", "дата самоцвета запоминается")
	check(m.award_gem(30, 31) == 0 and m.gem_date(3) == "2026-11-25", "повтор не меняет дату")
	m.award_gem(100, 100, "2026-12-01")
	check(m.crown_date(1) == "2026-12-01", "дата короны — дата её 10-го самоцвета")
	I18n.set_lang("ru")
	check(m.gem_done_text(3) == "Пройден: 25.11.2026" and m.gem_done_text(1) == "Пройден", "ru: «Пройден: 25.11.2026» / «Пройден»")
	m.gem_seen = 0
	check(m.gems_pending(41) == [1, 2, 3, 4], "не показанные на полке самоцветы — по порядку")
	m.mark_gems_seen(41)
	check(m.gems_pending(41).is_empty() and m.gems_pending(51) == [5], "после показа — только новые")
	var cols := {}
	for gh in range(1, 11):
		cols[Chapters.gem_color(gh)] = true
	check(cols.size() == 10, "10 разных цветов самоцветов главы 1")
	var cols2 := {}
	for gh in range(11, 21):
		cols2[Chapters.gem_color(gh)] = true
	check(cols2.size() == 10 and not cols.has(Chapters.gem_color(11)), "у главы 2 свои цвета")
	check(Chapters.crown_metal(1) != Chapters.crown_metal(2), "у короны каждой главы свой металл")


func _test_texts() -> void:
	print("— тексты (en/ru)")
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		var names := {}
		for gh in range(1, 11):
			names[Chapters.gem_name(gh)] = true
			check(not Chapters.gem_name(gh).begins_with("gem_"), "%s: название самоцвета %d — %s" % [l, gh, Chapters.gem_name(gh)])
		check(names.size() == 10, "%s: 10 разных названий самоцветов" % l)
		check(Chapters.chapter_name(1) == ("Кристальная пещера" if l == "ru" else "Crystal Cave"), "%s: глава 1 — %s" % [l, Chapters.chapter_name(1)])
		check(Chapters.chapter_name(2) == ("Заросшие копи" if l == "ru" else "Overgrown Mines") and Chapters.hall_title(13) == ("Ледяная галерея" if l == "ru" else "Ice Gallery") and Chapters.gem_name(13).find("3") >= 0, "%s: у главы 2 свои названия: %s, %s" % [l, Chapters.hall_title(13), Chapters.gem_name(13)])
		check(Chapters.hall_title(1) == I18n.t("hall_0") and Chapters.crown_name(1).find("1") >= 0, "%s: залы главы 1 — прежние названия" % l)
	I18n.set_lang("ru")
	check(I18n.missing_keys().is_empty(), "все ключи переведены")
	check(I18n.forms("levels_forms", 1336) == "уровней" and I18n.forms("levels_forms", 101) == "уровень", "склонение «уровень/уровней»")


# ---------- Сохранение ----------

func _test_meta_save() -> void:
	print("— сохранение самоцветов и ветерана")
	var m = Meta.new()
	m.hero = "owl"
	m.gem_dates = {1: "2026-11-20", 2: "2026-11-25", 14: "2026-12-02"}
	m.gem_seen = 14
	m.veteran_levels = 1336
	m.veteran_stars = 50
	m.veteran_gift = 2000
	var cfg := ConfigFile.new()
	m.save_to(cfg)
	var m2 = Meta.new()
	m2.load_from(cfg)
	check(m2.gem_dates == {1: "2026-11-20", 2: "2026-11-25", 14: "2026-12-02"} and m2.gem_seen == 14, "даты самоцветов и «показано» сохраняются (и главы 2)")
	check(m2.veteran_levels == 1336 and m2.veteran_stars == 50 and m2.veteran_gift == 2000 and not m2.notice_veteran, "ветеран сохраняется")
	check(cfg.get_value("meta", "trophy_dates", {}) == {1: "2026-11-20", 2: "2026-11-25"} and cfg.get_value("meta", "trophy_seen", 0) == 10, "для старых версий игры — кубки 1–10 в trophy_dates")
	var bad := ConfigFile.new()
	bad.set_value("meta", "gem_dates", {0: "2026-11-20", 3: "вчера", 4: 5, "5": "2026-02-28", 6: "2026-13-01", 5000: "2026-01-01"})
	bad.set_value("meta", "gem_seen", "много")
	bad.set_value("meta", "veteran_levels", "все")
	bad.set_value("meta", "notice_veteran", "да")
	var m3 = Meta.new()
	m3.load_from(bad)
	check(m3.gem_dates.keys() == [5] and m3.gem_seen == 0 and m3.veteran_levels == 0 and not m3.notice_veteran, "испорченные данные отбрасываются")


func _test_migrate_rules() -> void:
	print("— миграция: правила")
	check(Chapters.veteran_gift(1336) == 2000 and Chapters.veteran_gift(150) == 100 and Chapters.veteran_gift(101) == 2 and Chapters.veteran_gift(100) == 0, "подарок: 2 осколка за повтор, не больше 2000")
	var m = Meta.new()
	var st := {}
	check(Chapters.migrate(m, 101, st) == 101 and m.veteran_levels == 0 and m.shards == 0 and m.gems_converted, "ровно 100 уровней — не ветеран, корона собрана, продолжение с 101")
	m = Meta.new()
	check(Chapters.migrate(m, 102, {}) == 101 and m.veteran_levels == 101 and m.veteran_gift == 2 and m.notice_veteran, "101 уровень — ветеран, подарок 2")
	m = Meta.new()
	check(Chapters.migrate(m, 1, {}) == 1 and not m.gems_converted and not m.notice_veteran, "новичок — ничего не меняется")


## Старое сохранение 0.21 (кубки, max_level) — как его пишет прошлая версия
func _old_save(max_level: int, stars: Dictionary, trophy_dates: Dictionary, trophy_seen: int, shards: int) -> void:
	var c := ConfigFile.new()
	c.set_value("progress", "max_level", max_level)
	c.set_value("progress", "stars", stars)
	c.set_value("meta", "hero", "owl")
	c.set_value("meta", "shards", shards)
	c.set_value("meta", "trophy_dates", trophy_dates)
	c.set_value("meta", "trophy_seen", trophy_seen)
	c.set_value("meta", "lantern_fail", maxi(0, max_level - 1))
	c.set_value("tour", "done", true)
	c.set_value("stats", "gift", true)
	c.save(SAVE)


func _fresh(gm) -> void:
	gm.meta = Meta.new()
	gm.stars = {}
	gm.max_level = 1
	gm.chapter_ui.mode = ""


func _test_migrate_1336(gm) -> void:
	print("— миграция: игрок с 1336 уровнями")
	var stars := {}
	for n in range(1, 1337):
		stars[n] = 3 if n % 7 != 0 else 2
	var total0 := 0
	for k in stars:
		total0 += stars[k]
	var rep_stars := 0
	for k in stars:
		if k > 100:
			rep_stars += stars[k]
	var td := {}
	for n in range(1, 11):
		td[n] = "2026-11-%02d" % (10 + n)
	_old_save(1337, stars, td, 10, 5000)
	_fresh(gm)
	gm._load()
	check(gm.max_level == 101 and Chapters.chapter_of(gm.max_level) == 2, "продолжает с уровня 101 — начало главы 2")
	check(Chapters.crown_done(1, gm.max_level) and Meta.gem_count(gm.max_level) == 10, "корона главы 1 собрана — все 10 самоцветов")
	check(gm.meta.gem_dates.size() == 10 and gm.meta.gem_date(10) == "2026-11-20", "даты кубков стали датами самоцветов")
	check(gm.meta.veteran_levels == 1336, "значок «Ветеран: 1336 уровней»")
	check(gm.meta.veteran_gift == 2000 and gm.meta.shards == 7000, "подарок 2000 осколков (1236 повторов × 2, потолок)")
	check(gm.stars.keys().all(func(k): return int(k) <= 100) and gm.stars.size() == 100, "звёзды повторов 101+ сняты с уровней (глава 2 — с чистого листа)")
	check(gm.meta.veteran_stars == rep_stars and gm.total_stars() == total0, "общие звёзды не уменьшились (открытые вещи не закрываются)")
	check(gm.meta.notice_veteran and gm.meta.gem_seen == 0 and gm.meta.gems_converted, "одно доброе сообщение и показ короны на полке впереди")
	check(gm.meta.lantern_fail == 0, "старый номер уровня поражения (фонарь) за 100 — сброшен")
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	check(cfg.get_value("progress", "max_level", 0) == 101 and cfg.get_value("progress", "chapters", 0) == Chapters.SAVE_VERSION, "миграция сразу записана, с версией прогрессии")
	# повторная загрузка — миграция не повторяется
	_fresh(gm)
	gm._load()
	check(gm.max_level == 101 and gm.meta.shards == 7000 and gm.meta.veteran_levels == 1336, "повторная загрузка — без второго подарка")
	# окно ветерана на экране «Дом»
	gm.home3d.set_quality("2d", true)
	gm.go_home()
	_step(gm, 0.2)
	check(gm.chapter_ui.mode == "veteran", "дома — окно ветерана")
	var ts: int = gm.state_time
	gm.chapter_ui.t = 1.0
	gm._touch_down(0, Vector2(360, 200))
	check(gm.chapter_ui.mode == "veteran", "касание мимо кнопки окно не закрывает (и не проходит в дом)")
	gm.chapter_ui.back()
	check(gm.chapter_ui.mode == "" and not gm.meta.notice_veteran, "«Ура!» — окно закрыто и больше не покажется")
	_step(gm, 0.3)
	check(gm.chapter_ui.mode == "", "окно ветерана не возвращается")
	gm.home3d.set_quality("high", true)


func _test_migrate_57(gm) -> void:
	print("— миграция: игрок с 57 уровнями")
	var stars := {}
	for n in range(1, 58):
		stars[n] = 2
	_old_save(58, stars, {1: "2026-11-01", 2: "2026-11-02", 3: "2026-11-03", 4: "2026-11-04", 5: "2026-11-05"}, 5, 321)
	_fresh(gm)
	gm._load()
	check(gm.max_level == 58 and gm.level == 58 and gm.stars.size() == 57, "прогресс не меняется")
	check(Meta.gems(gm.max_level) == [1, 2, 3, 4, 5] and Chapters.chapter_gems(1, gm.max_level) == 5, "5 пройденных залов — 5 самоцветов в короне главы 1")
	check(gm.meta.gem_dates.size() == 5 and gm.meta.gem_date(5) == "2026-11-05", "даты кубков перешли к самоцветам")
	check(gm.meta.veteran_levels == 0 and gm.meta.shards == 321 and not gm.meta.notice_veteran, "не ветеран: без подарка и окна")
	check(gm.meta.gems_pending(gm.max_level) == [1, 2, 3, 4, 5] and gm.meta.gems_converted, "полка один раз покажет, как кубки стали самоцветами")
	# показ на полке 3D с подписью «Кубки стали самоцветами!»
	var h = gm.home3d
	h.quality_manual = true
	h.set_quality("high", true)
	gm.go_home()
	_step(gm, 1.6)
	check(h.revealing() and h.reveal_converted and h.reveal_halls == [1, 2, 3, 4, 5], "дома камера летит к полке: самоцветы встают в корону")
	check(gm.meta.gems_pending(gm.max_level).is_empty() and not gm.meta.gems_converted, "показ запомнен")
	_step(gm, 3.0)
	var sh = h.room.shelf
	check(sh.has_trophy(1) and sh.visible_gems(1) == 5 and not sh.has_trophy(2), "на полке корона главы 1 с 5 самоцветами, дальше — силуэты")
	_step(gm, 4.0)
	check(not h.revealing(), "показ закончился")


# ---------- Конец готовых уровней ----------

func _test_content_end(gm) -> void:
	print("— конец готовых уровней: «Новая глава скоро» (0.22: готовы главы 1–2, конец — после 200)")
	_fresh(gm)
	Chapters.content_override = 200  # 0.25: как в 0.22–0.24 (готовы главы 1–2); Глава 3 «появляется» ниже
	gm.meta.set_hero("owl")
	# 0.22: игрок, пришедший к концу главы 1, продолжает главой 2 (уровень 101 — её первый уровень)
	gm.max_level = 101
	gm.home3d.set_quality("2d", true)
	gm.go_home()
	gm.play_next()
	check(gm.state == gm.State.PLAYING and gm.level == 101 and gm.chapter_ui.mode == "", "«Играть» после 100-го — уровень 101, первый уровень Главы 2")
	gm.go_home()
	gm.max_level = 201
	gm.play_next()
	check(gm.state == gm.State.HOME and gm.chapter_ui.mode == "end", "«Играть» после 200-го — экран «Новая глава скоро», уровень не начинается")
	check(gm.screens.map_last() == 200, "на карте — уровни до 200 и полоса «скоро»")
	gm.chapter_ui.t = 1.0
	gm.chapter_ui.rects["endless"] = Rect2(100, 900, 520, 100)
	gm.chapter_ui.tap(Vector2(360, 950))
	check(gm.chapter_ui.mode == "" and gm.mode == "endless" and gm.state == gm.State.PLAYING, "«Бесконечные глубины» с экрана «Новая глава скоро» — начинается забег")
	gm.go_home()
	gm.play_level(201)
	check(gm.chapter_ui.mode == "end" and gm.state == gm.State.HOME, "уровень 201 с карты/«Дальше» — тоже «скоро», без повтора 195–200")
	gm.chapter_ui.back()
	check(gm.chapter_ui.mode == "", "«Домой» закрывает экран")
	gm.play_level(200)
	check(gm.state == gm.State.PLAYING and gm.level == 200, "пройденные уровни переигрываются как раньше")
	# глава 3 появилась в обновлении — игра продолжается с 201-го
	Chapters.content_override = 300
	gm.go_home()
	gm.play_next()
	check(gm.state == gm.State.PLAYING and gm.level == 201 and gm.chapter_ui.mode == "", "есть уровни главы 3 — «Играть» начинает уровень 201")
	Chapters.content_override = -1
	gm.go_home()
	gm.home3d.set_quality("high", true)


func _test_win(gm) -> void:
	print("— экран победы: «Новый самоцвет!» и «Корона собрана!»")
	_fresh(gm)
	Chapters.content_override = 100  # как при одной готовой главе: после 100-го — «Новая глава скоро»
	gm.meta.set_hero("owl")
	for case in [[10, 1, false], [20, 2, false], [100, 10, true]]:
		gm.max_level = case[0]
		gm.start_level(case[0])
		gm._win()
		check(gm.trophy_ui.win_trophy == case[1] and gm.trophy_ui.win_crown == case[2] and gm.meta.gem_dates.has(case[1]),
			"победа на %d-м — самоцвет %d (%s)%s" % [case[0], case[1], Chapters.gem_name(case[1]), " и корона собрана" if case[2] else ""])
	check(gm.trophy_ui.ceremony_len() > gm.trophy_ui.CEREMONY, "собранная корона — показ дольше")
	check(gm.max_level == 101 and Chapters.is_content_end(gm.max_level), "после 100-го — конец готовых уровней")
	gm.state_time = 1.0
	check(gm.trophy_ui.ceremony() and not gm.trophy_ui.seated(1.0) and gm.trophy_ui.seated(2.0), "самоцвет сначала крупно, потом в гнезде короны")
	check(gm.trophy_ui.tap_win(Vector2(360, 900)) and not gm.trophy_ui.ceremony(), "касание — показ сворачивается")
	gm.screens.rects["next"] = Rect2(110, 700, 500, 120)
	gm.state_time = 2.0
	gm.screens.tap_end(Vector2(360, 760))
	check(gm.state == gm.State.HOME and gm.chapter_ui.mode == "end", "«Дальше» после 100-го — «Новая глава скоро»")
	gm.chapter_ui.back()
	gm.max_level = 34
	gm.start_level(34)
	gm._win()
	check(gm.trophy_ui.win_trophy == 0, "обычный уровень — без самоцвета")
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	check(cfg.get_value("meta", "gem_dates", {}).has(10), "дата самоцвета сразу в save.cfg")
	Chapters.content_override = -1
	# 0.22: глава 2 готова — после 100-го «Дальше» ведёт на 101-й
	gm.max_level = 100
	gm.start_level(100)
	gm._win()
	check(gm.max_level == 101 and not Chapters.is_content_end(gm.max_level), "0.22: после 100-го — не конец, дальше Глава 2")
	gm.screens.rects["next"] = Rect2(110, 700, 500, 120)
	gm.state_time = 2.0
	gm.trophy_ui.tap_win(Vector2(360, 900))
	gm.screens.tap_end(Vector2(360, 760))
	if gm.boost_ui.prelevel.open:
		gm.boost_ui.prelevel.start()  # 0.23: экран перед уровнем (бустеры из подарка «Лавка Уха открылась!»)
	check(gm.state == gm.State.PLAYING and gm.level == 101, "«Дальше» после 100-го — уровень 101")


# ---------- 3D ----------

func _crown_parts(ch: int, filled: int, ghost := false) -> Dictionary:
	var art = Art.new()
	root.add_child(art)
	var p := Node3D.new()
	art.add_child(p)
	art.crown(p, ch, filled, ghost, Color(0.8, 0.8, 1.0))
	var gems := 0
	var ghosts := 0
	var parts := 0
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		parts += 1
		var m: Material = (mi as MeshInstance3D).material_override
		if m == Art.gem_mat():
			gems += 1
		if m == Art.ghost_mat():
			ghosts += 1
	var named := 0
	for k in range(1, 11):
		if p.get_node_or_null("crown/tooth_%d/gem_%d" % [k, k]) != null:
			named += 1
	art.free()
	return {"gems": gems, "ghosts": ghosts, "parts": parts, "named": named}


func _test_crown_3d() -> void:
	print("— 3D-корона: гнёзда заполняются")
	var c0 := _crown_parts(1, 0)
	var c3 := _crown_parts(1, 3)
	var c10 := _crown_parts(1, 10)
	check(c0.gems == 0 and c3.gems == 3 and c10.gems == 10, "в короне столько камней, сколько самоцветов (0, 3, 10)")
	check(c3.named == 3 and c10.named == 10, "у каждого камня свой узел gem_k (для показа)")
	check(c0.parts > 20, "корона собрана (%d деталей)" % c0.parts)
	var gh := _crown_parts(2, 0, true)
	check(gh.ghosts == gh.parts and gh.parts > 0, "силуэт короны — весь полупрозрачный")


func _new_room(kind: String, done: Array, hidden := [], veteran := 0) -> Node3D:
	var vp := SubViewport.new()
	vp.size = Vector2i(360, 640)
	vp.own_world_3d = true
	root.add_child(vp)
	var r = Home3D.ROOMS[kind].new()
	r.setup(kind, 3, {}, {}, true)
	r.trophies_done = done
	r.trophies_hidden = hidden
	r.veteran = veteran
	vp.add_child(r)
	r.build()
	return r


func _drop(r: Node3D) -> void:
	var vp := r.get_parent()
	root.remove_child(vp)
	vp.free()


func _test_shelf_rooms() -> void:
	print("— полка корон во всех домах")
	I18n.set_lang("ru")
	for kind in Meta.HEROES:
		var r = _new_room(kind, [1, 2, 3, 4, 5])
		var sh = r.shelf
		check(sh != null and sh.slots.size() == 10 and sh.first_ch == 1, "%s: 10 мест, с главы 1" % kind)
		if sh == null:
			_drop(r)
			continue
		check(sh.has_trophy(1) and sh.visible_gems(1) == 5 and not sh.has_trophy(2), "%s: корона главы 1 с 5 самоцветами, дальше силуэты" % kind)
		check(sh.labels[1].text == "Кристальная пещера" and sh.labels[2].text == "2" and sh.labels[3].text == "3" and sh.labels[4].text == "4" and sh.labels[5].text == "Скоро", "%s: таблички — «Кристальная пещера», главы 2–4 (готовы, 0.22/0.25/0.26) — номер, глава 5 — «Скоро»" % kind)
		check(sh.gem_node(5) != null and sh.gem_node(6) == null, "%s: самоцвет 5 в гнезде, гнездо 6 пустое" % kind)
		check(sh.medal == null, "%s: не ветеран — без медали" % kind)
		# новый самоцвет «вскакивает» в гнездо
		r.set_trophies([1, 2, 3, 4, 5, 6], [6])
		check(sh.visible_gems(1) == 5 and sh.gem_node(6) == null, "%s: не показанный самоцвет — гнездо пока пустое" % kind)
		r.reveal_trophies([6])
		check(sh.appear.has(6) and sh.gem_node(6) != null and r.focused_shelf(), "%s: показ — самоцвет появляется, камера у полки" % kind)
		for i in 60:
			sh._process(1.0 / 30.0)
		check(not sh.appear.has(6) and sh.gem_node(6).scale.is_equal_approx(Vector3.ONE), "%s: самоцвет встал в гнездо" % kind)
		r.focus_trophy(1)
		check(r.focused_trophy() == 1 and sh.spin_hall == 1, "%s: тап по короне — она покачивается" % kind)
		check(r._inside(sh.slot_center(1) + sh.slot_dir(1) * r.shelf_def.focus_d), "%s: камера у короны не в стене" % kind)
		r.focus_shelf()
		r.set_quality(false)
		check(not sh.high and sh.anims.filter(func(a): return sh.content.is_ancestor_of(a.n)).is_empty(), "%s: простое качество — короны неподвижны" % kind)
		_drop(r)
		# ветеран: корона собрана, медаль с числом уровней
		r = _new_room(kind, Chapters.gems(101), [], 1336)
		sh = r.shelf
		check(sh.visible_gems(1) == 10 and sh.medal != null and String(sh.labels["veteran"].text).find("1336") >= 0, "%s: ветеран — собранная корона и медаль «Ветеран 1336»" % kind)
		r.set_veteran(0)
		check(sh.medal == null, "%s: медаль снимается" % kind)
		_drop(r)


func _test_many_crowns(gm) -> void:
	print("— больше 10 корон: «Зал славы»")
	Chapters.content_override = 1500
	check(Chapters.shelf_first(1201) == 3 and Chapters.needs_album(1201) and not Chapters.needs_album(1001), "12 начатых глав — на полке главы 3–12, остальное — в «Зале славы»")
	var r = _new_room("owl", Chapters.gems(1201))
	var sh = r.shelf
	check(sh.first_ch == 3 and sh.chapter_at(1) == 3 and sh.chapter_at(10) == 12, "полка 3D: места 1–10 — главы 3–12")
	var all := true
	for n in range(1, 11):
		all = all and sh.has_trophy(n)
	check(all and sh.visible_gems(12) == 10 and sh.gem_node(5) == null and sh.gem_node(25) != null, "10 корон на полке, глав 1–2 на полке нет")
	_drop(r)
	_fresh(gm)
	gm.meta.set_hero("owl")
	gm.max_level = 1201
	gm.home3d.set_quality("2d", true)
	gm.go_home()
	var tu = gm.trophy_ui
	tu.open_panel()
	check(tu.shelf_chapter(1) == 3 and tu.shelf_chapter(10) == 12, "полка 2D: те же 10 корон")
	tu.rects["album"] = Rect2(40, 900, 300, 60)
	tu.tap_home(Vector2(100, 930))
	check(tu.album_open and tu.album_chapters() == 13 and tu.album_pages() == 3, "кнопка «Зал славы» — альбом всех 12 глав и следующей")
	var p0: int = tu.album_page
	tu.rects["al_prev"] = Rect2(40, 1000, 110, 64)
	tu.tap_home(Vector2(80, 1030))
	check(tu.album_page == p0 - 1, "листание альбома")
	check(tu.back() and not tu.album_open and tu.panel_open, "«Назад» закрывает альбом (полка остаётся)")
	check(tu.back() and not tu.panel_open, "ещё раз — закрывает полку")
	gm.home3d.set_quality("high", true)
	Chapters.content_override = -1


# ---------- Тексты влезают ----------

func _test_fit() -> void:
	print("— тексты влезают (en/ru)")
	var cu = g.chapter_ui
	var tu = g.trophy_ui
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		var body: String = I18n.t("veteran_text") % [1336, I18n.forms("levels_forms", 1336)]
		var fs: int = cu.multiline_size(body, g.W - 128.0, 250.0, 30, 6)
		check(fs >= 22, "%s: текст окна ветерана влезает крупно (%d)" % [l, fs])
		var end: String = I18n.t("end_text") % Chapters.chapter_name(1)
		fs = cu.multiline_size(end, g.W - 128.0, 230.0, 30, 5)
		check(fs >= 22, "%s: текст «Новая глава скоро» влезает крупно (%d)" % [l, fs])
		for k in ["veteran_title", "end_title", "end_endless", "veteran_ok", "gem_new", "crown_complete", "album_button", "chapter_soon_play"]:
			var s := I18n.t(k)
			check(tu._fit(s, 480.0, 40) >= 26, "%s: «%s» влезает" % [l, s])
		var vt: String = I18n.t("veteran_badge") % [1336, I18n.forms("levels_forms", 1336)]
		check(tu._fit(vt, 520.0, 32) >= 24, "%s: «%s» влезает" % [l, vt])
		for gh in range(1, 11):
			check(tu._fit(Chapters.gem_name(gh), 540.0, 44) >= 30, "%s: название самоцвета «%s» влезает" % [l, Chapters.gem_name(gh)])
		var lab: String = I18n.t("chapter_soon_label") % 2
		check(g.screens.fit_size(lab, g.W - 100.0, 26) >= 22, "%s: подпись «%s» на экране «Дом» влезает" % [l, lab])
		var shelf_sum: String = I18n.t("veteran_badge") % [1336, I18n.forms("levels_forms", 1336)] + " · " + I18n.t("trophy_tap")
		check(tu._fit(shelf_sum, g.W - 170.0, 25) >= 18, "%s: подпись у полки с медалью влезает" % l)
	I18n.set_lang("ru")


# ---------- Рисование ----------

func _start_drawing() -> void:
	var node := Node2D.new()
	root.add_child(node)
	node.draw.connect(func():
		for ch in [1, 2, 3, 7]:
			for f in [0, 3, 10]:
				Trophies.draw_crown(node, ch, f, Vector2(360, 600), 200, 1.3)
			Trophies.draw_crown(node, ch, 0, Vector2(360, 600), 60, 2.7, true)
			Trophies.draw_crown(node, ch, 5, Vector2(360, 600), 150, 0.7, false, Color(1, 1, 1, 0.2), [5], {4: 0.5})
		for gh in range(1, 21):
			Trophies.draw_gem(node, gh, Vector2(200, 300), 40, 1.1)
			Trophies.draw_gem(node, gh, Vector2(200, 300), 10, 1.1, true)
		Trophies.draw_rays(node, Color.GOLD, Vector2(360, 600), 150, 1.0)
		Trophies.draw_medal(node, Vector2(100, 100), 20, 1.0)
		drawn += 1)
	node.queue_redraw()
	# окно ветерана, экран победы с короной, полка 2D и альбом — рисуются игрой
	g.meta.veteran_levels = 1336
	g.meta.veteran_gift = 2000
	g.max_level = 100
	g.start_level(100)
	g._win()
	g.state_time = 2.0
	g.chapter_ui.mode = "veteran"
	g.chapter_ui.node.queue_redraw()
	g.queue_redraw()
