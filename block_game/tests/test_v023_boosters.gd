extends SceneTree
## Тесты версии 0.23 (часть B): бустеры перед уровнем, карточки-награды, «Лавка Уха»
## (scripts/boosters.gd, prelevel_ui.gd, reward_cards.gd, shop_ui.gd, owl_hint.gd, boost_ui.gd;
## docs/boosters_0_23.md): запас и покупки только за осколки, товар дня, подарок «Лавка открылась!»
## (старым и новым игрокам, один раз), сохранение и старые сохранения, экран перед уровнем (не мешает
## быстрому повтору), «Совиная подсказка», когда выпадают карточки и что в колодах, тексты en/ru влезают,
## всё рисуется без ошибок.
## Запуск: godot --headless --path block_game -s tests/test_v023_boosters.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
var drawn := 0
const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Boosters := preload("res://scripts/boosters.gd")
const Cards := preload("res://scripts/reward_cards.gd")
const OwlHint := preload("res://scripts/owl_hint.gd")
const Home3D := preload("res://scripts/home3d/home3d.gd")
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
		g.home3d.set_quality("2d", true)
		_test_rules()
		_test_shop_rules()
		_test_pack()
		_test_save()
		_test_old_save()
		_test_prelevel()
		_test_hint()
		_test_cards_roll()
		_test_cards_flow()
		_test_shop_ui()
		_test_fit()
		_start_drawing()
		return false
	if frame < 12:
		_draw_step(frame)
		return false
	if drawn > 0:
		check(true, "экран перед уровнем, карточки, лавка и подарок нарисованы без ошибок (кадров: %d)" % drawn)
	else:
		print("  (рисование в режиме без экрана пропущено)")
	g.boost_ui.shop.open = false
	g.boost_ui.prelevel.open = false
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Итог: ", "ВСЁ ОК" if failed == 0 else "%d ошибок" % failed)
	quit(1 if failed else 0)
	return true


func _fresh(max_level := 30) -> void:
	g.meta = Meta.new()
	g.meta.set_hero("owl")
	g.meta.boost_pack = true  # подарок — отдельный тест
	g.stars = {}
	g.max_level = max_level
	g.mode = ""
	g.level_override = {}
	g.chapter_ui.mode = ""
	g.boost_ui.shop.open = false
	g.boost_ui.prelevel.open = false
	g.boost_ui.cards.offer = []
	g.go_home()


# ---------- Правила ----------

func _test_rules() -> void:
	print("— запас бустеров")
	var m = Meta.new()
	check(Boosters.KINDS == ["bomb", "sticks", "skill", "calm", "hint"], "пять видов: четыре бустера тайника 0.21 и «Совиная подсказка»")
	for k in Boosters.KINDS:
		check(Boosters.COLORS.has(k) and Boosters.PRICES.has(k) and I18n.has("bst_" + k) and I18n.has("bst_" + k + "_s") and I18n.has("bst_" + k + "_d"), "%s: цвет, цена, название, короткое имя, описание" % k)
	check(Boosters.total(m) == 0 and Boosters.count(m, "bomb") == 0, "новый игрок — запас пуст")
	check(Boosters.add(m, "bomb", 2) == 2 and Boosters.count(m, "bomb") == 2, "добавить 2 бомбы")
	check(Boosters.add(m, "nope", 1) == 0 and Boosters.total(m) == 2, "неизвестный вид не добавляется")
	check(Boosters.use(m, "bomb") and Boosters.count(m, "bomb") == 1, "списать одну")
	check(not Boosters.use(m, "calm"), "нет в запасе — не списывается")
	Boosters.add(m, "calm", 100)
	check(Boosters.count(m, "calm") == Boosters.MAX_STACK, "больше %d одного вида не копится" % Boosters.MAX_STACK)
	check(not Boosters.unlocked(10) and Boosters.unlocked(11), "бустеры открываются после первого зала (уровень 11)")


