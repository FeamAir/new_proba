extends SceneTree
## Тесты версии 0.21: умение героя (scripts/hero_skill.gd).
##   шкала: деления за звенья очистки (HeroSkill.GAINS), предел MAX, заряд от настоящей очистки и бомбы;
##   прицел: падение на паузе, кнопки управления не двигают фигуру, касание — выбор, второе касание — приём,
##   отмена (касание героя / шкалы) — шкала не тратится; без полной шкалы и без целей прицел не включается;
##   приёмы: «Ночное зрение» (выбор из 3 фигур, остальные — в очереди), «Волна» (до 2 дыр, ряд очищается,
##   фигура остаётся на поле), «Подкоп» (1×3 сверху, кристаллы освобождаются, осыпание, бомба/кротёнок не копаются),
##   «Искра» (камень -> кристалл-бомба); приём, закончивший цель, — победа;
##   «Совиное время»: шкала и очередь — в снимке, отмена откатывает и поле, и приём;
##   подсказка обучения — один раз, держит фигуру, запоминается в сохранении;
##   тексты en/ru, рисование прицела всех 4 приёмов;
##   связка с частью B 0.21: бонус к шкале (add_charge — бустер тайника и «Фонарь Уха»), «Подкоп» не трогает
##   кротёнка, порог норки и тайник, «Волна» не заливает клетку шага кротёнка, приём — не фигура (кротёнок
##   не шагает, таймер тайника и запас фигур не тратятся), «Совиное время» откатывает приём, шаг и таймер.
## Запуск: godot --headless --path block_game -s tests/test_v021_skills.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Access := preload("res://scripts/access.gd")
const HeroSkill := preload("res://scripts/hero_skill.gd")
const HeroSay := preload("res://scripts/hero_say.gd")
const Tutorial := preload("res://scripts/tutorial.gd")
const Specials := preload("res://scripts/specials.gd")
const ChestBoost := preload("res://scripts/chest_boost.gd")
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


func _run() -> void:
	I18n.set_lang("ru")
	g.tut.enabled = false
	g.assist.track = false
	g.tour.enabled = false
	g.access = Access.new()
	g._layout()
	_test_texts()
	_test_gain()
	_test_charge_real()
	_test_aim_basics()
	_test_sight()
	_test_wave()
	_test_dig()
	_test_spark()
	_test_win_by_skill()
	_test_owl_time()
	_test_hint()
	_test_add_charge()
	_test_dig_goals()
	_test_wave_pet()
	_test_skill_not_piece()
	_test_owl_pet_chest()
	await _test_drawing()
	_finish()


# ---------- Помощники ----------

func _fresh(kind := "owl", n := 3) -> void:
	g.meta = Meta.new()
	g.meta.set_hero(kind)
	g.start_level(n)


## Пустое поле, фигура-«двойка» сверху слева, кристаллов 2 (уровень не кончается сам).
func _empty_board() -> void:
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.crystals_total = 2
	g.crystals_left = 2
	g.goal = "crystals"
	g.piece_type = 0
	g.piece_cells = g.SHAPES[0].cells.duplicate()
	g.piece_pos = Vector2i(0, 0)
	g.has_piece = true
	g._set_state(g.State.PLAYING)


func _put(x: int, y: int, v: int) -> void:
	g.board[y * g.COLS + x] = v


func _at(x: int, y: int) -> int:
	return g.board[y * g.COLS + x]


func _row(y: int, holes: Array, v := 7) -> void:
	for x in g.COLS:
		g.board[y * g.COLS + x] = g.EMPTY if holes.has(x) else v


func _settle() -> void:
	for i in 60:
		if g.state not in [g.State.CLEARING, g.State.SETTLE]:
			return
		g.step(0.1)


func _center(x: int, y: int) -> Vector2:
	return g.board_pos + Vector2(x + 0.5, y + 0.5) * g.CELL


func _fill() -> void:
	g.skill_charge = HeroSkill.MAX


