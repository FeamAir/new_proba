extends RefCounted
## Cascado 0.23 (часть B): БУСТЕРЫ ПЕРЕД УРОВНЕМ, КАРТОЧКИ-НАГРАДЫ, «ЛАВКА УХА» — правила и данные
## (без рисования). Описание и баланс — docs/boosters_0_23.md.
##
## Запас бустеров хранится в meta (meta.boosters: вид -> сколько). Виды — те же, что у тайника 0.21
## (scripts/chest_boost.gd: bomb, sticks, skill, calm), и новый «hint» — «Совиная подсказка»: на 3 фигуры
## подсвечивает лучшее место для фигуры (scripts/owl_hint.gd).
## Всё покупается ТОЛЬКО за осколки — никаких покупок за деньги и рекламы.
##
## Перед уровнем (scripts/prelevel_ui.gd) игрок включает до SLOTS бустеров из запаса; они списываются
## и срабатывают в начале уровня (level_start). Повтор после поражения («Ещё раз») экран не показывает —
## бустеры заново не тратятся. В «Бесконечных глубинах» бустеров нет (режим со своими законами ярусов).

const I18n := preload("res://scripts/i18n.gd")
const ChestBoost := preload("res://scripts/chest_boost.gd")

const KINDS := ["bomb", "sticks", "skill", "calm", "hint"]
## Цены в осколках. Первая победа даёт ~25–45 осколков (Meta.win_reward), повтор — 3:
## бустер стоит примерно 1 уровень (простые) — 1,5 уровня (бомба).
const PRICES := {"bomb": 45, "sticks": 35, "skill": 40, "calm": 30, "hint": 25}
const COLORS := {"bomb": Color("#FF7A2F"), "sticks": Color("#3FD0FF"), "skill": Color("#B46CFF"), "calm": Color("#3DDC97"), "hint": Color("#FFD36B")}
const MAX_STACK := 30        # больше одного вида не унести
const SLOTS := 3             # бустеров на один уровень — не больше
const UNLOCK := 11           # бустеры, лавка и карточки — с уровня 11 (после первого зала)
const HINT_PIECES := 3       # «Совиная подсказка» — на столько фигур
## «Товар дня»: DEAL_N штук одного вида по цене DEAL_PAY штук (раз в день)
const DEAL_N := 2
const DEAL_PAY := 1
## Подарок «Лавка Уха открылась!» — по одному каждого вида (и старым игрокам, и новым после 10-го уровня)
const PACK := {"bomb": 1, "sticks": 1, "skill": 1, "calm": 1, "hint": 1}


static func valid(kind) -> bool:
	return kind is String and KINDS.has(kind)


static func count(meta, kind: String) -> int:
	return int(meta.boosters.get(kind, 0))


static func total(meta) -> int:
	var n := 0
	for k in KINDS:
		n += count(meta, k)
	return n


## Добавить n штук (не больше MAX_STACK). Возвращает, сколько добавлено.
static func add(meta, kind: String, n := 1) -> int:
	if not valid(kind) or n <= 0:
		return 0
	var had := count(meta, kind)
	var now := mini(MAX_STACK, had + n)
	meta.boosters[kind] = now
	return now - had


## Списать одну штуку. false — нет в запасе.
static func use(meta, kind: String) -> bool:
	var had := count(meta, kind)
	if had <= 0:
		return false
	meta.boosters[kind] = had - 1
	return true


static func unlocked(max_level: int) -> bool:
	return max_level >= UNLOCK


static func name_of(kind: String) -> String:
	return I18n.t("bst_" + kind)


static func desc_of(kind: String) -> String:
	return I18n.t("bst_" + kind + "_d")


# ---------- Лавка ----------

## Купить один бустер за осколки: "ok", "poor" (не хватает), "full" (больше не унести), "?" — нет такого.
static func buy(meta, kind: String) -> String:
	if not valid(kind):
		return "?"
	if count(meta, kind) >= MAX_STACK:
		return "full"
	var p: int = PRICES[kind]
	if meta.shards < p:
		return "poor"
	meta.shards -= p
	add(meta, kind, 1)
	return "ok"


## Сегодняшняя дата "ГГГГ-ММ-ДД" (по часам телефона).
static func today() -> String:
	return Time.get_date_string_from_system()


## Товар дня — вид бустера по дате (у всех в этот день один и тот же; два дня подряд — разные).
static func deal_kind(date: String) -> String:
	var d := Time.get_unix_time_from_datetime_string(date + "T00:00:00") if date.length() == 10 else 0
	var day := int(d / 86400) if d > 0 else absi(date.hash())
	return KINDS[posmod(day * 3 + 1, KINDS.size())]


