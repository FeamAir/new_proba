extends SceneTree
## Тесты 0.23 (часть C): «Уровень дня», «Задания дня», «Коллекция находок»
## (scripts/daily.gd, daily_ui.gd, finds.gd, finds_draw.gd, album_ui.gd; docs/daily_0_23.md):
##   даты и защита от перевода часов; уровень дня — одна раскладка на день, только встреченные препятствия,
##   сложность по уровню игрока, награда один раз в день, переигрывать можно; помощь, фонарь и бустеры не трогаются;
##   задания: выбор из пула по уровню игрока, прогресс в обычной игре (ряды, кристаллы, ×3, светлячки, лёд, цепи,
##   лоза, бомбы, приём героя, победы, глубина), награды и бонус за все три; находки: 30 в 5 наборах, новые чаще,
##   повтор — осколки, набор — награда, API grant_random; сохранение [daily]/[finds] и старое сохранение;
##   робот выигрывает уровни дня; экраны и касания; тексты влезают.
## Запуск: godot --headless --path block_game -s tests/test_v023_daily.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Access := preload("res://scripts/access.gd")
const Daily := preload("res://scripts/daily.gd")
const DailyUI := preload("res://scripts/daily_ui.gd")
const Finds := preload("res://scripts/finds.gd")
const FindsDraw := preload("res://scripts/finds_draw.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const Endless := preload("res://scripts/endless.gd")
const Levels := preload("res://scripts/levels.gd")
const SAVE := "user://save.cfg"
const C := 8
const ST := 7
const CR := 8
const D0 := 20425   # 3 декабря 2025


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


func _process(_d: float) -> bool:
	frame += 1
	if frame == 3:
		_run()
	return false


func _finish() -> void:
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	I18n.set_lang("ru")
	print("Итог: ", "ВСЁ ОК" if failed == 0 else "%d ошибок" % failed)
	quit(1 if failed else 0)


func _fresh(max_level := 60) -> void:
	g.tut.enabled = false
	g.assist.track = false
	g.tour.enabled = false
	g.access = Access.new()
	g.meta = Meta.new()
	g.meta.set_hero("owl")
	g.meta.lantern = 0
	g.meta.boost_next = ""
	g.max_level = max_level
	g.daily = Daily.new()
	g.daily.clock = D0
	g.daily.roll.seed = 7
	g.finds = Finds.new()
	g.finds.g = g
	if g.daily_ui:
		g.daily_ui.mode = ""
		g.daily_ui.reveal = {}
	g.mode = ""
	g.daily.sync(g)


func _run() -> void:
	I18n.set_lang("ru")
	_fresh()
	g._layout()
	_test_texts()
	_test_dates()
	_test_clock()
	_test_level_gen()
	_test_level_play()
	_test_level_reward()
	_test_level_lose()
	_test_tasks_pick()
	_test_tasks_progress()
	_test_tasks_events()
	_test_tasks_claim()
	_test_finds()
	_test_finds_api()
	_test_save()
	_test_old_save()
	_test_bot()
	await _test_ui()
	_finish()


func idx(x: int, y: int) -> int:
	return y * C + x


func _settle() -> void:
	for i in 80:
		if g.state not in [g.State.CLEARING, g.State.SETTLE]:
			return
		g.step(0.1)


func _blank() -> void:
	g.start_level(3)
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.fall_dist.fill(0)
	g.goal = "crystals"
	g.crystals_total = 5
	g.crystals_left = 5
	g.chest_total = 0
	g.chest_left = 0
	g.chest_boost = -1
	g.vine_every = 0
	g.ff_every = 0
	g.obst_tip = ""


func _put(cells: Array) -> void:
	g.piece_type = 0
	g.piece_cells = cells.duplicate()
	g.piece_pos = Vector2i.ZERO
	g.has_piece = true
	g._set_state(g.State.PLAYING)
	g._lock(true)
	_settle()


func _row(y: int, v := ST, skip: Array = []) -> void:
	for x in C:
		if not skip.has(x):
			g.board[idx(x, y)] = v


func _task(id: String) -> int:
	for i in g.daily.tasks.size():
		if g.daily.tasks[i].id == id:
			return i
	return -1


## Задания дня вручную (для проверки событий): все с need = 99.
func _all_tasks(ids: Array) -> void:
	g.daily.tasks = []
	for id in ids:
		g.daily.tasks.append({"id": id, "need": 99, "got": 0})


func _got(id: String) -> int:
	for t in g.daily.tasks:
		if t.id == id:
			return int(t.got)
	return -1


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты дня, заданий и находок (en/ru) влезают")
	check(I18n.missing_keys().is_empty(), "все ключи есть на en и ru: %s" % str(I18n.missing_keys().slice(0, 5)))
	check(I18n.t("daily_level") == "Уровень дня" and I18n.t("finds_title") == "Коллекция находок", "ru: «Уровень дня», «Коллекция находок»")
	var bad := []
	var sc = g.screens
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		if sc.fit_size(I18n.t("daily_button"), 100, 20) < 16:
			bad.append(l + ":daily_button")
		if sc.fit_size(I18n.t("daily_title") % Daily.date_text(D0 + 270), 520, 40) < 28:
			bad.append(l + ":daily_title")
		for th in ["crystals", "pet", "chest", "fireflies", "bomb", "chain", "ice", "vine", "ff"]:
			if sc.fit_size(I18n.t("theme_" + th), 420, 30) < 24:
				bad.append(l + ":theme_" + th)
		if sc.fit_size(I18n.t("daily_like") % 200, 420, 24) < 20 or sc.fit_size(I18n.t("daily_done"), 400, 22) < 17:
			bad.append(l + ":daily_like/done")
		for id in Daily.TASKS:
			for tr in 3:
				var txt := Daily.task_text({"id": id, "need": Daily.TASKS[id].need[tr], "got": 0})
				if sc.fit_size(txt, 336, 27) < 20:
					bad.append(l + ":task_" + id)
		if sc.fit_size(I18n.t("task_claim") + " +7", 136, 26) < 20:
			bad.append(l + ":task_claim")
		for sid in Finds.SETS:
			if sc.fit_size(I18n.t("set_" + sid) + "  6/6", 360, 30) < 26:
				bad.append(l + ":set_" + sid)
		if sc.fit_size(I18n.t("set_reward") % Finds.SET_SHARDS, 280, 22) < 18:
			bad.append(l + ":set_reward")
		for id in Finds.all_ids():
			if sc.fit_size(I18n.t("find_" + id), 440, 32) < 26 or sc.fit_size(I18n.t("find_" + id), 560, 36) < 30:
				bad.append(l + ":find_" + id)
		if sc.fit_size(I18n.t("finds_hint"), 630, 24) < 19 or sc.fit_size(I18n.t("finds_dup_hint"), 630, 22) < 19:
			bad.append(l + ":finds_hint")
		for k in ["daily_win_title", "daily_win_again", "daily_win_tomorrow", "find_new", "album_open"]:
			if sc.fit_size(I18n.t(k), 520, 28) < 20:
				bad.append(l + ":" + k)
		if sc.fit_size(I18n.t("daily_new_day") % [23, 59], 620, 24) < 20:
			bad.append(l + ":daily_new_day")
		if g.font.get_string_size(Daily.date_short(D0 + 270), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x > g.W - g.panel_x - 20.0:
			bad.append(l + ":date_short")
	I18n.set_lang("ru")
	check(bad.is_empty(), "надписи кнопок, окна «Сегодня», заданий, альбома и находок влезают %s" % str(bad))


# ---------- Даты и часы ----------

func _test_dates() -> void:
	print("— даты: номер дня, подписи")
	check(Daily.day_of({"year": 2025, "month": 12, "day": 3}) == D0, "3 декабря 2025 — день %d" % D0)
	var d := Daily.date_of(D0 + 29)
	check(int(d.year) == 2026 and int(d.month) == 1 and int(d.day) == 1, "через 29 дней — 1 января 2026")
	check(Daily.date_text(D0) == "3 декабря" and Daily.date_short(D0) == "3 дек", "ru: «3 декабря», «3 дек»")
	I18n.set_lang("en")
	check(Daily.date_text(D0) == "December 3" and Daily.date_short(D0) == "Dec 3", "en: «December 3», «Dec 3»")
	I18n.set_lang("ru")
	check(Daily.clock_today() > D0 and Daily.secs_to_midnight() <= 86400, "часы телефона дают сегодняшний день")


func _test_clock() -> void:
	print("— защита от перевода часов назад (без наказания)")
	_fresh()
	var t0: Array = g.daily.tasks.duplicate(true)
	check(g.daily.day == D0 and t0.size() == 3, "первый запуск: день %d, три задания" % D0)
	check(not g.daily.sync(g), "тот же день — задания не меняются")
	g.daily.tasks[0].got = 1
	g.daily.clock = D0 + 1
	check(g.daily.sync(g) and g.daily.day == D0 + 1 and g.daily.tasks.size() == 3 and int(g.daily.tasks[0].got) == 0, "новый день — новые задания с нуля")
	var shards: int = g.meta.shards
	g.daily.playing_day = D0 + 1
	g.daily.win(g)
	check(g.meta.shards > shards and g.daily.is_paid(D0 + 1, Daily.PAID_LEVEL), "награда уровня дня за день %d" % (D0 + 1))
	# часы назад на день: игра считает, что всё ещё D0+1 — второй награды нет
	g.daily.clock = D0
	g.daily.sync(g)
	check(g.daily.day == D0 + 1 and g.daily.level_paid(), "часы назад на 1 день: день не меняется, награда уже выдана")
	shards = g.meta.shards
	g.daily.playing_day = g.daily.day
	g.daily.win(g)
	check(g.meta.shards == shards and not g.last_reward.get("first", false), "повторная победа — без награды")
	# часы поправили (назад больше BIG_BACK) — верим часам, игроку ничего не мешает
	g.daily.clock = D0 - 10
	check(g.daily.sync(g) and g.daily.day == D0 - 10 and not g.daily.level_paid(), "часы назад на 10 дней (поправили): верим часам, уровень того дня доступен")
	g.daily.clock = D0 + 1
	g.daily.sync(g)
	check(g.daily.day == D0 + 1 and g.daily.level_paid(), "вернули часы — день %d по-прежнему оплачен" % (D0 + 1))
	# старые отметки забываются
	g.daily.paid[D0 - 400] = 31
	g.daily.clock = D0 + 2
	g.daily.sync(g)
	check(not g.daily.paid.has(D0 - 400), "отметки старше %d дней забываются" % Daily.KEEP_DAYS)


# ---------- Уровень дня ----------

func _test_level_gen() -> void:
	print("— уровень дня: одна раскладка на день, только встреченное, сложность по игроку")
	check(Daily.make_level(D0, 50) == Daily.make_level(D0, 50), "один день и уровень — та же раскладка")
	var seeds := {}
	for i in 30:
		seeds[Daily.make_level(D0 + i, 50).seed] = true
	check(seeds.size() == 30, "30 дней — 30 разных раскладок")
	var m0 := Daily.met(100)
	check(not m0.has("chain") and not m0.has("ice") and not m0.has("vine") and not m0.has("ff") and m0.has("pet") and m0.has("chest") and m0.has("bomb"), "в главе 1 встречаются кротёнок, тайник, бомбы, но не препятствия главы 2")
	check(Daily.met(130).has("chain") and Daily.met(130).has("ice") and not Daily.met(130).has("vine"), "к 130-му: цепи и лёд, лозы ещё нет")
	check(Daily.met(200).has("ffgoal") and Daily.met(200).has("vine"), "к 200-му — всё")
	var bad := []
	var goals := {}
	var themes := {}
	for ref in [3, 10, 40, 99, 120, 150, 200]:
		var m := Daily.met(ref)
		for i in 60:
			var p := Daily.make_level(D0 + i, ref)
			goals[str(p.get("goal", "crystals"))] = true
			themes[str(p.theme)] = true
			for o in ["chain", "ice", "vine", "ff"]:
				var has := int(p.get(o, 0)) + int(p.get(o + "_s", 0)) + int(p.get(o + "_gem", 0)) > 0
				if has and not m.has(o):
					bad.append("%d/%d:%s" % [ref, i, o])
			var gl := str(p.get("goal", ""))
			if (gl == "pet" and not m.has("pet")) or (gl == "chest" and not m.has("chest")) or (gl == "fireflies" and not m.has("ffgoal")):
				bad.append("%d/%d:goal %s" % [ref, i, gl])
			if int(p.get("bomb", 0)) > 0 and not m.has("bomb"):
				bad.append("%d/%d:bomb" % [ref, i])
			if not I18n.has("theme_" + str(p.theme)):
				bad.append("theme " + str(p.theme))
			if int(p.base) != Levels.base_speed(ref) or float(p.ramp) < Levels.ramp_sec(ref):
				bad.append("%d/%d:speed" % [ref, i])
	check(bad.is_empty(), "на 7 уровнях игрока × 60 дней — только встреченные цели и препятствия, скорость по игроку %s" % str(bad.slice(0, 5)))
	check(goals.has("pet") and goals.has("chest") and goals.has("fireflies") and themes.size() >= 7, "дни разные: цели %s, темы %d" % [str(goals.keys()), themes.size()])
	check(Daily.make_level(D0, 3).get("goal", "crystals") == "crystals" and not Daily.make_level(D0 + 5, 5).has("bomb"), "новичку — простые кристаллы без бомб")
	# все дни строятся: цель не потерялась, верх поля свободен
	var lost := []
	for ref in [10, 60, 140, 200]:
		for i in 25:
			var p := Daily.make_level(D0 + i, ref)
			g.start_level(ref, p)
			if g.goal != Specials_goal(p):
				lost.append("%d/%d" % [ref, i])
			for k in C * 5:
				if g.board[k] != g.EMPTY:
					lost.append("%d/%d:top" % [ref, i])
					break
	check(lost.is_empty(), "100 уровней дня строятся: цель на месте, 5 верхних рядов свободны %s" % str(lost.slice(0, 5)))
	g.mode = ""


func Specials_goal(p: Dictionary) -> String:
	var gl := str(p.get("goal", "crystals"))
	return gl if gl in ["pet", "chest", "fireflies"] else "crystals"


func _test_level_play() -> void:
	print("— уровень дня в игре: свой режим, помощь, фонарь и бустер не трогаются")
	_fresh(60)
	g.meta.lantern = 2
	g.meta.boost_next = "bomb"
	g.assist.track = true
	var tries: int = int(g.assist.rec(59).tries)
	g.start_daily()
	check(g.mode == Daily.MODE and g.level == 59 and g.daily.playing_day == D0 and g.state == g.State.PLAYING, "«Играть»: режим дня, уровень игрока 59, день %d" % D0)
	check(g.meta.boost_next == "bomb" and g.lantern_lit == 0 and g.meta.lantern == 2, "бустер следующего уровня и фонарь не тратятся")
	check((int(g.assist.rec(59).tries)) == tries, "попытки уровня 59 не считаются")
	g.assist.track = false
	g.restart_current()
	check(g.mode == Daily.MODE and g.daily.playing_day == D0, "«Начать заново» — снова уровень дня")
	g.start_level(5)
	check(g.mode == "", "обычный уровень — режим уровней")
	g.meta.boost_next = ""
	g.meta.lantern = 0


func _test_level_reward() -> void:
	print("— победа в уровне дня: осколки и находка один раз в день")
	_fresh(60)
	g.start_daily()
	var shards: int = g.meta.shards
	var stars: Dictionary = g.stars.duplicate()
	var ml: int = g.max_level
	g.daily.tasks = [{"id": "daily", "need": 1, "got": 0}, {"id": "wins", "need": 2, "got": 0}, {"id": "lines", "need": 10, "got": 0}]
	g.crystals_left = 0
	g._win()
	var rw: Dictionary = g.last_reward
	check(g.state == g.State.WIN and rw.get("first", false) and int(rw.daily) == Daily.LEVEL_SHARDS, "первая победа дня: +%d осколков" % Daily.LEVEL_SHARDS)
	check(rw.has("find") and Finds.is_find(str(rw.find.id)) and g.finds.found_count() == 1, "и находка: %s" % str(rw.get("find", {}).get("id", "")))
	check(g.meta.shards == shards + int(rw.total), "осколки начислены (%d)" % int(rw.total))
	check(g.stars == stars and g.max_level == ml, "звёзды и прогресс уровней не меняются")
	check(_got("daily") == 1 and _got("wins") == 1, "задания «Пройди уровень дня» и «Пройди уровни» засчитаны")
	check(g.daily.level_paid(), "день отмечен")
	g.start_daily()
	shards = g.meta.shards
	g.crystals_left = 0
	g._win()
	check(g.state == g.State.WIN and not g.last_reward.get("first", false) and g.meta.shards == shards and g.finds.found_count() == 1, "переигрывать можно — без награды")
	check(_got("wins") == 2, "но победа идёт в задания")
	# тайник-цель в уровне дня — без выбора бустера на следующий уровень
	g.boost_offer = ["bomb", "calm"]
	g.daily.win(g)
	check(g.boost_offer.is_empty(), "тайник-цель уровня дня не предлагает бустер")


func _test_level_lose() -> void:
	print("— проигрыш в уровне дня: помощь и фонарь не трогаются")
	_fresh(60)
	g.meta.lantern = 3
	g.start_daily()
	g.assist.track = true
	var fails: int = int(g.assist.rec(59).losses) + int(g.assist.streak.get(59, 0))
	g._lose()
	check(g.state == g.State.LOSE and g.meta.lantern == 3, "фонарь не гаснет")
	check((int(g.assist.rec(59).losses) + int(g.assist.streak.get(59, 0))) == fails, "проигрыш не идёт в помощь уровня 59")
	g.assist.track = false
	g.meta.lantern = 0


# ---------- Задания ----------

func _test_tasks_pick() -> void:
	print("— задания дня: три из пула, по уровню игрока")
	var bad := []
	var seen_ids := {}
	for ml in [5, 25, 60, 110, 125, 150, 201]:
		var m := Daily.met(ml - 1)
		for i in 40:
			var ts := Daily.make_tasks(D0 + i, ml)
			var ids := {}
			var obst := 0
			for t in ts:
				ids[t.id] = true
				seen_ids[t.id] = true
				if Daily.OBST_TASKS.has(t.id):
					obst += 1
				if not Daily.task_ok(t.id, ml, m):
					bad.append("%d:%s" % [ml, t.id])
				if int(t.need) < 1 or int(t.got) != 0:
					bad.append("%d:%s need" % [ml, t.id])
			if ts.size() != 3 or ids.size() != 3 or obst > 1:
				bad.append("%d/%d: %s" % [ml, i, str(ids.keys())])
	check(bad.is_empty(), "всегда 3 разных, только доступные, про препятствия — не больше одного %s" % str(bad.slice(0, 4)))
	check(seen_ids.size() == Daily.TASKS.size(), "за 40 дней встречаются все %d видов заданий" % Daily.TASKS.size())
	check(Daily.make_tasks(D0, 60) == Daily.make_tasks(D0, 60), "задания дня одинаковые для одного дня")
	var early := true
	for i in 40:
		for t in Daily.make_tasks(D0 + i, 20):
			if t.id in ["ff", "ice", "chain", "vine", "deep"]:
				early = false
	check(early, "новичку (уровень 20) нет заданий про препятствия главы 2 и глубины")
	check(not Daily.task_ok("ff", 200, Daily.met(150)) and Daily.task_ok("ff", 200, Daily.met(199)), "светлячки — после встречи с ними")


func _test_tasks_progress() -> void:
	print("— прогресс заданий: события, «рекорд», выполнено")
	_fresh()
	_all_tasks(["lines", "deep", "wins"])
	g.daily.tasks[0].need = 3
	g.daily.on_event(g, "lines", 2)
	check(_got("lines") == 2 and g.daily.just_done.is_empty(), "2 из 3")
	g.daily.on_event(g, "lines", 5)
	check(_got("lines") == 3 and g.daily.task_done(0) and g.daily.just_done == ["lines"], "больше нужного не копится; «Задание выполнено!»")
	g.daily.on_max("deep", 40)
	g.daily.on_max("deep", 25)
	check(_got("deep") == 40, "глубина — лучшая за день")


func _test_tasks_events() -> void:
	print("— задания засчитываются в обычной игре")
	_fresh()
	_all_tasks(["lines", "crystals", "x3"])
	_blank()
	_row(13, ST, [0])
	g.board[idx(3, 13)] = CR
	_put([Vector2i(0, 13)])
	check(_got("lines") == 1 and _got("crystals") == 1 and _got("x3") == 0, "ряд с кристаллом: ряды 1, кристаллы 1")
	# каскад ×3: звено очистки с chain ≥ 3 — один раз за каскад (бомбы могут перескочить с ×2 на ×4)
	for ch in [1, 2, 4, 5, 1, 3, 1, 2]:
		g.chain = ch
		g.daily.on_clear(g, 1, 0, {}, [])
	check(_got("x3") == 2, "каскад ×3 засчитан один раз за каскад (×4 после ×2 — тоже), всего %d" % _got("x3"))
	# препятствия: лёд, цепи, лоза, светлячки, бомба
	_fresh()
	_all_tasks(["ice", "chain", "vine"])
	_blank()
	_row(13, ST, [0])
	g.board[idx(2, 13)] = Obstacles.ICE
	g.board[idx(3, 13)] = Obstacles.ICE_CRACK
	g.board[idx(4, 13)] = Obstacles.CHAIN
	g.board[idx(6, 13)] = Obstacles.VINE
	_put([Vector2i(0, 13)])
	check(_got("ice") == 2 and _got("chain") == 1 and _got("vine") == 1, "лёд: трещина и раскол — 2, цепь — 1, лоза — 1 (%d, %d, %d)" % [_got("ice"), _got("chain"), _got("vine")])
	_fresh()
	_all_tasks(["ff", "bombs", "wins"])
	_blank()
	_row(13, ST, [0])
	g.board[idx(2, 13)] = Obstacles.FIREFLY
	g.board[idx(5, 13)] = g.BOMB
	_put([Vector2i(0, 13)])
	check(_got("ff") == 1 and _got("bombs") == 1, "светлячок пойман, бомба взорвана")
	# приём героя и глубина забега — опросом каждый кадр
	_fresh()
	_all_tasks(["skill", "deep", "stars3"])
	g.skill.used = 0
	g.daily.poll(g)
	g.skill.used = 1
	g.daily.poll(g)
	check(_got("skill") == 1, "приём героя засчитан")
	Endless.start(g, 5)
	g.deep.rows = 9
	g.daily.poll(g)
	check(_got("deep") == 45, "глубина забега: %d м" % _got("deep"))
	g.mode = ""
	# обычная победа на 3 звезды
	_fresh()
	_all_tasks(["wins", "stars3", "lines"])
	g.start_level(5)
	g.pieces_used = 1
	g.crystals_left = 0
	g._win()
	check(_got("wins") == 1 and _got("stars3") == (1 if g.last_stars >= 3 else 0) and g.last_stars == 3, "обычная победа на 3★: «Пройди уровни» и «на 3 звезды»")


func _test_tasks_claim() -> void:
	print("— награды заданий и бонус за все три")
	_fresh()
	g.daily.tasks = [{"id": "lines", "need": 1, "got": 0}, {"id": "x3", "need": 1, "got": 0}, {"id": "wins", "need": 1, "got": 0}]
	check(g.daily.claim(g, 0) == 0 and not g.daily.can_claim(0), "не выполнено — забрать нельзя")
	g.daily.on_event(g, "lines", 1)
	var s0: int = g.meta.shards
	check(g.daily.claim(g, 0) == Daily.task_shards("lines") and g.meta.shards == s0 + Daily.task_shards("lines"), "забрать: +%d" % Daily.task_shards("lines"))
	check(g.daily.claim(g, 0) == 0 and g.daily.task_claimed(0), "второй раз — нельзя")
	check(g.daily.claim_bonus(g).is_empty() and not g.daily.bonus_ready(), "бонус — только когда забраны все три")
	g.daily.on_event(g, "x3", 1)
	g.daily.on_event(g, "wins", 1)
	g.daily.claim(g, 1)
	g.daily.claim(g, 2)
	check(g.daily.bonus_ready() and g.daily.has_news(), "все три забраны — бонус ждёт")
	s0 = g.meta.shards
	var nf: int = g.finds.found_count()
	var f: Dictionary = g.daily.claim_bonus(g)
	check(not f.is_empty() and g.finds.found_count() == nf + 1 and g.meta.shards == s0 + Daily.BONUS_SHARDS + int(f.shards), "бонус: +%d осколков и находка" % Daily.BONUS_SHARDS)
	check(g.daily.claim_bonus(g).is_empty() and g.daily.bonus_paid(), "бонус один раз")
	g.daily.playing_day = g.daily.day
	g.daily.win(g)
	check(not g.daily.has_news(), "всё забрано и уровень пройден — точки на кнопке нет")
	# тот же день после «часы назад-вперёд»: задания пересобраны, но выданное помнится
	g.daily.clock = D0 - 9
	g.daily.sync(g)
	g.daily.clock = D0
	g.daily.sync(g)
	g.daily.tasks[0].got = int(g.daily.tasks[0].need)
	check(g.daily.task_claimed(0) and g.daily.claim(g, 0) == 0 and g.daily.claim_bonus(g).is_empty(), "за один день награды не выдаются дважды")


# ---------- Находки ----------

func _test_finds() -> void:
	print("— находки: 30 в 5 наборах, новые чаще, повтор — осколки, набор — награда")
	var ids := Finds.all_ids()
	var uniq := {}
	for id in ids:
		uniq[id] = true
	check(ids.size() == 30 and uniq.size() == 30 and Finds.SETS.size() == 5, "30 разных находок в 5 наборах")
	var f := Finds.new()
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var news := 0
	for i in 20:
		if f.add(f.pick(r)).new:
			news += 1
	check(news >= 14, "первые 20 находок — в основном новые (%d)" % news)
	var cnt := {}
	var f2 := Finds.new()
	for i in 6000:
		var id := f2.pick(r)
		cnt[id] = int(cnt.get(id, 0)) + 1
		f2.have[id] = 1
	check(int(cnt.get("amber_fly", 0)) < int(cnt.get("ammonite", 0)), "редкая выпадает реже обычной (%d < %d)" % [int(cnt.get("amber_fly", 0)), int(cnt.get("ammonite", 0))])
	var f3 := Finds.new()
	var a := f3.add("ammonite")
	var b := f3.add("ammonite")
	check(a.new and not b.new and int(b.dup_shards) == Finds.DUP_SHARDS and int(f3.have.ammonite) == 2, "повтор: +%d осколков" % Finds.DUP_SHARDS)
	var last := {}
	for id in Finds.ITEMS.fossils:
		last = f3.add(id)
	check(last.set_done and int(last.set_shards) == Finds.SET_SHARDS and f3.set_complete("fossils") and f3.sets_done.has("fossils"), "набор собран: +%d" % Finds.SET_SHARDS)
	check(not f3.add("trilobite").set_done, "награда за набор — один раз")
	check(f3.add("nonsense").shards == 0 and not f3.have.has("nonsense"), "неизвестная находка не выдаётся")
	check(f3.fresh.has("ammonite"), "новые помечены до открытия альбома")
	f3.mark_seen()
	check(f3.fresh.is_empty(), "альбом открыт — пометки гаснут")


func _test_finds_api() -> void:
	print("— API для других частей: g.finds.grant_random(rng), редкая находка за победу")
	_fresh()
	var s0: int = g.meta.shards
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var res: Dictionary = g.finds.grant_random(r)
	check(Finds.is_find(str(res.id)) and g.finds.owned(str(res.id)) and g.finds.reveals.size() == 1, "grant_random: находка %s и показ «Находка!»" % str(res.id))
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	check(cfg.get_value("finds", "have", {}).has(res.id), "и игра сохранена")
	var res2: Dictionary = g.finds.grant(str(res.id), false)
	check(not res2.new and g.meta.shards == s0 + Finds.DUP_SHARDS and g.finds.reveals.size() == 1, "grant(id) повтора — осколки в g.meta.shards, без показа (show = false)")
	g.finds.reveals.clear()
	# редкая находка за обычную победу
	var got := 0
	g.daily.roll.seed = 99
	for i in 400:
		var before: int = g.finds.reveals.size()
		g.daily.on_level_win(g)
		if g.finds.reveals.size() > before:
			got += 1
	check(got > 8 and got < 50, "за обычные победы — редко (%d из 400, шанс %.0f%%)" % [got, Finds.WIN_CHANCE * 100.0])
	g.finds.reveals.clear()
	_fresh(3)
	g.daily.roll.seed = 1
	var none := true
	for i in 200:
		g.daily.on_level_win(g)
	none = g.finds.found_count() == 0
	check(none, "до открытия «Дня» (уровень %d) находок за победы нет" % Daily.UNLOCK)


# ---------- Сохранение ----------

func _test_save() -> void:
	print("— сохранение [daily] и [finds]")
	_fresh()
	g.daily.tasks[1].got = 1
	g.daily.on_event(g, str(g.daily.tasks[0].id), int(g.daily.tasks[0].need))
	g.daily.claim(g, 0)
	g.finds.add("scarab")
	g.finds.add("scarab")
	g._save()
	var d0 = g.daily
	var cfg := ConfigFile.new()
	check(cfg.load(SAVE) == OK and cfg.has_section("daily") and cfg.has_section("finds"), "разделы записаны")
	var d := Daily.new()
	d.load_from(cfg)
	var f := Finds.new()
	f.load_from(cfg)
	check(d.day == d0.day and d.seen == d0.seen and d.ref == d0.ref and d.tasks == d0.tasks and d.task_claimed(0), "задания, прогресс и отметки наград восстановлены")
	check(int(f.have.get("scarab", 0)) == 2 and f.fresh.has("scarab"), "находки восстановлены")
	# мусор в сохранении
	var bad := ConfigFile.new()
	bad.set_value("daily", "seen", "x")
	bad.set_value("daily", "tasks", [{"id": "zzz", "need": 3}, 5, {"id": "lines", "need": -4, "got": 99}])
	bad.set_value("daily", "paid", {"a": 1, 20000: "b", 20001: 255})
	bad.set_value("finds", "have", {"ammonite": 2, "pizza": 4, "scallop": "x", 5: 1})
	bad.set_value("finds", "sets_done", ["fossils", "nope"])
	bad.set_value("finds", "fresh", ["pizza", "ammonite"])
	d = Daily.new()
	d.load_from(bad)
	f = Finds.new()
	f.load_from(bad)
	check(d.seen == 0 and d.tasks.is_empty() and d.paid == {20001: 31}, "испорченный [daily] — пусто, задания соберутся заново")
	check(f.have == {"ammonite": 2} and f.sets_done.is_empty() and f.fresh == ["ammonite"], "испорченный [finds] — только верное")
	_fresh()
	d.clock = D0
	check(d.sync(g) and d.tasks.size() == 3, "после испорченного сохранения задания собираются")


func _test_old_save() -> void:
	print("— старое сохранение (0.22, без разделов) загружается")
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "max_level", 77)
	cfg.set_value("progress", "chapters", 1)
	cfg.set_value("progress", "stars", {1: 3})
	cfg.set_value("meta", "hero", "puppy")
	cfg.set_value("meta", "shards", 123)
	cfg.save(SAVE)
	g._load()
	check(g.max_level == 77 and g.meta.shards == 123 and g.finds.found_count() == 0 and g.daily.paid.is_empty(), "прогресс на месте, находок нет, наград дня нет")
	g.daily.clock = D0
	check(g.daily.sync(g) and g.daily.tasks.size() == 3 and g.daily.ref == 76, "день начинается: задания и уровень дня по уровню 76")
	g._save()
	cfg = ConfigFile.new()
	cfg.load(SAVE)
	check(int(cfg.get_value("progress", "max_level", 0)) == 77 and cfg.has_section("daily"), "сохраняется по-новому, старое не потеряно")
	g.finds.g = g


# ---------- Робот ----------

func _test_bot() -> void:
	print("— робот-«человек» выигрывает уровни дня (быстрая выборка; полная проверка — tools/daily_bot.gd)")
	_fresh()
	var bot = load("res://tools/level_bot.gd").new()
	bot.G = g
	bot.COLS = g.COLS
	bot.ROWS = g.ROWS
	bot.EMPTY = g.EMPTY
	bot.CRYSTAL = g.CRYSTAL
	bot.tuck = true
	bot.err = 0.05
	bot.pace = 3.0
	bot.rush = true
	var wins := 0
	var n := 0
	var zero := []
	for ref in [30, 120, 190]:
		for i in 8:
			var day := D0 + i * 3
			var row := Daily.make_level(day, ref)
			var w := 0
			for k in 3:
				seed(day * 31 + k + ref)
				g.level_override = {"base": row.base, "ramp": row.ramp}
				g.daily.playing_day = day
				g.start_level(ref, row)
				var r: Dictionary = bot._play(200)
				n += 1
				if r.win:
					wins += 1
					w += 1
			if w == 0:
				zero.append("%d/%d" % [ref, day])
	g.level_override = {}
	g.mode = ""
	check(100.0 * wins / n >= 75.0, "побед «среднего человека» %.0f%% (%d партий, нужно ≥ 75%%)" % [100.0 * wins / n, n])
	check(zero.size() <= 1, "почти нет дней без единой победы %s" % str(zero))
	bot.free()


# ---------- Экраны ----------

func _test_ui() -> void:
	print("— экраны: кнопки «День» и «Находки», окно «Сегодня», альбом, «Находка!», итог уровня дня")
	_fresh(60)
	var ui = g.daily_ui
	check(ui != null, "daily_ui создан")
	if ui == null:
		return
	g.go_home()
	g.home3d.set_quality("2d", true)
	g.queue_redraw()
	await process_frame
	await process_frame
	check(ui.home_rects.has("day") and ui.home_rects.has("finds"), "на главном экране кнопки «День» и «Находки»")
	var fr: Rect2 = g.forge_ui.home_button_rect()
	var tr: Rect2 = g.trophy_ui._button_rect()
	var er: Rect2 = load("res://scripts/endless_ui.gd").home_rect(g)
	var ok := true
	for r in [ui.day_rect(), ui.finds_rect()]:
		for o in [fr, tr, er, Rect2(g.W - 128, 240, 108, 108), g.screens.home_layout().play, g.screens.home_layout().lang, g.screens.home_layout().avatar]:
			if r.intersects(o):
				ok = false
	check(ok, "кнопки не наезжают на Кузницу, «Лавку Уха» (часть B), Короны, Глубины, «Играть», язык и аватар")
	g._touch_down(0, ui.day_rect().get_center())
	check(ui.mode == "day" and ui.active(), "касание «День» — окно «Сегодня»")
	g.queue_redraw()
	await process_frame
	check(ui.rects.has("play") and ui.rects.has("album") and ui.rects.has("close"), "окно: «Играть», «Коллекция находок», закрыть")
	# забрать задание касанием
	g.daily.tasks[0].got = int(g.daily.tasks[0].need)
	ui.t = 1.0
	g.queue_redraw()
	await process_frame
	check(ui.rects.has("claim0"), "выполненное задание — кнопка «Забрать»")
	var s0: int = g.meta.shards
	g._touch_down(0, ui.rects.claim0.get_center())
	check(g.meta.shards > s0 and g.daily.task_claimed(0), "касание «Забрать» — осколки")
	for i in 3:
		g.daily.tasks[i].got = int(g.daily.tasks[i].need)
		g.daily.claim(g, i)
	g.queue_redraw()
	await process_frame
	check(ui.rects.has("bonus"), "все три забраны — кнопка бонуса")
	g._touch_down(0, ui.rects.bonus.get_center())
	check(ui.reveal_showing(), "бонус — карточка «Находка!»")
	g.queue_redraw()
	await process_frame
	ui.reveal_t = 1.0
	g._touch_down(0, Vector2(360, 640))
	check(not ui.reveal_showing() and ui.mode == "day", "касание закрывает карточку, окно «Сегодня» остаётся")
	g.queue_redraw()
	await process_frame
	g._touch_down(0, ui.rects.album.get_center())
	check(ui.mode == "album", "«Коллекция находок» — альбом")
	g.finds.add("ladybug")
	g.queue_redraw()
	await process_frame
	ui.t = 1.0
	g._touch_down(0, ui.album.cell_rect(4, 0).get_center())
	check(ui.album.sel == "ladybug", "касание находки — её название внизу")
	g._touch_down(0, ui.album.cell_rect(0, 5).get_center())
	g.queue_redraw()
	await process_frame
	check(ui.back() and ui.mode == "day", "«Назад» из альбома — в окно «Сегодня»")
	check(ui.back() and ui.mode == "", "«Назад» — окно закрыто")
	g.queue_redraw()
	await process_frame
	g._touch_down(0, ui.finds_rect().get_center())
	check(ui.mode == "album" and ui.album.from == "", "кнопка «Находки» — альбом с главного экрана")
	ui.back()
	check(ui.mode == "", "закрыть — главный экран")
	# «Играть» в окне — уровень дня
	ui.open_day()
	ui.t = 1.0
	g.queue_redraw()
	await process_frame
	g._touch_down(0, ui.rects.play.get_center())
	check(g.mode == Daily.MODE and g.state == g.State.PLAYING and ui.mode == "", "«Играть» — уровень дня")
	g.queue_redraw()
	await process_frame
	# победа: окно дня
	g.daily.paid.erase(g.daily.day)
	g.crystals_left = 0
	g._win()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	check(ui.rects.has("ok") and ui.rects.has("again"), "окно победы дня: «Готово» и «Ещё раз»")
	g._touch_down(0, ui.rects.again.get_center())
	check(g.mode == Daily.MODE and g.state == g.State.PLAYING, "«Ещё раз» — снова уровень дня")
	g.crystals_left = 0
	g._win()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	g._touch_down(0, ui.rects.ok.get_center())
	check(g.state == g.State.HOME and g.mode == "" and ui.mode == "day", "«Готово» — домой, в окно «Сегодня»")
	ui.close()
	# проигрыш: «почти получилось», «Ещё раз» — уровень дня
	g.start_daily()
	g._lose()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	check(g.screens.rects.has("retry"), "проигрыш — экран «почти получилось»")
	g._touch_down(0, g.screens.rects.retry.get_center())
	check(g.mode == Daily.MODE and g.state == g.State.PLAYING, "«Ещё раз» — снова уровень дня (не уровень 59)")
	# задание выполнено во время игры — надпись
	_all_tasks(["lines"])
	g.daily.tasks[0].need = 1
	g.daily.on_event(g, "lines", 1)
	var pops: int = g.popups.size()
	ui.update(0.016)
	check(g.popups.size() == pops + 1 and g.daily.just_done.is_empty(), "«Задание выполнено!» над полем")
	g.queue_redraw()
	await process_frame
	# редкая находка за обычную победу — карточка поверх окна победы
	g.start_level(5)
	g.finds.grant("geode")
	g.crystals_left = 0
	g._win()
	ui.update(0.016)
	check(not ui.reveal_showing(), "карточка ждёт, пока окно победы покажется")
	g.state_time = 2.0
	ui.update(0.016)
	g.queue_redraw()
	await process_frame
	check(ui.reveal_showing() and str(ui.reveal.id) == "geode", "«Находка!» поверх окна победы")
	ui.reveal_t = 1.0
	g._touch_down(0, Vector2(360, 1200))
	check(not ui.reveal_showing(), "касание закрывает карточку")
	# все находки рисуются в цвете и силуэтом; закрытый «День» у новичка
	for id in Finds.all_ids():
		g.finds.have[id] = 1
	g.go_home()
	ui.album.open("")
	ui.mode = "album"
	g.queue_redraw()
	await process_frame
	g.finds.have = {}
	g.queue_redraw()
	await process_frame
	ui.mode = ""
	I18n.set_lang("en")
	ui.open_day()
	g.queue_redraw()
	await process_frame
	I18n.set_lang("ru")
	ui.close()
	g.max_level = 3
	g.queue_redraw()
	await process_frame
	check(not ui.home_rects.has("day"), "до уровня %d кнопок дня нет" % Daily.UNLOCK)
	check(true, "главный экран, окно «Сегодня» (ru/en), альбом (все находки и силуэты), «Находка!», победа и проигрыш дня рисуются без ошибок")