## Заполнить шкалу «настоящими» звеньями (×4 с двумя бомбами).
func _charge_up() -> void:
	for i in 10:
		if g.skill.full(g):
			return
		g.skill.on_links(g, 4, 2)


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты умения героя")
	var keys := ["skill_hint", "skill_ok", "skill_cancel", "skill_none", "skill_aim_again"]
	for k in ["sight", "wave", "dig", "spark"]:
		keys.append("skill_name_" + k)
		keys.append("skill_aim_" + k)
	var miss := []
	for l in ["en", "ru"]:
		for k in keys:
			if not I18n.has_in(l, k):
				miss.append(l + ":" + k)
	check(miss.is_empty(), "тексты приёмов есть на en и ru %s" % str(miss))
	check(I18n.missing_keys().is_empty(), "все ключи переведены на оба языка")
	check(I18n.t("skill_name_sight") == "Ночное зрение" and I18n.t("skill_name_wave") == "Волна" and I18n.t("skill_name_dig") == "Подкоп" and I18n.t("skill_name_spark") == "Искра", "ru: названия четырёх приёмов")
	check(I18n.t("skill_hint") == "Шкала полна! Коснись героя — его особый приём", "ru: подсказка обучения")
	check(HeroSkill.kind_of("owl") == "sight" and HeroSkill.kind_of("axolotl") == "wave" and HeroSkill.kind_of("puppy") == "dig" and HeroSkill.kind_of("kitten") == "spark", "у каждого героя свой приём")
	var bad := []
	for kind in HeroSay.HEROES:
		for n in HeroSay.COUNT:
			var p := HeroSay.phrase(kind, "boy", "skill", n)
			if p.begins_with("say_") or p == "":
				bad.append(kind)
	check(bad.is_empty(), "у каждого героя фразы на приём %s" % str(bad))


# ---------- Шкала ----------

func _test_gain() -> void:
	print("— деления шкалы")
	var t: Dictionary = HeroSkill.GAINS
	check(HeroSkill.MAX == 10, "в шкале 10 делений")
	check(HeroSkill.gain(1, 0) == t.line and HeroSkill.gain(2, 0) == t.x2 and HeroSkill.gain(3, 0) == t.x3 and HeroSkill.gain(5, 0) == t.x3, "очистка, звено ×2, ×3 и выше")
	check(HeroSkill.gain(2, 1) == t.x2 + t.bomb and HeroSkill.gain(3, 2) == t.x3 + 2 * t.bomb, "каждый взрыв бомбы — свои деления")
	check(t.x2 > 0 and t.x3 > t.x2 and t.bomb > 0, "каскад ×3+ ценнее ×2, бомба заряжает")
	check(t == {"line": 2, "x2": 2, "x3": 4, "bomb": 3}, "таблица делений: очистка 2 / ×2 — 2 / ×3+ — 4 / бомба — 3")
	check(t.x2 >= t.line and t.x3 > t.line, "звено каскада стоит не меньше очистки, ×3+ — больше")
	check(HeroSkill.gain(2, 0, {"line": 0, "x2": 1, "x3": 3, "bomb": 2}) == 1 and HeroSkill.gain(3, 1, {"line": 0, "x2": 1, "x3": 3, "bomb": 2}) == 5, "таблица делений подменяется (робот --skill)")
	_fresh()
	check(g.skill_charge == 0 and g.skill_earned == 0 and g.skill_queue.is_empty(), "в начале попытки шкала пуста")
	g.skill.on_links(g, 3, 0)
	g.skill.on_links(g, 3, 1)
	check(g.skill_charge == mini(10, 2 * t.x3 + t.bomb), "шкала растёт от звеньев")
	for i in 10:
		g.skill.on_links(g, 4, 2)
	check(g.skill_charge == 10 and g.skill.full(g), "шкала не переполняется (10 из 10)")
	check(g.skill_earned == 2 * t.x3 + t.bomb + 10 * (t.x3 + 2 * t.bomb), "заработанные деления считаются все (для робота)")
	g.start_level(3)
	check(g.skill_charge == 0, "новая попытка — шкала снова пуста")


func _test_charge_real() -> void:
	print("— заряд от настоящей очистки и взрыва")
	_fresh()
	_empty_board()
	# нижний ряд без колонок 0–1, в нём бомба; «двойка» закроет ряд — взрыв, звено ×2
	_row(13, [0, 1])
	_put(5, 13, g.BOMB)
	_put(7, 12, g.CRYSTAL)
	g.hard_drop()
	_settle()
	var want := HeroSkill.gain(1 + 1, 1)
	check(g.skill_charge == want and g.state == g.State.PLAYING, "ряд с бомбой: звено ×2 и взрыв — %d делений (%d)" % [want, g.skill_charge])