static func deal_price(kind: String) -> int:
	return int(PRICES.get(kind, 0)) * DEAL_PAY


## Цена без скидки (для зачёркнутой цены)
static func deal_full(kind: String) -> int:
	return int(PRICES.get(kind, 0)) * DEAL_N


static func deal_sold(meta, date: String) -> bool:
	return meta.shop_day == date


## Купить товар дня: "ok", "poor", "sold" (уже куплен сегодня), "full".
static func buy_deal(meta, date: String) -> String:
	if deal_sold(meta, date):
		return "sold"
	var k := deal_kind(date)
	if count(meta, k) + DEAL_N > MAX_STACK:
		return "full"
	var p := deal_price(k)
	if meta.shards < p:
		return "poor"
	meta.shards -= p
	add(meta, k, DEAL_N)
	meta.shop_day = date
	return "ok"


# ---------- Подарок «Лавка Уха открылась!» ----------

## Один раз: игрок дошёл до UNLOCK (или уже дальше — старое сохранение) — по одному бустеру каждого вида
## и сообщение (meta.notice_boost). true — подарок выдан сейчас (нужно сохранить).
static func check_pack(meta, max_level: int) -> bool:
	if meta.boost_pack or not unlocked(max_level):
		return false
	meta.boost_pack = true
	for k in PACK:
		add(meta, k, int(PACK[k]))
	meta.notice_boost = true
	return true


# ---------- Начало уровня ----------

## Сбросить подсказку и применить выбранные перед уровнем бустеры (kinds уже списаны из запаса).
## Зовёт game.gd start_level после бустера из тайника-цели.
static func level_start(g, kinds: Array) -> void:
	g.boost_hint = 0
	g.hint_key = -1
	g.hint_cells = []
	var i := 0
	for k in kinds:
		var at: Vector2 = g.board_pos + Vector2(g.COLS * g.CELL / 2.0, (4.5 + 1.6 * i) * g.CELL)
		apply(g, k, at)
		i += 1


## Применить бустер в игре: виды тайника — как в chest_boost.gd, «hint» — подсказка на HINT_PIECES фигур.
static func apply(g, kind: String, at: Vector2) -> bool:
	if kind != "hint":
		return ChestBoost.apply(g, kind, at)
	g.boost_hint = g.pieces_used + HINT_PIECES
	g.hint_key = -1
	g.boom_fx.boost(at, kind)
	g._popup(I18n.t("bst_hint_on"), at + Vector2(0, -140), COLORS.hint, 40)
	g.play("levelup", 1.5, -3.0)
	return true


# ---------- Сохранение: раздел [boosters] ----------

static func save_to(meta, cfg: ConfigFile) -> void:
	cfg.set_value("boosters", "have", meta.boosters.duplicate())
	cfg.set_value("boosters", "pack", meta.boost_pack)
	cfg.set_value("boosters", "notice", meta.notice_boost)
	cfg.set_value("boosters", "card_wins", meta.card_wins)
	cfg.set_value("boosters", "shop_day", meta.shop_day)
	cfg.set_value("boosters", "keep", meta.boost_keep)
	cfg.set_value("boosters", "last", meta.boost_last.duplicate())


## Старое сохранение (до 0.23) — раздела нет: запас пуст, подарок ещё не выдан (game.gd выдаст его при
## загрузке, если пройдено 10+ уровней). Испорченные значения отбрасываются.
static func load_from(meta, cfg: ConfigFile) -> void:
	meta.boosters = {}
	var h = cfg.get_value("boosters", "have", {})
	if h is Dictionary:
		for k in h:
			var v = h[k]
			if valid(k) and (v is int or v is float) and int(v) > 0:
				meta.boosters[k] = clampi(int(v), 0, MAX_STACK)
	var p = cfg.get_value("boosters", "pack", false)
	meta.boost_pack = p is bool and p
	var n = cfg.get_value("boosters", "notice", false)
	meta.notice_boost = n is bool and n
	var cw = cfg.get_value("boosters", "card_wins", 0)
	meta.card_wins = clampi(int(cw), 0, 99) if (cw is int or cw is float) else 0
	var sd = cfg.get_value("boosters", "shop_day", "")
	meta.shop_day = sd if sd is String and sd.length() <= 10 else ""
	var kp = cfg.get_value("boosters", "keep", false)
	meta.boost_keep = kp is bool and kp
	meta.boost_last = []
	var la = cfg.get_value("boosters", "last", [])
	if la is Array:
		for k in la:
			if valid(k) and not meta.boost_last.has(k) and meta.boost_last.size() < SLOTS:
				meta.boost_last.append(k)
