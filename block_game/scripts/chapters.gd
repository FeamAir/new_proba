extends RefCounted
## Cascado 0.22: прогрессия «залы → главы → короны» (docs/plan_0_21_hook.md, одобрено 02.12.2026).
##   * Зал = 10 уровней. Пройден зал — САМОЦВЕТ зала (вместо кубка).
##   * Глава = 10 залов = 100 уровней. На полке славы у каждой главы — большая КОРОНА с 10 гнёздами;
##     самоцветы пройденных залов вставляются в неё, корона собрана — все 10 гнёзд заполнены.
##   * Глава 1 — уровни 1–100 («Кристальная пещера»), глава 2 — 101–200 и т. д. Уровни — сквозная
##     нумерация scripts/levels.gd: Levels.count() — сколько уровней готово (Глава 2, 101–200, —
##     в scripts/levels_ch2.gd); глава с уровнями становится доступной сама.
##   * Главы без уровней показываются «скоро». Уровни ПОСЛЕ последнего готового больше не повторяют
##     уровни 95–100 по кругу: игрок «ждёт» на конце готовых уровней (max_level = last_level() + 1),
##     кнопка «Играть» открывает экран «Новая глава скоро! А пока — Бесконечные глубины»
##     (scripts/chapter_ui.gd; кнопка вызывает game.open_endless() → start_endless()).
##   * Полка славы — до SHELF_MAX корон (последние начатые главы), все главы — в «Зале славы» (альбом).
## Номер самоцвета = сквозной номер зала (1 — зал 1 главы 1, 11 — зал 1 главы 2, ...).
## Миграция старых сохранений (до 0.22) — migrate() ниже.

const Levels := preload("res://scripts/levels.gd")
const I18n := preload("res://scripts/i18n.gd")

const HALL_SIZE := 10
const HALLS_PER_CHAPTER := 10
const CHAPTER_SIZE := HALL_SIZE * HALLS_PER_CHAPTER
## Корон на полке; дальше — «Зал славы» (альбом всех глав)
const SHELF_MAX := 10
## Версия прогрессии в сохранении ([progress] chapters); нет ключа — сохранение до 0.22 (нужна миграция)
const SAVE_VERSION := 1

## Подарок ветерану (прошёл больше 100 уровней до 0.22: уровни 101+ были повторами 95–100).
## За каждый повтор — VETERAN_PER_LEVEL осколков, не больше VETERAN_CAP.
## Почему так: повтор уже приносил 3 осколка (Meta.WIN_REPEAT), подарок — «спасибо» сверху, а не замена.
## Весь гардероб и украшения стоят ~13 650 осколков (228 вещей, в среднем ~60), набор героя с ковкой —
## ~580; 2000 — это почти все новые наборы одной главы на всех четырёх героев (≈ 4 × 580 = 2320),
## но не весь магазин: игроку с 1336 уровнями (1236 повторов × 2 = 2472) достаётся потолок 2000,
## игроку со 150 уровнями — 100.
const VETERAN_PER_LEVEL := 2
const VETERAN_CAP := 2000

## Самоцветы главы 1 — цвета залов (Meta.HALLS 1–10)
const GEMS_1 := [Color("#B46CFF"), Color("#3DDC97"), Color("#FF7A3D"), Color("#7FE3FF"), Color("#FF4D6D"),
	Color("#4D7CFF"), Color("#FFB547"), Color("#D8E2FF"), Color("#C6F04A"), Color("#FF8AD8")]
## Самоцветы следующих глав: свой набор цветов на главу (по кругу; глава 2 — «морские» тона;
## 0.25: глава 3 «Огненные недра» — огненные тона залов: уголь, жар, пар, гейзер, пепел, лава, обсидиан, искры,
## котёл, сердце вулкана — соседние залы заметно отличаются;
## 0.26: глава 4 «Звёздный свод» — ночное небо: лунный свет, прилив, звездопад, метеорит, сумерки, комета,
## латунь обсерватории, Млечный Путь, туманность, звёздный престол)
const GEMS_MORE := [
	[Color("#2EC4B6"), Color("#7AE7C7"), Color("#3A86FF"), Color("#9BF6FF"), Color("#00B4D8"),
		Color("#B8F2E6"), Color("#5E60CE"), Color("#48BFE3"), Color("#80FFDB"), Color("#C77DFF")],
	[Color("#FF7A2F"), Color("#E0483A"), Color("#8FDDF0"), Color("#3FC1C9"), Color("#A58FC4"),
		Color("#FFB020"), Color("#6C6FB8"), Color("#FFE15A"), Color("#FF4F86"), Color("#FF3D1F")],
	[Color("#E8DFA0"), Color("#33C7D9"), Color("#FFC93C"), Color("#FF6B3D"), Color("#B48CFF"),
		Color("#5EE6FF"), Color("#C9A24A"), Color("#E6EEFF"), Color("#FF5FD2"), Color("#4D6BFF")],
]
## Металл короны главы (по кругу): золото, серебро-лёд, розовое золото, бронза, платина
const CROWN_METALS := [Color("#FFC94A"), Color("#CFE3FF"), Color("#F2A07B"), Color("#D9A066"), Color("#E6E6F0")]