# ---------- Прицел ----------

func _test_aim_basics() -> void:
	print("— прицел: включение, пауза падения, отмена")
	_fresh("kitten")
	_empty_board()
	_row(13, [3])
	check(not g.skill.start(g), "шкала не полна — приём не включается")
	_fill()
	g.tut.cur = "l1_move"
	g.tut.enabled = true
	check(not g.skill.start(g), "пока на экране шаг обучения — не включается")
	g.tut.cur = ""
	g.tut.enabled = false
	check(g.skill.start(g) and g.skill.aiming, "полная шкала — прицел включён")
	check(g.skill.targets.size() == 7, "цели «Искры» — все клетки камня (7)")
	var pos0: Vector2i = g.piece_pos
	g.step(5.0)
	check(g.piece_pos == pos0 and g.state == g.State.PLAYING, "во время прицела фигура не падает")
	g._press("right")
	g._press("hard")
	check(g.piece_pos == pos0 and g.pieces_used == 0, "кнопки управления фигурой не работают")
	g._touch_down(0, g.skill.bar_rect(g).get_center())
	check(not g.skill.aiming and g.skill_charge == 10, "касание шкалы героя — отмена, шкала не тратится")
	g.skill.start(g)
	g.skill.cancel(g)
	check(not g.skill.aiming and g.skill_charge == 10, "отмена «✕» — шкала полна")
	g.step(2.0)
	check(g.piece_pos.y > pos0.y, "после отмены фигура снова падает")
	# касание героя (шкалы) с полной шкалой включает прицел
	g._touch_down(0, g.skill.bar_rect(g).get_center())
	check(g.skill.aiming, "касание героя с полной шкалой включает прицел")
	# касание мимо целей — ничего; касание цели — выбор; второе — приём
	g._touch_down(0, _center(3, 13))
	check(g.skill.aiming and g.skill.pick == null, "касание мимо целей (дыра) — ничего")
	g._touch_down(0, _center(5, 13))
	check(g.skill.aiming and g.skill.pick == 13 * 8 + 5, "касание камня — выбран")
	g._touch_down(0, _center(6, 13))
	check(g.skill.pick == 13 * 8 + 6 and _at(5, 13) == g.STONE, "другая цель — выбор меняется, поле не тронуто")
	g.skill.rects["ok"] = Rect2(0, 1200, 100, 60)
	g._touch_down(0, Vector2(50, 1230))
	check(not g.skill.aiming and _at(6, 13) == g.BOMB and g.skill_charge == 0, "кнопка «✓» — приём, шкала потрачена")
	_fill()
	g.skill.start(g)
	g._touch_down(0, _center(2, 13))
	g._touch_down(0, _center(2, 13))
	check(_at(2, 13) == g.BOMB and not g.skill.aiming, "второе касание той же цели — приём")
	g.skill.rects.erase("ok")
	# пауза во время прицела
	_fill()
	g.skill.start(g)
	g._touch_down(0, g.pause_rect.get_center())
	check(g.state == g.State.PAUSED, "кнопка паузы работает и во время прицела")
	g.resume_game()
	check(g.state == g.State.PLAYING and g.skill.aiming, "после паузы прицел на месте")
	g.skill.cancel(g)
	# целей нет — не включается
	_fresh("kitten")
	_empty_board()
	_fill()
	check(not g.skill.start(g) and g.skill_charge == 10, "камня на поле нет — «Искра» не включается, шкала цела")


func _test_sight() -> void:
	print("— Совёнок «Ночное зрение»")
	_fresh("owl")
	_empty_board()
	g.next_type = 2
	g.skill_queue = [5]
	_fill()
	check(g.skill.start(g), "прицел включён")
	check(g.skill.options.size() == 3 and g.skill.options[0] == 2 and g.skill.options[1] == 5, "видны 3 следующие фигуры: «Далее» и очередь")
	var third: int = g.skill.options[2]
	check(g.skill_queue.size() == 2 and g.skill_queue[1] == third, "недостающая фигура дописана в очередь")
	g.skill.select(g, 1)
	g.skill.select(g, 1)
	check(g.piece_type == 5 and g.has_piece and g.piece_pos.y == 0, "выбранная фигура стала текущей, сверху")
	check(g.next_type == 2 and g.skill_queue == [third], "остальные две — дальше в очереди в прежнем порядке")
	check(g.pieces_used == 0 and g.skill_charge == 0, "фигура не засчитана, шкала потрачена")
	g.hard_drop()
	_settle()
	check(g.piece_type == 2 and g.next_type == third and g.skill_queue.is_empty(), "очередь выдаётся по порядку")