func _test_shop_rules() -> void:
	print("— лавка: цены, покупка за осколки, товар дня")
	# цены против дохода: первая победа зала 2 — 12 осколков + звёзды (до 15) + цепочки; повтор — 3
	var first_hall2: int = Meta.win_reward(true, 0, 3, 1, 15).total
	var first_hall10: int = Meta.win_reward(true, 0, 3, 1, 95).total
	check(first_hall2 >= 25 and first_hall10 <= 50, "доход за первую победу: %d (зал 2) … %d (зал 10)" % [first_hall2, first_hall10])
	for k in Boosters.KINDS:
		var p: int = Boosters.PRICES[k]
		check(p >= 20 and p <= 2 * first_hall2, "%s: цена %d — от 1 до 2 уровней дохода" % [k, p])
	var m = Meta.new()
	m.shards = 50
	check(Boosters.buy(m, "bomb") == "ok" and m.shards == 50 - Boosters.PRICES.bomb and Boosters.count(m, "bomb") == 1, "купить бомбу за %d осколков" % Boosters.PRICES.bomb)
	check(Boosters.buy(m, "bomb") == "poor" and Boosters.count(m, "bomb") == 1 and m.shards == 5, "не хватает осколков — покупки нет, осколки на месте")
	m.shards = 10000
	m.boosters["hint"] = Boosters.MAX_STACK
	check(Boosters.buy(m, "hint") == "full" and m.shards == 10000, "полный запас — не покупается")
	check(Boosters.buy(m, "gold") == "?", "неизвестный товар")
	# товар дня
	var days := ["2026-12-01", "2026-12-02", "2026-12-03", "2026-12-04", "2026-12-05", "2026-12-06"]
	var kinds := {}
	var prev := ""
	var same_row := false
	for d in days:
		var k := Boosters.deal_kind(d)
		check(Boosters.valid(k) and Boosters.deal_kind(d) == k, "товар дня %s — %s (по дате, всегда один и тот же)" % [d, k])
		kinds[k] = true
		if k == prev:
			same_row = true
		prev = k
	check(kinds.size() == Boosters.KINDS.size() and not same_row, "за 5 дней — все виды, два дня подряд товар разный")
	check(Boosters.deal_price("bomb") * 2 == Boosters.deal_full("bomb"), "товар дня: 2 по цене 1 (скидка 50%)")
	m = Meta.new()
	m.shards = 100
	var dk := Boosters.deal_kind("2026-12-03")
	check(Boosters.buy_deal(m, "2026-12-03") == "ok" and Boosters.count(m, dk) == 2 and m.shards == 100 - Boosters.PRICES[dk], "товар дня куплен: +2 за цену одного")
	check(Boosters.buy_deal(m, "2026-12-03") == "sold" and Boosters.count(m, dk) == 2, "второй раз в тот же день — нельзя")
	check(not Boosters.deal_sold(m, "2026-12-04"), "на следующий день — новый товар дня")
	m.shards = 1
	check(Boosters.buy_deal(m, "2026-12-04") == "poor", "товар дня без осколков — нельзя")
	check(Boosters.today().length() == 10, "сегодняшняя дата ГГГГ-ММ-ДД")


func _test_pack() -> void:
	print("— подарок «Лавка Уха открылась!»")
	var m = Meta.new()
	check(not Boosters.check_pack(m, 10) and Boosters.total(m) == 0 and not m.notice_boost, "до 11-го уровня подарка нет")
	check(Boosters.check_pack(m, 11) and m.notice_boost and m.boost_pack, "дошёл до 11-го — подарок и сообщение")
	for k in Boosters.KINDS:
		check(Boosters.count(m, k) == 1, "в подарке — %s ×1" % k)
	check(not Boosters.check_pack(m, 50) and Boosters.total(m) == Boosters.KINDS.size(), "подарок один раз")
	# новый игрок: победа на 10-м уровне открывает лавку
	_fresh(10)
	g.meta.boost_pack = false
	g.start_level(10)
	g._win()
	check(g.meta.boost_pack and g.meta.notice_boost and Boosters.total(g.meta) == 5, "победа на 10-м уровне — подарок новичку")
	g.go_home()
	g.state_time = 2.0
	g.boost_ui.update(0.1)
	check(g.boost_ui.shop.open and g.boost_ui.shop.mode == "welcome", "на главном экране — окно «Лавка Уха открылась!»")
	g.boost_ui.shop.t = 1.0
	g.boost_ui.shop.rects["go"] = Rect2(100, 800, 500, 80)
	g.boost_ui.shop.tap(Vector2(300, 840))
	check(not g.meta.notice_boost and g.boost_ui.shop.open and g.boost_ui.shop.mode == "shop", "«Заглянуть в лавку» — сообщение запомнено, открыта лавка")
	g.boost_ui.shop.back()
	check(not g.boost_ui.shop.open, "«Назад» закрывает лавку")
	g.state_time = 5.0
	g.boost_ui.update(0.1)
	check(not g.boost_ui.shop.open, "сообщение больше не показывается")
	g.meta.notice_boost = true
	g.boost_ui.prelevel.open_for(15)
	g.boost_ui.update(0.1)
	check(not g.boost_ui.shop.open, "пока открыт экран перед уровнем, окно подарка ждёт")
	g.boost_ui.prelevel.open = false
	g.meta.notice_boost = false


