extends SceneTree
## Тест 0.27: исправления, найденные при съёмке снимков для магазина.
##   1) открытая полка славы (и альбом «Зал славы») — поверх всех кнопок «Дома» («Лавка», «День», «Находки»,
##      «Бесконечные глубины», фонарь); кнопки под ней касания не получают, дом под окном не крутится;
##      всплывающая строка и затемнение перехода — тоже поверх кнопок;
##   2) надписи одного мгновения («ЛУНА РАЗБИТА!» и «КАСКАД ×4», угли / гейзеры, метеориты...) не наползают
##      друг на друга, обычная раскладка «КАСКАД / +очки / кристалл» не сдвигается;
##   3) магазин: «Shelf of Fame» / «Полка славы» — как в игре; лимиты длины; заметки 0.27; версия 27 / 0.27.
## Запуск: godot --headless --path block_game -s tests/test_v027_fixes.gd

const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Access := preload("res://scripts/access.gd")
const EndlessUI := preload("res://scripts/endless_ui.gd")
const SAVE := "user://save.cfg"

var failed := 0
var frame := 0
var g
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


func _process(_d: float) -> bool:
	frame += 1
	if frame == 3:
		_test_draw_order()
		_test_popups()
		_test_store_texts()
		_home_setup()
	if frame == 6:
		_test_home_input()
		_finish()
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


## Тело функции name из исходника (до следующей функции верхнего уровня)
func _body(src: String, name: String) -> String:
	var i := src.find("\nfunc " + name + "(")
	if i < 0:
		return ""
	var j := src.find("\nfunc ", i + 6)
	return src.substr(i, (j if j > 0 else src.length()) - i)


# ---------- 1. Полка славы поверх кнопок ----------

func _test_draw_order() -> void:
	var game_src := FileAccess.get_file_as_string("res://scripts/game.gd")
	var d := _body(game_src, "_draw")
	var home := d.substr(d.find("State.HOME:"), d.find("State.FORGE:") - d.find("State.HOME:"))
	var ov := home.find("trophy_ui.draw_overlay()")
	check(ov > 0, "«Дом»: окно полки рисуется отдельным шагом (trophy_ui.draw_overlay)")
	for k in ["trophy_ui.draw_home()", "lantern.draw_home(", "EndlessUI.draw_home_button(", "boost_ui.draw_home_button()",
			"daily_ui.draw_home()", "assist_ui.draw_home_goal()", "screens.draw_home()"]:
		var at := home.find(k)
		check(at > 0 and at < ov, "полка славы рисуется после: " + k)
	var top := home.find("screens.draw_home_top()")
	check(top > ov and top < home.find("tour.draw("), "всплывающая строка и затемнение — после кнопок и окон, до экскурсии")
	check(home.count("draw_overlay()") == 1, "окно полки рисуется один раз")
	var tsrc := FileAccess.get_file_as_string("res://scripts/trophy_ui.gd")
	var dh := _body(tsrc, "draw_home")
	check(dh != "" and not dh.contains("_draw_panel()") and not dh.contains("_draw_album()"),
		"trophy_ui.draw_home рисует только кнопку (окно — в draw_overlay)")
	var sh := _body(FileAccess.get_file_as_string("res://scripts/screens.gd"), "draw_home")
	check(sh != "" and not sh.contains("_toast("),
		"screens.draw_home: строка и затемнение вынесены в draw_home_top")


func _home_setup() -> void:
	g.tut.enabled = false
	g.assist.track = false
	g.tour.enabled = false
	g.access = Access.new()
	g.meta = Meta.new()
	g.meta.set_hero("owl")
	g.max_level = 60  # открыты «Лавка», «День», «Бесконечные глубины»
	g.go_home()
	g.queue_redraw()