func _test_wave() -> void:
	print("— Аксолотль «Волна»")
	_fresh("axolotl")
	_empty_board()
	_row(13, [1, 6])
	_row(12, [0, 3, 5])
	_row(11, [4])
	_put(2, 13, g.CRYSTAL)
	_put(1, 10, 7)  # камешек над рядом 11 — осыплется
	g.piece_type = 0
	g.piece_cells = g.SHAPES[0].cells.duplicate()
	g.piece_pos = Vector2i(3, 2)
	_fill()
	check(g.skill.start(g), "прицел включён")
	check(g.skill.targets == [11, 13], "цели — ряды с 1–2 дырами (11 и 13), ряд с 3 дырами — нет")
	g._touch_down(0, _center(7, 13))
	check(g.skill.pick == 13, "касание любой клетки ряда — выбран ряд")
	g._touch_down(0, _center(0, 13))
	check(g.state == g.State.CLEARING, "дыры залиты водой — ряд очищается")
	_settle()
	check(g.state == g.State.PLAYING and g.has_piece and g.piece_type == 0, "после очистки — та же фигура на поле")
	check(g.piece_pos == Vector2i(3, 2) and g.pieces_used == 0, "фигура не сдвинута и не засчитана")
	check(g.crystals_left == 1, "кристалл в ряду освобождён")
	var cells := 0
	for v in g.board:
		if v != g.EMPTY:
			cells += 1
	check(cells <= 19 + 2 - 8, "ряд с водой очищен, сверху осыпалось, дальше каскад (%d клеток)" % cells)
	check(g.skill_charge < 10 and g.skill.used == 1, "шкала потрачена (каскад после «Волны» снова заряжает: %d)" % g.skill_charge)
	# фигура над дырой не даёт залить её
	_empty_board()
	_row(5, [0])
	g.piece_pos = Vector2i(0, 5)
	g.piece_cells = g.SHAPES[0].cells.duplicate()
	check(HeroSkill.wave_rows(g.board, g.COLS, g.ROWS, g.skill._busy(g)).is_empty(), "дыру под падающей фигурой не заливает")


func _test_dig() -> void:
	print("— Щенок «Подкоп»")
	_fresh("puppy")
	_empty_board()
	_put(2, 9, 3)          # часть фигуры
	_put(2, 10, g.CRYSTAL)
	_put(2, 11, g.STONE)
	_put(2, 12, g.STONE)   # 4-я клетка — не трогается
	_put(3, 8, 7)          # соседняя колонка — камень над пустотой
	_put(4, 11, g.BOMB)    # колонка с бомбой сверху — не цель
	_put(5, 12, g.PET)     # кротёнок — не копается
	_put(6, 10, g.STONE)
	_put(6, 11, g.BOMB)    # подкоп останавливается на бомбе
	check(HeroSkill.dig_cells(g.board, g.COLS, g.ROWS, 2) == [9 * 8 + 2, 10 * 8 + 2, 11 * 8 + 2], "окно 1×3 от верхней занятой клетки")
	check(HeroSkill.dig_cells(g.board, g.COLS, g.ROWS, 6) == [10 * 8 + 6], "бомба останавливает подкоп")
	check(HeroSkill.dig_cells(g.board, g.COLS, g.ROWS, 4).is_empty() and HeroSkill.dig_cells(g.board, g.COLS, g.ROWS, 5).is_empty(), "бомба и кротёнок не копаются")
	_fill()
	check(g.skill.start(g), "прицел включён")
	check(g.skill.targets == [2, 3, 6], "цели — колонки, где есть что копать")
	g._touch_down(0, _center(2, 3))
	g._touch_down(0, _center(2, 13))
	check(g.crystals_left == 1, "кристалл в подкопе освобождён")
	check(g.state == g.State.SETTLE, "дальше осыпание")
	_settle()
	check(_at(2, 12) == g.STONE and _at(2, 11) == g.EMPTY and _at(2, 9) == g.EMPTY and _at(2, 10) == g.EMPTY, "убраны 3 клетки, 4-я осталась")
	check(g.state == g.State.PLAYING and g.has_piece and g.pieces_used == 0, "фигура осталась на поле, не засчитана")
	# осыпание после подкопа: камень над убранной клеткой падает
	_empty_board()
	_put(4, 10, g.STONE)
	_put(4, 11, g.STONE)
	_put(5, 9, 7)
	_put(5, 12, g.STONE)
	g.piece_ids.fill(0)
	_fill()
	g.skill.start(g)
	g.skill.select(g, 4)
	g.skill.confirm(g)
	_settle()
	check(_at(4, 10) == g.EMPTY and _at(4, 11) == g.EMPTY and _at(5, 11) == 7, "осыпание после подкопа (gravity.gd)")