func _test_save() -> void:
	print("— сохранение [boosters]")
	var m = Meta.new()
	m.boosters = {"bomb": 3, "hint": 1}
	m.boost_pack = true
	m.notice_boost = true
	m.card_wins = 2
	m.shop_day = "2026-12-03"
	m.boost_keep = true
	m.boost_last = ["bomb", "hint"]
	var cfg := ConfigFile.new()
	m.save_to(cfg)
	var m2 = Meta.new()
	m2.load_from(cfg)
	check(m2.boosters == {"bomb": 3, "hint": 1} and m2.boost_pack and m2.notice_boost and m2.card_wins == 2, "запас, подарок, счётчик карточек")
	check(m2.shop_day == "2026-12-03" and m2.boost_keep and m2.boost_last == ["bomb", "hint"], "день товара дня, «запомнить выбор» и последний выбор")
	# испорченные значения
	var bad := ConfigFile.new()
	bad.set_value("boosters", "have", {"bomb": -4, "gold": 5, "calm": 999, "sticks": "x", 7: 2})
	bad.set_value("boosters", "card_wins", "много")
	bad.set_value("boosters", "pack", 1)
	bad.set_value("boosters", "last", ["bomb", "bomb", "gold", 5, "calm", "hint", "skill"])
	bad.set_value("boosters", "shop_day", 20261203)
	var m3 = Meta.new()
	m3.load_from(bad)
	check(m3.boosters == {"calm": Boosters.MAX_STACK} and m3.card_wins == 0 and not m3.boost_pack and m3.shop_day == "", "испорченные значения отброшены")
	check(m3.boost_last == ["bomb", "calm", "hint"], "последний выбор — без повторов и чужих, не больше 3")


func _test_old_save() -> void:
	print("— старое сохранение (до 0.23)")
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "max_level", 34)
	cfg.set_value("progress", "chapters", 1)
	cfg.set_value("progress", "stars", {1: 3, 2: 3})
	cfg.set_value("meta", "hero", "puppy")
	cfg.set_value("meta", "shards", 120)
	cfg.set_value("meta", "boost_next", "calm")
	cfg.save(SAVE)
	g.meta = Meta.new()
	g._load()
	check(g.meta.boost_pack and g.meta.notice_boost and Boosters.total(g.meta) == 5 and g.meta.shards == 120, "игрок с 33 уровнями получил по бустеру каждого вида, осколки не тронуты")
	check(g.meta.boost_next == "calm" and not g.meta.boost_keep and g.meta.card_wins == 0, "бустер из тайника остался; «запомнить выбор» выключен")
	var c2 := ConfigFile.new()
	check(c2.load(SAVE) == OK and c2.get_value("boosters", "pack", false) == true, "подарок сразу сохранён — второй раз не выдаётся")
	g.meta = Meta.new()
	g._load()
	check(Boosters.total(g.meta) == 5 and g.meta.notice_boost, "после перезапуска — тот же запас, сообщение ещё ждёт показа")
	cfg = ConfigFile.new()
	cfg.set_value("progress", "max_level", 6)
	cfg.set_value("progress", "chapters", 1)
	cfg.set_value("meta", "hero", "owl")
	cfg.save(SAVE)
	g.meta = Meta.new()
	g._load()
	check(not g.meta.boost_pack and Boosters.total(g.meta) == 0, "игрок на 6-м уровне — подарок позже, на 11-м")


# ---------- Экран перед уровнем ----------