## Для тестов и инструментов: сколько уровней «готово» (-1 — по Levels.count())
static var content_override := -1


# ---------- Главы и залы ----------

## Сколько уровней с готовой раскладкой (сквозная нумерация 1..N)
static func content_levels() -> int:
	return content_override if content_override >= 0 else Levels.count()  # 0.22: Глава 1 (LEVELS) + Глава 2 (levels_ch2.gd); 0.25: + Глава 3 (levels_ch3.gd); 0.26: + Глава 4 (levels_ch4.gd)


## Последний уровень, в который можно играть
static func last_level() -> int:
	return content_levels()


## Сколько глав с уровнями (хотя бы с одним)
static func count() -> int:
	return int(ceil(content_levels() / float(CHAPTER_SIZE)))


## Глава уровня (1, 2, ...)
static func chapter_of(level: int) -> int:
	return maxi(0, level - 1) / CHAPTER_SIZE + 1


static func first_level(ch: int) -> int:
	return (maxi(1, ch) - 1) * CHAPTER_SIZE + 1


static func last_level_of(ch: int) -> int:
	return maxi(1, ch) * CHAPTER_SIZE


## Есть ли в главе уровни (нет — «скоро»)
static func is_available(ch: int) -> bool:
	return ch >= 1 and first_level(ch) <= content_levels()


## В уровень n можно играть (есть раскладка)
static func playable(n: int) -> bool:
	return n >= 1 and n <= content_levels()


## Игрок прошёл все готовые уровни и ждёт новую главу (max_level — первый не пройденный)
static func is_content_end(max_level: int) -> bool:
	return max_level > content_levels()


## Сквозной номер зала уровня (1 — зал 1 главы 1, 11 — зал 1 главы 2)
static func hall_of(level: int) -> int:
	return maxi(0, level - 1) / HALL_SIZE + 1


## Номер зала внутри главы (1..10) по сквозному номеру
static func hall_in_chapter(gh: int) -> int:
	return (maxi(1, gh) - 1) % HALLS_PER_CHAPTER + 1


## Глава зала (самоцвета) по сквозному номеру
static func chapter_of_hall(gh: int) -> int:
	return (maxi(1, gh) - 1) / HALLS_PER_CHAPTER + 1


## Сквозной номер самоцвета: глава ch, гнездо k (1..10)
static func gem_id(ch: int, k: int) -> int:
	return (maxi(1, ch) - 1) * HALLS_PER_CHAPTER + clampi(k, 1, HALLS_PER_CHAPTER)


# ---------- Самоцветы и короны (выводятся из max_level, как раньше кубки) ----------

## Сколько самоцветов у игрока (пройдено залов; только залы с готовыми уровнями)
static func gems_count(max_level: int) -> int:
	return clampi((max_level - 1) / HALL_SIZE, 0, content_levels() / HALL_SIZE)


## Номера полученных самоцветов по порядку
static func gems(max_level: int) -> Array:
	var out := []
	for n in range(1, gems_count(max_level) + 1):
		out.append(n)
	return out


## Сколько самоцветов вставлено в корону главы ch (0..10)
static func chapter_gems(ch: int, max_level: int) -> int:
	return clampi(gems_count(max_level) - (ch - 1) * HALLS_PER_CHAPTER, 0, HALLS_PER_CHAPTER)


static func crown_done(ch: int, max_level: int) -> bool:
	return chapter_gems(ch, max_level) >= HALLS_PER_CHAPTER


## Сколько корон собрано целиком
static func crowns_done(max_level: int) -> int:
	return gems_count(max_level) / HALLS_PER_CHAPTER


## Сколько глав начато (в короне есть хотя бы один самоцвет)
static func chapters_started(max_level: int) -> int:
	return int(ceil(gems_count(max_level) / float(HALLS_PER_CHAPTER)))


## Первая глава на полке: полка — последние SHELF_MAX начатых глав (раньше — в «Зале славы»)
static func shelf_first(max_level: int) -> int:
	return maxi(1, chapters_started(max_level) + 1 - SHELF_MAX)


## Нужен ли «Зал славы» (корон больше, чем мест на полке)
static func needs_album(max_level: int) -> bool:
	return chapters_started(max_level) > SHELF_MAX


## Самоцвет за победу на уровне level: сквозной номер зала, если это последний уровень зала,
## он пройден впервые (max_before — max_level до победы) и есть в таблице; иначе 0.
static func gem_for_win(level: int, max_before: int) -> int:
	if level < HALL_SIZE or level % HALL_SIZE != 0 or max_before > level or not playable(level):
		return 0
	return level / HALL_SIZE