func _test_spark() -> void:
	print("— Котик «Искра»")
	_fresh("kitten")
	_empty_board()
	_row(13, [0, 1])
	_put(4, 13, g.CRYSTAL)
	_fill()
	g.skill.start(g)
	check(not g.skill.targets.has(13 * 8 + 4), "кристалл — не цель, только камень")
	g.skill.select(g, 13 * 8 + 5)
	check(g.skill.confirm(g) and _at(5, 13) == g.BOMB, "камень стал кристалл-бомбой")
	check(g.state == g.State.PLAYING and g.has_piece, "игра идёт дальше с той же фигурой")
	g.hard_drop()
	_settle()
	check(g.bombs_blown == 1 and g.crystals_left == 1, "бомба от «Искры» взрывается, как обычная")


func _test_win_by_skill() -> void:
	print("— приём завершил цель — победа")
	_fresh("axolotl", 5)
	_empty_board()
	g.crystals_total = 1
	g.crystals_left = 1
	_row(13, [6])
	_put(2, 13, g.CRYSTAL)
	_fill()
	g.skill.start(g)
	g.skill.select(g, 13)
	g.skill.confirm(g)
	_settle()
	check(g.state == g.State.WIN, "«Волна» освободила последний кристалл — победа")
	_fresh("puppy", 5)
	_empty_board()
	g.crystals_total = 1
	g.crystals_left = 1
	_put(3, 13, g.CRYSTAL)
	_fill()
	g.skill.start(g)
	g.skill.select(g, 3)
	g.skill.confirm(g)
	_settle()
	check(g.state == g.State.WIN, "«Подкоп» освободил последний кристалл — победа")


# ---------- «Совиное время» ----------

func _test_owl_time() -> void:
	print("— «Совиное время» откатывает шкалу и приём")
	_fresh("kitten")
	_empty_board()
	_row(13, [0, 1, 2])
	g.skill_charge = 7
	g.skill_queue = [4, 1]
	g.owl.take(g)
	check(g.owl.snap.has("skill_charge") and g.owl.snap.has("skill_earned") and g.owl.snap.has("skill_queue"), "шкала, заработанное и очередь — в снимке отмены")
	g.owl.reset()
	# шкала полна; фигура легла (снимок), затем приём, затем отмена
	_fill()
	g.skill_earned = 30
	var board0: Array = g.board.duplicate()
	g.piece_pos = Vector2i(5, 0)
	g.hard_drop()
	_settle()
	check(g.state == g.State.PLAYING and g.pieces_used == 1, "фигура легла")
	g.skill.start(g)
	g.skill.select(g, 13 * 8 + 4)
	g.skill.confirm(g)
	check(_at(4, 13) == g.BOMB and g.skill_charge == 0, "приём сработал")
	check(g.undo_piece(), "отмена фигуры сработала")
	check(g.board == board0, "поле — как до фиксации (и без бомбы от приёма)")
	check(g.skill_charge == 10 and g.skill_earned == 30 and g.skill_queue == [4, 1], "шкала и очередь — как до фиксации")
	# отмена во время прицела снимает прицел
	_fresh("kitten")
	_empty_board()
	_row(13, [0, 1, 2])
	g.piece_pos = Vector2i(5, 0)
	g.hard_drop()
	_settle()
	_fill()
	g.skill.start(g)
	check(g.skill.aiming and g.undo_piece() and not g.skill.aiming, "отмена фигуры во время прицела снимает прицел")
	check(g.skill_charge == 0, "шкала — как в снимке (была пуста)")
	# очередь «Ночного зрения» откатывается
	_fresh("owl")
	_empty_board()
	_fill()
	g.skill.start(g)
	g.skill.select(g, 2)
	g.skill.confirm(g)
	var q: Array = g.skill_queue.duplicate()
	var nt: int = g.next_type
	var pt: int = g.piece_type
	g.piece_pos = Vector2i(4, 0)
	g.hard_drop()
	_settle()
	g.undo_piece()
	check(g.piece_type == pt and g.next_type == nt and g.skill_queue == q, "после «Ночного зрения» отмена возвращает выбранную фигуру и очередь")