func _test_prelevel() -> void:
	print("— экран перед уровнем")
	var pl = g.boost_ui.prelevel
	_fresh(30)
	g.play_level(15)
	check(g.state == g.State.PLAYING and not pl.open, "запас пуст — уровень начинается сразу")
	_fresh(30)
	Boosters.add(g.meta, "bomb", 2)
	Boosters.add(g.meta, "sticks", 1)
	Boosters.add(g.meta, "skill", 1)
	Boosters.add(g.meta, "calm", 1)
	g.play_level(5)
	check(g.state == g.State.PLAYING and g.level == 5 and not pl.open, "уровни 1–10 — без экрана (бустеры ещё не открыты)")
	g.go_home()
	g.play_level(15)
	check(pl.open and pl.level == 15 and g.state == g.State.HOME and g.boost_ui.active(), "уровень 15 с бустерами в запасе — экран перед уровнем")
	check(pl.sel.is_empty(), "по умолчанию ничего не включено")
	check(g.boost_ui.tap(Vector2(10, 10)) and pl.open, "экран забирает касания")
	pl.close()
	check(not pl.open and g.state == g.State.HOME and Boosters.count(g.meta, "bomb") == 2, "«Назад» — домой, бустеры не тронуты")
	g.play_level(15)
	pl.toggle("bomb")
	pl.toggle("sticks")
	check(pl.sel == ["bomb", "sticks"], "включены бомба и палочки")
	pl.toggle("hint")
	check(pl.sel.size() == 2 and pl.toast_t > 0.0, "подсказки нет в запасе — не включается, Ух подсказывает про лавку")
	pl.toggle("skill")
	pl.toggle("calm")
	check(pl.sel.size() == Boosters.SLOTS and not pl.sel.has("calm"), "не больше %d бустеров" % Boosters.SLOTS)
	pl.toggle("skill")
	check(pl.sel == ["bomb", "sticks"], "повторное касание выключает")
	pl.start()
	check(g.state == g.State.PLAYING and g.level == 15 and not pl.open, "«Играть» — уровень начался")
	check(g.boost_bomb and g.boost_sticks > 0 and g.piece_type == 1, "бомба в руке, первая фигура — палочка")
	check(Boosters.count(g.meta, "bomb") == 1 and Boosters.count(g.meta, "sticks") == 0, "бустеры списаны из запаса")
	check(g.meta.boost_last == ["bomb", "sticks"], "выбор записан (для «Запомнить выбор»)")
	g.restart_current()
	check(g.state == g.State.PLAYING and not pl.open and not g.boost_bomb and Boosters.count(g.meta, "bomb") == 1, "«Заново» — без экрана, бустеры второй раз не срабатывают и не тратятся")
	g.start_level(15)
	check(not g.boost_bomb, "«Ещё раз» после поражения — тоже без бустеров")
	# «Запомнить выбор»
	g.go_home()
	g.play_level(16)
	check(pl.sel.is_empty(), "«Запомнить выбор» выключен — снова пусто")
	g.meta.boost_keep = true
	pl.close()
	g.play_level(16)
	check(pl.sel == ["bomb"], "«Запомнить выбор» — включено то, что осталось в запасе (палочек больше нет)")
	pl.start()
	check(g.boost_bomb and Boosters.count(g.meta, "bomb") == 0, "запомненный бустер сработал")
	# начать с карты / «Дальше»: тот же экран
	g.meta.boost_keep = false
	g.go_home()
	g.state = g.State.MAP
	g.play_level(17)
	check(pl.open and g.state == g.State.MAP, "с карты — тот же экран поверх карты")
	pl.toggle("calm")
	pl.toggle("skill")
	pl.start()
	check(g.boost_calm > 0.0 and g.skill_charge > 0, "«20 секунд без разгона» и «+50% умения» сработали")
	# бустеры не переходят на другой уровень
	check(g.boost_ui.take_pending(18).is_empty(), "выбранное сработало один раз")
	# «Бесконечные глубины» — без экрана и без подсказки
	g.go_home()
	g.start_endless()
	check(g.mode == "endless" and g.state == g.State.PLAYING and not pl.open, "«Бесконечные глубины» — без экрана бустеров")
	g.mode = ""


# ---------- «Совиная подсказка» ----------