func _test_home_input() -> void:
	var tu = g.trophy_ui
	tu._auto_done = true
	check(g.state == g.State.HOME and not g.home_popup_open(), "«Дом», окон нет")
	tu.open_panel()
	check(g.home_popup_open(), "полка открыта — окно поверх «Дома»")
	var pr: Rect2 = tu._panel_rect()
	var spots := {
		"Бесконечные глубины": EndlessUI.home_rect(g).get_center(),
		"Лавка": g.boost_ui.home_rect().get_center(),
		"День": g.daily_ui.day_rect().get_center(),
		"Находки": g.daily_ui.finds_rect().get_center(),
	}
	for nm in spots:
		var p: Vector2 = spots[nm]
		g._touch_down(0, p)
		check(g.state == g.State.HOME and not g.boost_ui.active() and g.daily_ui.mode == "",
			"касание по «%s» под полкой — кнопка не нажата" % nm)
		if not tu.panel_open:
			tu.open_panel()
	check(pr.has_point(spots["Бесконечные глубины"]) and pr.has_point(spots["Лавка"]), "кнопки и правда под окном полки")
	# дом под окном не крутится
	var src := _body(FileAccess.get_file_as_string("res://scripts/game.gd"), "_touch_drag")
	check(src.contains("not home_popup_open()"), "под открытым окном «Дом» не крутится")
	tu.panel_open = false
	tu.album_open = true
	check(g.home_popup_open(), "альбом «Зал славы» — тоже окно поверх")
	tu.album_open = false
	g.daily_ui.open_day()
	check(g.home_popup_open(), "окно «Сегодня» — тоже окно поверх")
	# окно «День» открыто — полка сама не открывается поверх него
	tu._auto_done = false
	var tsrc := _body(FileAccess.get_file_as_string("res://scripts/trophy_ui.gd"), "draw_home")
	check(tsrc.contains("g.daily_ui.active()"), "полка сама не открывается поверх окна «День»")
	g.daily_ui.close()
	tu._auto_done = true
	check(not g.home_popup_open(), "окна закрыты")


# ---------- 2. Надписи не наползают ----------

func _apart(a: Dictionary, b: Dictionary) -> bool:
	return absf(a.p.y - b.p.y) >= (g.popup_h(a.size) + g.popup_h(b.size)) / 2.0 - 1.1


func _all_apart(msg: String) -> void:
	var ok := true
	for i in g.popups.size():
		for j in range(i + 1, g.popups.size()):
			if not _apart(g.popups[i], g.popups[j]):
				ok = false
	check(ok and g.popups.size() >= 2, msg + " (%d надписи)" % g.popups.size())