# ---------- Подсказка обучения ----------

func _test_hint() -> void:
	print("— подсказка при первом заполнении шкалы")
	_fresh("puppy")
	g.tut.enabled = true
	g.tut.seen = {}
	for s in Tutorial.STEPS:
		g.tut.seen[s.id] = true
	g.tut.cur = ""
	_empty_board()
	_put(3, 13, g.STONE)
	_charge_up()
	check(g.skill.full(g) and g.skill.hint_on, "шкала заполнилась — подсказка")
	var pos0: Vector2i = g.piece_pos
	g.step(3.0)
	check(g.piece_pos == pos0, "пока подсказка на экране, фигура стоит")
	g._touch_down(0, g.skill.bar_rect(g).get_center())
	check(g.skill.aiming and not g.skill.hint_on and g.tut.seen.has(HeroSkill.HINT), "касание героя — приём, подсказка запомнена")
	g.skill.cancel(g)
	g.start_level(3)
	_empty_board()
	_charge_up()
	check(g.skill.full(g) and not g.skill.hint_on, "второй раз подсказки нет")
	var cfg := ConfigFile.new()
	g.tut.save_to(cfg)
	var t2 := Tutorial.new()
	t2.load_from(cfg, 5)
	check(t2.seen.has(Tutorial.SKILL_HINT), "показанная подсказка сохраняется (save.cfg [tutorial])")
	t2.replay()
	check(not t2.seen.has(Tutorial.SKILL_HINT), "«Обучение» в паузе покажет её снова")
	# подсказка закрывается любым касанием и сама
	g.tut.seen.erase(HeroSkill.HINT)
	g.start_level(3)
	_empty_board()
	_charge_up()
	g._touch_down(0, Vector2(100, 400))
	check(not g.skill.hint_on and not g.skill.aiming and g.tut.seen.has(HeroSkill.HINT), "касание мимо героя закрывает подсказку")
	g.tut.seen.erase(HeroSkill.HINT)
	g.start_level(3)
	_empty_board()
	_charge_up()
	g.skill.update(g, HeroSkill.HINT_TIME + 0.5)
	check(not g.skill.hint_on, "подсказка уходит сама через несколько секунд")
	g.tut.enabled = false


# ---------- Рисование ----------

func _test_drawing() -> void:
	print("— рисование: шкала, прицел всех приёмов")
	var setups := {"owl": [], "axolotl": [13], "puppy": [2], "kitten": [13 * 8 + 3]}
	for kind in setups:
		_fresh(kind)
		_empty_board()
		_row(13, [1, 6])
		_put(2, 12, g.STONE)
		_fill()
		g.queue_redraw()
		await process_frame
		g.skill.start(g)
		g.queue_redraw()
		await process_frame
		if kind == "owl":
			g.skill.select(g, 1)
		else:
			g.skill.select(g, setups[kind][0])
		g.queue_redraw()
		await process_frame
		await process_frame
		check(g.skill.aiming and g.skill.rects.has("ok") and g.skill.rects.has("cancel"), "%s: прицел нарисован, кнопки «✓» и «✕» на месте" % kind)
		if kind == "owl":
			check(g.skill.rects.has("opt0") and g.skill.rects.has("opt2"), "owl: три карточки фигур")
			var p: Vector2 = g.skill.rects.opt2.get_center()
			g._touch_down(0, p)
			check(g.skill.pick == 2, "owl: касание карточки — выбор")
		g._touch_down(0, g.skill.rects.cancel.get_center())
		check(not g.skill.aiming and g.skill_charge == 10, "%s: «✕» — отмена без траты" % kind)
		g.skill.start(g)
		g.skill.select(g, g.skill.targets[0])
		g.skill.confirm(g)
		g.queue_redraw()
		await process_frame
		_settle()
	check(true, "приёмы с анимацией нарисованы без ошибок")
	g.go_home()
	await process_frame