func _test_hint() -> void:
	print("— «Совиная подсказка»")
	_fresh(30)
	Boosters.add(g.meta, "hint", 1)
	g.play_level(20)
	var pl = g.boost_ui.prelevel
	pl.toggle("hint")
	pl.start()
	check(g.boost_hint == g.pieces_used + Boosters.HINT_PIECES and OwlHint.active(g), "подсказка на %d фигуры" % Boosters.HINT_PIECES)
	OwlHint.update(g)
	var cells: Array = g.hint_cells
	check(cells.size() == g.SHAPES[g.piece_type].cells.size(), "контур — клетки текущей фигуры (%d)" % cells.size())
	var legal := true
	for c in cells:
		if c.x < 0 or c.x >= g.COLS or c.y < 0 or c.y >= g.ROWS or g.board[c.y * g.COLS + c.x] != g.EMPTY:
			legal = false
	var rests := false
	for c in cells:
		if c.y + 1 >= g.ROWS or (g.board[(c.y + 1) * g.COLS + c.x] != g.EMPTY and not cells.has(c + Vector2i(0, 1))):
			rests = true
	check(legal and rests, "место свободно и фигура там лежит (не висит)")
	var key: int = g.hint_key
	OwlHint.update(g)
	check(g.hint_key == key, "место считается один раз на фигуру")
	# поле с одной дырой под палочку: подсказка закрывает ряд
	g.board.fill(g.EMPTY)
	for x in g.COLS:
		if x < 3 or x > 5:
			g.board[(g.ROWS - 1) * g.COLS + x] = g.STONE
	g.board[(g.ROWS - 1) * g.COLS] = g.CRYSTAL
	g.piece_type = 1
	g.piece_cells = g.SHAPES[1].cells.duplicate()
	g.hint_key = -1
	OwlHint.update(g)
	var hc: Array = g.hint_cells
	hc.sort()
	check(hc == [Vector2i(3, g.ROWS - 1), Vector2i(4, g.ROWS - 1), Vector2i(5, g.ROWS - 1)], "палочка — ровно в дыру ряда с кристаллом")
	for i in Boosters.HINT_PIECES:
		g.hard_drop()
		for k in 60:
			if g.state == g.State.PLAYING and g.has_piece:
				break
			g.step(0.1)
	check(not OwlHint.active(g), "после %d фигур подсказка гаснет" % Boosters.HINT_PIECES)


# ---------- Карточки-награды ----------

func _test_cards_roll() -> void:
	print("— карточки: колоды")
	var m = Meta.new()
	m.set_hero("kitten")
	var r := RandomNumberGenerator.new()
	r.seed = 2302
	var a: Array = Cards.roll(r, false, m, 60, 40)
	r.seed = 2302
	var b: Array = Cards.roll(r, false, m, 60, 40)
	check(a.size() == 3 and a == b, "три карточки; одно зерно — одни и те же")
	var stats := {"normal": {}, "great": {}}
	var value := {"normal": 0.0, "great": 0.0}
	var bad := false
	var N := 3000
	for pool in ["normal", "great"]:
		for i in N:
			var cs: Array = Cards.roll(r, pool == "great", m, 60, 40)
			var items := 0
			for cd in cs:
				var tp: String = cd.type
				if tp == "boost" and int(cd.n) > 1:
					tp = "boost2"
				if tp == "shards" and cd.get("big", false):
					tp = "shards_big"
				stats[pool][tp] = int(stats[pool].get(tp, 0)) + 1
				match str(cd.type):
					"shards":
						value[pool] += int(cd.n)
						bad = bad or int(cd.n) <= 0
					"boost":
						value[pool] += Boosters.PRICES[cd.kind] * int(cd.n)
						bad = bad or not Boosters.valid(cd.kind)
					"item":
						items += 1
						value[pool] += int(Meta.item(cd.id).price)
						bad = bad or Meta.item(cd.id).is_empty()
			bad = bad or items > 1
	check(not bad, "все карточки годные, вещь — не больше одной на раздачу")
	var n_all := 3.0 * N
	var it_n: float = stats.normal.get("item", 0) / n_all
	var it_g: float = stats.great.get("item", 0) / n_all
	check(it_n > 0.008 and it_n < 0.04 and it_g > 0.03 and it_g < 0.1, "вещь — редкость: %.1f%% (обычная колода), %.1f%% (щедрая)" % [it_n * 100, it_g * 100])
	var vn: float = value.normal / n_all
	var vg: float = value.great / n_all
	check(vn > 18 and vn < 40 and vg > vn * 1.2, "средняя карточка ≈ уровень дохода: %.0f осколков, щедрая — %.0f" % [vn, vg])
	print("    колода обычная: ", stats.normal, "  щедрая: ", stats.great)
	# нечего дарить — вместо вещи осколки
	var rich = Meta.new()
	rich.set_hero("owl")
	for it in Meta.ITEMS:
		rich.owned.append(it.id)
	for it in Meta.DECOR:
		rich.decor_owned.append(it.id)
	check(Cards.item_candidates(rich, 999, 200).is_empty(), "всё куплено — дарить нечего")
	var no_item := true
	for i in 300:
		for cd in Cards.roll(r, true, rich, 999, 200):
			if cd.type == "item":
				no_item = false
	check(no_item, "вместо вещи — осколки")
	var gifts := Cards.item_candidates(m, 60, 40)
	var ok_gifts := not gifts.is_empty()
	for id in gifts:
		var it := Meta.item(id)
		if it.get("forge", false) or int(it.price) > Cards.ITEM_MAX_PRICE or Meta.lock_reason(id, 60, 40) != "" or (it.has("hero") and it.hero != "kitten") or (it.has("home") and it.home != "kitten"):
			ok_gifts = false
	check(ok_gifts, "в подарок — только недорогие открытые вещи своего героя и его дома (%d)" % gifts.size())
	# выдача
	var gm = Meta.new()
	gm.set_hero("kitten")
	Cards.give(gm, {"type": "shards", "n": 12})
	Cards.give(gm, {"type": "boost", "kind": "hint", "n": 2})
	Cards.give(gm, {"type": "item", "id": gifts[0]})
	check(gm.shards == 12 and Boosters.count(gm, "hint") == 2 and (gm.owned.has(gifts[0]) or gm.decor_owned.has(gifts[0])), "награды выдаются: осколки, бустеры, вещь")