## Этот самоцвет — последний в короне (корона собрана)
static func completes_crown(gh: int) -> bool:
	return gh > 0 and hall_in_chapter(gh) == HALLS_PER_CHAPTER


# ---------- Цвета и названия ----------

static func gem_color(gh: int) -> Color:
	var ch := chapter_of_hall(gh)
	var k := hall_in_chapter(gh) - 1
	if ch == 1:
		return GEMS_1[k]
	var pal: Array = GEMS_MORE[(ch - 2) % GEMS_MORE.size()]
	var c: Color = pal[k]
	if ch - 2 >= GEMS_MORE.size():
		c.h = fposmod(c.h + 0.13 * ((ch - 2) / GEMS_MORE.size()), 1.0)
	return c


static func crown_metal(ch: int) -> Color:
	return CROWN_METALS[(maxi(1, ch) - 1) % CROWN_METALS.size()]


## Название главы: «Кристальная пещера»; у глав без своего названия — «Глава N»
static func chapter_name(ch: int) -> String:
	if I18n.has("chapter_name_%d" % ch):
		return I18n.t("chapter_name_%d" % ch)
	return I18n.t("chapter_n") % ch


## «Глава 1 · Кристальная пещера» / «Глава 3»
static func chapter_title(ch: int) -> String:
	if I18n.has("chapter_name_%d" % ch):
		return "%s · %s" % [I18n.t("chapter_n") % ch, I18n.t("chapter_name_%d" % ch)]
	return I18n.t("chapter_n") % ch


static func crown_name(ch: int) -> String:
	return I18n.t("crown_name") % ch


## Название зала по сквозному номеру: глава 1 — прежние названия (hall_0..hall_9); дальше — свои
## ключи hall_c<глава>_<зал>, если появятся, иначе «Зал 3 · Глава 2»
static func hall_title(gh: int) -> String:
	var ch := chapter_of_hall(gh)
	var k := hall_in_chapter(gh)
	if ch == 1:
		return I18n.t("hall_%d" % (k - 1))
	if I18n.has("hall_c%d_%d" % [ch, k]):
		return I18n.t("hall_c%d_%d" % [ch, k])
	return I18n.t("hall_generic") % [k, ch]


## Название самоцвета: глава 1 — свои камни (Аметист, Изумруд, ...); дальше — «Самоцвет зала 3»
static func gem_name(gh: int) -> String:
	var ch := chapter_of_hall(gh)
	var k := hall_in_chapter(gh)
	if ch == 1:
		return I18n.t("gem_%d" % k)
	if I18n.has("gem_c%d_%d" % [ch, k]):
		return I18n.t("gem_c%d_%d" % [ch, k])
	return I18n.t("gem_generic") % k


# ---------- Миграция сохранений до 0.22 ----------

## Подарок ветерану за completed пройденных уровней (повторы — всё после 100-го)
static func veteran_gift(completed: int) -> int:
	return clampi(maxi(0, completed - CHAPTER_SIZE) * VETERAN_PER_LEVEL, 0, VETERAN_CAP)


## Перевести прогресс сохранения до 0.22. Вызывается game.gd _load(), если в сохранении нет
## [progress] chapters. meta — данные игрока (меняются: осколки, ветеран, показ самоцветов);
## stars — звёзды уровней (записи 101+ — это повторы старых раскладок: убираются, их сумма
## сохраняется в meta.veteran_stars и по-прежнему считается в общих звёздах).
## Возвращает новый max_level.
##   * прошёл больше 100 уровней: корона главы 1 собрана целиком, игра продолжается с уровня 101
##     (начало главы 2), значок «Ветеран: N уровней», подарок осколками, одно доброе сообщение;
##   * прошёл меньше: пройденные залы — самоцветы в короне главы 1 (полка один раз покажет их появление).
## Кубки (trophy_dates) уже прочитаны meta.load_from() как даты самоцветов 1–10.
static func migrate(meta, max_level: int, stars: Dictionary) -> int:
	var completed := maxi(0, max_level - 1)
	if completed > CHAPTER_SIZE:
		var vs := 0
		for k in stars.keys():
			if int(k) > CHAPTER_SIZE:
				vs += int(stars[k])
				stars.erase(k)
		meta.veteran_levels = completed
		meta.veteran_stars += vs
		var gift := veteran_gift(completed)
		meta.veteran_gift = gift
		meta.shards += gift
		meta.notice_veteran = true
		max_level = CHAPTER_SIZE + 1
		if int(meta.lantern_fail) > CHAPTER_SIZE:
			meta.lantern_fail = 0
	if gems_count(max_level) > 0:
		# кубки стали самоцветами: полка один раз покажет, как они встают в корону
		meta.gem_seen = 0
		meta.gems_converted = true
	return max_level