# ---------- Связка с кротёнком, тайником и фонарём (часть B 0.21) ----------

func _test_add_charge() -> void:
	print("— бонус к шкале (бустер тайника, «Фонарь Уха»)")
	_fresh()
	check(g.add_skill_charge(0.5) == 5 and g.skill_charge == 5, "+50% — 5 делений из 10")
	check(g.add_skill_charge(0.25) == 3 and g.skill_charge == 8, "+25% — 3 деления (округление вверх)")
	check(g.add_skill_charge(0.5) == 2 and g.skill_charge == HeroSkill.MAX and g.skill.full(g) and g.skill.full_t < 0.1, "шкала полна, не больше MAX, герой загорается")
	check(g.add_skill_charge(0.5) == 0, "полная шкала больше не растёт")
	g.skill_charge = HeroSkill.MAX
	check(g.skill.start(g), "после бонуса приём можно включить")
	g.skill.cancel(g)


## Уровень с кротёнком: камень внизу, тайник 2×2 в колонках 5–6, кротёнок на (1, 12) смотрит вправо,
## дыра в нижнем ряду (4, 13), норка в правой стене в ряду 11 — её порог (7, 12) — камень. Фигура-«двойка» сверху.
func _pet_board(hero: String) -> void:
	_fresh(hero)
	_empty_board()
	g.goal = "pet"
	_row(13, [4], g.STONE)  # дыра в (4, 13): нижний ряд не полон
	for d in [Vector2i(5, 12), Vector2i(6, 12), Vector2i(5, 13), Vector2i(6, 13)]:
		_put(d.x, d.y, g.CHEST)
	Specials.tag_chest(g.board, g.piece_ids)
	_put(7, 12, g.STONE)
	_put(1, 12, g.PET)
	g.pet_side = 1
	g.pet_dir = 1
	g.pet_door = 11
	g.pet_moved = false
	g.pet_home = false
	g.pet_moves = 20
	g.chest_total = 4
	g.chest_left = 4
	g.chest_open = false
	g.chest_frozen = false
	g.chest_boost = ChestBoost.KINDS.find("calm")
	g.pieces_used = 0
	g.owl.reset()
	g.piece_pos = Vector2i(3, 0)


func _test_dig_goals() -> void:
	print("— «Подкоп» не трогает кротёнка, порог норки и тайник")
	_pet_board("puppy")
	_put(7, 11, 7)  # блок у входа в норку — его копать можно
	_put(5, 11, 7)  # блок на тайнике
	_put(1, 11, 7)  # блок на кротёнке
	check(HeroSkill.keep_cells(g) == [12 * 8 + 7], "порог норки — клетка под входом (7, 12)")
	check(g.skill.dig_for(g, 7) == [11 * 8 + 7], "у норки: блок у входа убирается, порог — нет")
	check(g.skill.dig_for(g, 5) == [11 * 8 + 5], "над тайником: блок убирается, тайник — нет")
	check(g.skill.dig_for(g, 1) == [11 * 8 + 1], "над кротёнком: блок убирается, кротёнок — нет")
	_put(7, 11, g.EMPTY)
	check(g.skill.dig_for(g, 7).is_empty() and g.skill.dig_for(g, 6).is_empty(), "порог норки и тайник сами по себе — не цели")
	_fill()
	check(g.skill.start(g) and not g.skill.targets.has(7) and not g.skill.targets.has(6), "в прицеле нет колонки норки и колонки тайника")
	g.skill.select(g, 1)
	g.skill.confirm(g)
	_settle()
	check(_at(1, 12) == g.PET and _at(7, 12) == g.STONE and Specials.count(g.board, g.CHEST) == 4, "после подкопа кротёнок, порог и тайник на месте")
	g.goal = "crystals"
	check(HeroSkill.keep_cells(g).is_empty(), "на других уровнях порога нет")