func _win_at(n: int, used_k := 1.0) -> void:
	g.start_level(n)
	g.pieces_used = int(ceil(g.par * used_k))
	g._win()


func _test_cards_flow() -> void:
	print("— карточки: когда выпадают")
	var cu = g.boost_ui.cards
	_fresh(11)
	_win_at(11)
	check(cu.offer.is_empty() and g.meta.card_wins == 1, "1-я победа — карточек нет")
	_win_at(12)
	check(cu.offer.is_empty() and g.meta.card_wins == 2, "2-я — нет")
	_win_at(12, 3.0)
	check(cu.offer.is_empty() and g.meta.card_wins == 2, "повтор без новых звёзд не считается")
	_win_at(13, 3.0)
	check(cu.offer.size() == 3 and g.meta.card_wins == 0 and not cu.great, "3-я засчитанная победа — три карточки (обычная колода)")
	check(not cu.visible(), "сначала — подсчёт осколков (карточки ещё не видны)")
	g.state_time = 3.0
	cu.update(0.1)
	check(cu.visible() and g.boost_ui.active(), "потом — карточки поверх экрана победы")
	check(g.boost_ui.tap(Vector2(360, 100)), "окно забирает касания")
	var sh: int = g.meta.shards
	var bt: int = Boosters.total(g.meta)
	var own: int = g.meta.owned.size() + g.meta.decor_owned.size()
	cu.t = 1.0
	cu.pick(1)
	var cd: Dictionary = cu.offer[1]
	var got := false
	match str(cd.type):
		"shards": got = g.meta.shards == sh + int(cd.n)
		"boost": got = Boosters.total(g.meta) == bt + int(cd.n)
		"item": got = g.meta.owned.size() + g.meta.decor_owned.size() == own + 1
	check(got, "выбрана карточка 2: %s — награда получена" % str(cd))
	cu.pick(0)
	check(cu.picked == 1, "вторую карточку взять нельзя")
	cu.pick_t = 5.0
	cu.tap(Vector2(10, 10))
	check(cu.offer.is_empty() and not g.boost_ui.active(), "касание после показа — окно закрыто, кнопки победы снова доступны")
	# финал зала — сразу и щедрая колода; 3 звезды — щедрая
	_fresh(20)
	_win_at(20, 3.0)
	check(cu.offer.size() == 3 and cu.great, "финал зала (уровень 20) впервые — сразу карточки, щедрая колода")
	g.meta.card_wins = 2
	_win_at(21, 1.0)
	check(cu.offer.size() == 3 and cu.great and g.last_stars == 3, "3 звезды — щедрая колода")
	# «Назад» до выбора — случайная награда не теряется
	g.state_time = 3.0
	cu.update(0.1)
	g.boost_ui.back()
	check(cu.picked >= 0, "«Назад» до выбора — открывается случайная карточка")
	g.boost_ui.back()
	check(cu.offer.is_empty(), "второй «Назад» закрывает")
	# ушли с экрана победы — карточки сгорают
	g.meta.card_wins = 2
	_win_at(22, 1.0)
	g.go_home()
	cu.update(0.1)
	check(cu.offer.is_empty(), "ушли с экрана победы — окна больше нет")
	# до 11-го уровня — нет
	_fresh(5)
	g.meta.card_wins = 2
	_win_at(5)
	check(cu.offer.is_empty() and g.meta.card_wins == 2, "уровни 1–10 — без карточек")
	# окно тайника-цели первее карточек
	_fresh(30)
	g.meta.card_wins = 2
	_win_at(25)
	g.boost_offer = ["bomb", "calm"]
	g.state_time = 3.0
	check(not cu.visible(), "сначала выбор бустера из тайника-цели, потом карточки")
	g.boost_offer = []
	check(cu.visible(), "выбрал — карточки")
	cu.offer = []
	g.go_home()