func _test_popups() -> void:
	var mid: float = g.board_pos.y + 8.5 * g.CELL
	var px: float = g.board_pos.x + g.COLS * g.CELL / 2.0
	# обычная раскладка очистки не сдвигается
	g.popups.clear()
	g._popup("КАСКАД ×2", Vector2(px, mid - 50), g.ACCENT, 46)
	g._popup("+300", Vector2(px, mid), g.TEXT, 38)
	g._popup("Кристалл!", Vector2(px, mid + 50), g.CRYSTAL_COL, 36)
	check(is_equal_approx(g.popups[0].p.y, mid - 50) and is_equal_approx(g.popups[1].p.y, mid)
		and is_equal_approx(g.popups[2].p.y, mid + 50), "«КАСКАД / +очки / кристалл» — на своих местах, как раньше")
	# 0.26-ошибка: луна разбита каскадом — «ЛУНА РАЗБИТА!» на 10 px выше «КАСКАД ×4»
	g.popups.clear()
	g.ob4 = {"moon_out": 0}
	g.ob4_hit({"moon": 1, "meteor": 1}, Vector2(px, mid))
	g._popup(I18n.t("cascade") % 4, Vector2(px, mid - 50), g.ACCENT, 46)
	g._popup("+900", Vector2(px, mid), g.TEXT, 38)
	_all_apart("луна + метеорит + каскад ×4 + очки — не наползают")
	g.popups.clear()
	g.ob3 = {"ember_out": 0}
	g.ob3_hit({"ember": 2, "geyser": 1}, Vector2(px, mid))
	g._popup(I18n.t("cascade") % 3, Vector2(px, mid - 50), g.ACCENT, 46)
	g._popup("+700", Vector2(px, mid), g.TEXT, 38)
	g._popup("Кристалл!", Vector2(px, mid + 50), g.CRYSTAL_COL, 36)
	_all_apart("угли + гейзер + каскад + очки + кристалл — не наползают")
	g.popups.clear()
	g.ob4 = {"moon_out": 0}
	g.ob4_hit({"moon_held": 1}, Vector2(px, mid))
	g._popup(I18n.t("cascade") % 2, Vector2(px, mid - 50), g.ACCENT, 46)
	_all_apart("«тёмная луна выдержала» + каскад — не наползают")
	# страж и надписи над полем в одной точке
	g.popups.clear()
	var c4: Vector2 = g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 4 * g.CELL)
	for i in 3:
		g._popup("надпись %d" % i, c4, g.ACCENT, 44)
	_all_apart("три надписи в одной точке — стопкой")
	# крупный текст: зазор больше, всё равно не наползают
	g.access.big = true
	g.popups.clear()
	g.ob4_hit({"moon": 2}, Vector2(px, mid))
	g._popup(I18n.t("cascade") % 4, Vector2(px, mid - 50), g.ACCENT, 46)
	g._popup("+900", Vector2(px, mid), g.TEXT, 38)
	_all_apart("крупный текст — тоже не наползают")
	g.access.big = false
	# старые (гаснущие) надписи не отодвигают новые
	g.popups.clear()
	g._popup("старая", Vector2(px, mid), g.TEXT, 38)
	g.popups[0].life = 0.3
	g._popup("новая", Vector2(px, mid), g.TEXT, 38)
	check(is_equal_approx(g.popups[1].p.y, mid), "гаснущая надпись не сдвигает новую")
	# у верхнего края — не за экран
	g.popups.clear()
	g._popup("а", Vector2(px, 30), g.TEXT, 38)
	g._popup("б", Vector2(px, 30), g.TEXT, 38)
	check(g.popups[1].p.y > 30 and g.popups[1].p.y < g.H, "у верхнего края вторая надпись — ниже, на экране")
	g.popups.clear()
	g.ob3 = {}
	g.ob4 = {}


# ---------- 3. Тексты магазина и версия ----------

func _txt(p: String) -> String:
	return FileAccess.get_file_as_string("res://store/listing/" + p)


func _test_store_texts() -> void:
	check(I18n.STR["en"]["trophy_shelf"] == "Shelf of Fame" and I18n.STR["ru"]["trophy_shelf"] == "Полка славы",
		"в игре: «Shelf of Fame» / «Полка славы»")
	for d in ["final_prod", "final_0_27"]:
		var en := _txt(d + "/en_full.txt")
		var ru := _txt(d + "/ru_full.txt")
		check(en.contains("• Shelf of Fame: ") and not en.contains("Hall of Fame"), d + ": EN — «Shelf of Fame», как в игре")
		check(ru.contains("• Полка славы: ") and not ru.contains("Зал славы"), d + ": RU — «Полка славы», как в игре")
		check(en.length() <= 4000 and ru.length() <= 4000, d + ": полное описание ≤ 4000 знаков")
		check(_txt(d + "/en_short.txt").length() <= 80 and _txt(d + "/ru_short.txt").length() <= 80, d + ": краткое ≤ 80")
		check(_txt(d + "/en_title.txt").length() <= 30 and _txt(d + "/ru_title.txt").length() <= 30, d + ": название ≤ 30")
	for l in ["en", "ru"]:
		var n := _txt("final_0_27/%s_notes.txt" % l)
		check(n.length() > 0 and n.length() <= 500 and n == _txt("final_0_26/%s_notes.txt" % l),
			"заметки 0.27 (%s) — как 0.26, ≤ 500 знаков" % l)
	check(str(ProjectSettings.get_setting("application/config/version")) == "0.27", "версия 0.27")
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(presets.count("version/code=27") == 2 and presets.count("version/name=\"0.27\"") == 2, "оба пресета: 27 / 0.27")