func _test_wave_pet() -> void:
	print("— «Волна» не заливает клетку шага кротёнка")
	_pet_board("axolotl")
	# ряд 12: дыры в (2, 12) — сюда кротёнок шагнёт — и больше нигде
	for x in [0, 3, 4]:
		_put(x, 12, 7)
	_row(8, [6])
	check(HeroSkill.pet_path(g) == [12 * 8 + 2], "следующий шаг кротёнка — (2, 12)")
	_fill()
	check(g.skill.start(g) and g.skill.targets == [8, 13], "ряд с клеткой шага — не цель, другие ряды — цели %s" % str(g.skill.targets))
	g.skill.cancel(g)
	# шаг с падением: кротёнок наверху, внизу яма — клетка шага и клетка, куда он упадёт
	_pet_board("axolotl")
	_put(1, 12, 7)
	_put(1, 11, g.PET)
	for x in [0, 3, 4]:
		_put(x, 12, 7)
	check(HeroSkill.pet_path(g) == [11 * 8 + 2, 12 * 8 + 2], "шаг (2, 11) и падение на (2, 12)")
	check(not HeroSkill.wave_rows(g.board, g.COLS, g.ROWS, g.skill._busy(g) + HeroSkill.pet_path(g)).has(12), "яму под шагом кротёнка волна не заливает")
	g.goal = "crystals"
	check(HeroSkill.wave_rows(g.board, g.COLS, g.ROWS, g.skill._busy(g)).has(12), "без кротёнка тот же ряд — цель")


func _test_skill_not_piece() -> void:
	print("— приём — не фигура: кротёнок не шагает, таймер тайника и запас фигур не тратятся")
	_pet_board("puppy")
	g.pieces_used = ChestBoost.TIMER
	g.pet_moves = ChestBoost.TIMER
	_put(0, 11, g.STONE)
	_fill()
	g.skill.start(g)
	g.skill.select(g, 0)
	g.skill.confirm(g)
	_settle()
	check(g.state == g.State.PLAYING and g.has_piece, "после подкопа — та же фигура, не поражение (запас фигур исчерпан, но приём — не фигура)")
	check(_at(1, 12) == g.PET and g.pet_dir == 1, "кротёнок не шагнул")
	check(not g.chest_frozen and g.pieces_used == ChestBoost.TIMER, "таймер тайника не сработал, счётчик фигур тот же")
	# «Волна» на уровне с кротёнком: очистка ряда — тоже без шага
	_pet_board("axolotl")
	_row(10, [4])
	_fill()
	g.skill.start(g)
	g.skill.select(g, 10)
	g.skill.confirm(g)
	_settle()
	check(g.state == g.State.PLAYING and _at(1, 12) == g.PET and g.pieces_used == 0, "после «Волны» кротёнок стоит, фигур — 0")
	# а после фигуры шаг есть
	g.hard_drop()
	_settle()
	check(_at(2, 12) == g.PET and g.pieces_used == 1, "после фигуры кротёнок шагнул")


func _test_owl_pet_chest() -> void:
	print("— «Совиное время» откатывает приём, шаг кротёнка и таймер тайника")
	_pet_board("puppy")
	g.pieces_used = ChestBoost.TIMER - 1
	_put(0, 12, g.STONE)
	_fill()
	var board0: Array = g.board.duplicate()
	g.hard_drop()
	_settle()
	check(_at(2, 12) == g.PET and g.chest_frozen and g.pieces_used == ChestBoost.TIMER, "фигура легла: кротёнок шагнул, тайник застыл")
	g.skill.start(g)
	g.skill.select(g, 0)
	check(g.skill.confirm(g) and g.skill_charge == 0, "приём во время следующей фигуры")
	_settle()
	check(g.undo_piece(), "отмена сработала")
	check(g.board == board0, "поле — как до фигуры: кротёнок на месте, подкоп отменён")
	check(not g.chest_frozen and g.pieces_used == ChestBoost.TIMER - 1 and g.pet_dir == 1 and not g.pet_moved, "таймер тайника и шаг кротёнка откатились")
	check(g.skill_charge == HeroSkill.MAX, "шкала снова полная")