# ---------- Лавка ----------

func _test_shop_ui() -> void:
	print("— «Лавка Уха»")
	_fresh(9)
	check(not g.boost_ui.tap_home(g.boost_ui.home_rect().get_center()), "до 11-го уровня кнопки лавки нет")
	_fresh(30)
	g.meta.shards = 100
	check(g.boost_ui.tap_home(g.boost_ui.home_rect().get_center()) and g.boost_ui.shop.open, "кнопка на главном экране открывает лавку")
	var sh = g.boost_ui.shop
	check(sh.buy("calm") == "ok" and Boosters.count(g.meta, "calm") == 1 and g.meta.shards == 100 - Boosters.PRICES.calm, "купить «Без разгона» за %d" % Boosters.PRICES.calm)
	var c2 := ConfigFile.new()
	check(c2.load(SAVE) == OK and int(c2.get_value("boosters", "have", {}).get("calm", 0)) == 1, "покупка сразу сохранена")
	g.meta.shards = 3
	check(sh.buy("bomb") == "poor" and sh.toast_t > 0.0 and g.meta.shards == 3, "мало осколков — Ух подсказывает, сколько не хватает")
	g.meta.shards = 500
	var d := Boosters.today()
	var dk := Boosters.deal_kind(d)
	var had := Boosters.count(g.meta, dk)
	check(sh.buy_deal() == "ok" and Boosters.count(g.meta, dk) == had + 2, "товар дня: +2 %s" % dk)
	check(sh.buy_deal() == "sold", "товар дня — раз в день")
	check(g.boost_ui.tap(Vector2(5, 1270)), "лавка забирает касания")
	g.state = g.State.PLAYING
	sh.update(0.1)
	check(not sh.open, "лавка живёт только на главном экране")
	g.go_home()
	# нет денежных покупок
	var bad := false
	for f in ["boosters.gd", "shop_ui.gd", "reward_cards.gd", "prelevel_ui.gd", "boost_ui.gd"]:
		var src := FileAccess.get_file_as_string("res://scripts/" + f).to_lower()
		for w in ["billing", "purchase(", "iap", "admob", "advert", "googleplaybilling", "ads."]:
			if src.contains(w):
				bad = true
				printerr("    ", f, ": ", w)
	check(not bad, "в коде лавки, карточек и бустеров нет покупок за деньги и рекламы")


# ---------- Тексты ----------

