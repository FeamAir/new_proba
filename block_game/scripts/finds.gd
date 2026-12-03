extends RefCounted
## Cascado 0.23: «Коллекция находок» (docs/daily_0_23.md) — 30 милых пещерных находок в 5 наборах по 6.
## Рисунки — scripts/finds_draw.gd (процедурно, без картинок), альбом — scripts/album_ui.gd.
##
## Откуда находки: уровень дня (scripts/daily.gd), бонус за все три задания дня, редко — обычная победа
## (WIN_CHANCE), позже — карточки-награды части B (публичный API ниже).
## Повтор (такая уже есть) превращается в DUP_SHARDS осколков. Собран набор — SET_SHARDS осколков (один раз).
## Новые находки чаще: с вероятностью PREFER_NEW выпадает та, которой ещё нет (по весам редкости).
##
## API для других частей игры (g — узел игры scripts/game.gd, finds = g.finds):
##   g.finds.grant_random(rng) -> Dictionary   случайная находка (rng — RandomNumberGenerator или null),
##   g.finds.grant(id) -> Dictionary            конкретная находка;
##   оба начисляют осколки (повтор, набор) в g.meta.shards, сохраняют игру и ставят показ «Находка!»
##   (scripts/daily_ui.gd рисует карточку внизу экрана). Итог: {"id", "new": bool, "dup_shards": int,
##   "set": id набора, "set_done": bool — этой находкой набор собран, "set_shards": int, "shards": всего осколков}.
## Сохранение — раздел [finds] save.cfg: have {id: сколько раз найдена}, sets_done [id набора], fresh [id] —
## ещё не видели в альбоме (значок «новое»). В старом сохранении раздела нет — коллекция пустая.

const SETS := ["fossils", "shells", "crystals", "coins", "bugs"]
## Находки по наборам (по 6), порядок — как в альбоме. Последняя в наборе — редкая.
const ITEMS := {
	"fossils": ["ammonite", "trilobite", "fern", "tooth", "stone_fish", "amber_fly"],
	"shells": ["scallop", "snail", "conch", "cowrie", "starfish", "pearl"],
	"crystals": ["quartz", "amethyst", "rose", "geode", "emerald", "moonstone"],
	"coins": ["copper", "holed", "silver_moon", "square", "owl_coin", "sun_gold"],
	"bugs": ["ladybug", "stag", "scarab", "blue_bug", "glowbug", "golden_bug"],
}
## Вес выпадения по месту в наборе (последняя — редкая)
const WEIGHTS := [4, 4, 3, 3, 2, 1]
const SET_COL := {"fossils": Color("#E0B27A"), "shells": Color("#FF9EC7"), "crystals": Color("#B48CFF"),
	"coins": Color("#FFC93C"), "bugs": Color("#6EE07A")}
const DUP_SHARDS := 5
const SET_SHARDS := 40
const PREFER_NEW := 0.75
## Шанс находки за обычную победу на уровне (не уровень дня, не «Бесконечные глубины»)
const WIN_CHANCE := 0.06

var g = null                 # узел игры (для осколков и сохранения); без него — только учёт
var have := {}               # id -> сколько раз найдена
var sets_done: Array = []    # наборы, за которые выдана награда
var fresh: Array = []        # найдены, но ещё не видели в альбоме
var reveals: Array = []      # итоги grant для показа «Находка!» (daily_ui.gd забирает)


static func all_ids() -> Array:
	var out: Array = []
	for s in SETS:
		out.append_array(ITEMS[s])
	return out


static func count_all() -> int:
	return SETS.size() * 6


static func set_of(id: String) -> String:
	for s in SETS:
		if ITEMS[s].has(id):
			return s
	return ""


static func is_find(id: String) -> bool:
	return set_of(id) != ""


static func weight(id: String) -> int:
	var s := set_of(id)
	return WEIGHTS[ITEMS[s].find(id)] if s != "" else 0


static func is_rare(id: String) -> bool:
	return weight(id) <= 1


func owned(id: String) -> bool:
	return int(have.get(id, 0)) > 0


func found_count() -> int:
	var n := 0
	for id in have:
		if int(have[id]) > 0 and is_find(id):
			n += 1
	return n


func set_count(s: String) -> int:
	var n := 0
	for id in ITEMS.get(s, []):
		if owned(id):
			n += 1
	return n


func set_complete(s: String) -> bool:
	return set_count(s) >= 6


## Выбрать находку (без выдачи). rng — RandomNumberGenerator (null — общий randf).
func pick(rng: RandomNumberGenerator = null) -> String:
	var missing: Array = []
	for id in all_ids():
		if not owned(id):
			missing.append(id)
	var r := rng.randf() if rng else randf()
	var pool: Array = missing if (not missing.is_empty() and r < PREFER_NEW) else all_ids()
	var total := 0
	for id in pool:
		total += weight(id)
	var x := (rng.randi_range(0, total - 1) if rng else randi() % total)
	for id in pool:
		x -= weight(id)
		if x < 0:
			return id
	return pool[0]


## Выдать находку id (без сохранения): учёт, осколки за повтор и за собранный набор.
func add(id: String) -> Dictionary:
	var res := {"id": id, "new": false, "dup_shards": 0, "set": set_of(id), "set_done": false, "set_shards": 0, "shards": 0}
	if not is_find(id):
		return res
	res.new = not owned(id)
	have[id] = int(have.get(id, 0)) + 1
	if res.new:
		if not fresh.has(id):
			fresh.append(id)
		var s: String = res.set
		if set_complete(s) and not sets_done.has(s):
			sets_done.append(s)
			res.set_done = true
			res.set_shards = SET_SHARDS
	else:
		res.dup_shards = DUP_SHARDS
	res.shards = int(res.dup_shards) + int(res.set_shards)
	if g != null and res.shards > 0:
		g.meta.shards += int(res.shards)
	return res


## Публичный API: выдать находку id, показать «Находка!», сохранить игру.
func grant(id: String, show := true) -> Dictionary:
	var res := add(id)
	if show and is_find(id):
		reveals.append(res)
	if g != null and g.has_method("_save"):
		g._save()
	return res


## Публичный API: случайная находка (новые чаще), показать «Находка!», сохранить игру.
func grant_random(rng: RandomNumberGenerator = null, show := true) -> Dictionary:
	return grant(pick(rng), show)


## Альбом открыт: значки «новое» гаснут.
func mark_seen() -> void:
	fresh.clear()


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("finds", "have", have.duplicate())
	cfg.set_value("finds", "sets_done", sets_done.duplicate())
	cfg.set_value("finds", "fresh", fresh.duplicate())


func load_from(cfg: ConfigFile) -> void:
	have = {}
	sets_done = []
	fresh = []
	reveals = []
	var h = cfg.get_value("finds", "have", {})
	if h is Dictionary:
		for k in h:
			if k is String and is_find(k) and (h[k] is int or h[k] is float) and int(h[k]) > 0:
				have[k] = mini(int(h[k]), 9999)
	var sd = cfg.get_value("finds", "sets_done", [])
	if sd is Array:
		for s in sd:
			if s is String and SETS.has(s) and set_complete(s) and not sets_done.has(s):
				sets_done.append(s)
	var fr = cfg.get_value("finds", "fresh", [])
	if fr is Array:
		for id in fr:
			if id is String and owned(id) and not fresh.has(id):
				fresh.append(id)