func _test_fit() -> void:
	print("— тексты влезают (en/ru)")
	var c = g.boost_ui.node
	c.font = g.font
	check(I18n.missing_keys().is_empty(), "все ключи переведены")
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		for k in Boosters.KINDS:
			check(c.fit(I18n.t("bst_" + k + "_s"), 106.0, 21) >= 16, "%s: короткое имя «%s» на плитке" % [l, I18n.t("bst_" + k + "_s")])
			check(c.fit(Boosters.name_of(k), 370.0, 30) >= 24, "%s: «%s» в лавке" % [l, Boosters.name_of(k)])
			check(c.fit(Boosters.desc_of(k), 370.0, 21) >= 17, "%s: описание «%s» в лавке" % [l, Boosters.desc_of(k)])
			check(c.fit(Boosters.desc_of(k), 600.0, 24) >= 22, "%s: описание «%s» на экране перед уровнем" % [l, Boosters.desc_of(k)])
		for i in range(1, 5):
			var s := I18n.t("shop_say_%d" % i)
			check(c.fit(s, 428.0 * 2.6, 24) >= 20, "%s: реплика Уха %d (3 строки в облачке)" % [l, i])
		for k in ["shop_thanks", "shop_poor"]:
			check(c.fit(I18n.t(k), 428.0 * 2.6, 24) >= 20, "%s: реплика «%s»" % [l, I18n.t(k)])
		check(c.fit(I18n.t("shop_open_text"), 540.0 * 3.6, 26) >= 22, "%s: текст подарка (4 строки)" % l)
		for k in ["pre_hint", "pre_none", "shop_sold", "cards_tap"]:
			check(c.fit(I18n.t(k), 600.0, 26) >= 20, "%s: «%s»" % [l, I18n.t(k)])
		check(c.fit(I18n.t("pre_max") % 3, 600.0, 24) >= 20, "%s: «не больше 3»" % l)
		check(c.fit(I18n.t("shop_need") % [45, I18n.forms("shards_forms", 45)], 620.0, 28) >= 22, "%s: «не хватает»" % l)
		for k in ["shop_title", "cards_title", "cards_title_great", "shop_open_title"]:
			check(c.fit(I18n.t(k), 380.0 if k == "shop_title" else 560.0, 42) >= 32, "%s: заголовок «%s»" % [l, I18n.t(k)])
		for k in ["shop_deal", "shop_buy", "shop_sold_short", "shop_tomorrow", "shop_btn"]:
			check(c.fit(I18n.t(k), 96.0 if k == "shop_btn" else 140.0, 22) >= 16, "%s: «%s» на кнопке" % [l, I18n.t(k)])
		check(c.fit(I18n.t("shop_deal_d") % [2, 1], 320.0, 22) >= 20 and c.fit(I18n.t("shop_deal_next"), 320.0, 18) >= 16, "%s: строки товара дня" % l)
		check(c.fit(I18n.t("pre_goal_crystals") % 8, 820.0, 30) >= 26 and c.fit(I18n.t("goal_fireflies_start"), 820.0, 30) >= 26, "%s: цель уровня (2 строки)" % l)
		check(c.fit(I18n.t("pre_keep"), 380.0, 24) >= 22 and c.fit(I18n.t("pre_count") % [3, 3], 300.0, 24) >= 22, "%s: «Запомнить выбор», «выбрано»" % l)
		for cd in [{"type": "boost", "kind": "calm", "n": 2}, {"type": "shards", "n": 50}, {"type": "item", "id": "ow_mortarboard"}]:
			var ln: Array = Cards.card_lines(cd)
			check(c.fit(ln[0], 186.0, 30) >= 22 and c.fit(ln[1], 186.0, 20) >= 15, "%s: карточка «%s / %s»" % [l, ln[0], ln[1]])
			check(c.fit(Cards._reward_text(cd), 640.0, 28) >= 20, "%s: «%s»" % [l, Cards._reward_text(cd)])
	I18n.set_lang("ru")


# ---------- Рисование ----------

func _start_drawing() -> void:
	g.boost_ui.node.draw.connect(func(): drawn += 1)
	_fresh(30)
	Boosters.add(g.meta, "bomb", 2)
	Boosters.add(g.meta, "hint", 1)


func _draw_step(f: int) -> void:
	match f:
		4:
			g.play_level(34)
			g.boost_ui.prelevel.toggle("bomb")
			g.boost_ui.prelevel.t = 1.0
			g.boost_ui.prelevel.focus = "hint"
		5:
			g.boost_ui.prelevel.toggle("hint")
			g.boost_ui.prelevel.start()
			g.queue_redraw()  # подсказка на поле
		6:
			g.meta.card_wins = 2
			_win_at(35, 1.0)
			g.state_time = 3.0
		7:
			g.boost_ui.cards.offer[0] = {"type": "item", "id": "ow_mortarboard"}
			g.boost_ui.cards.offer[1] = {"type": "boost", "kind": "hint", "n": 2}
			g.boost_ui.cards.pick(0)
			g.boost_ui.cards.pick_t = 0.5
		8:
			g.boost_ui.cards.pick_t = 3.0
		9:
			g.boost_ui.cards.offer = []
			g.go_home()
			g.queue_redraw()  # кнопка лавки
			g.boost_ui.shop.open_shop()
		10:
			g.meta.shop_day = Boosters.today()
			g.boost_ui.shop.buy("calm")
			I18n.set_lang("en")
		11:
			g.boost_ui.shop.open = false
			g.boost_ui.shop.open_welcome()
			I18n.set_lang("ru")
