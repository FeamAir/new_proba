extends RefCounted
## Cascado 0.23: «Уровень дня» и «Задания дня» (docs/daily_0_23.md). Без сети и сервера — по дате телефона.
## Экраны — scripts/daily_ui.gd, находки — scripts/finds.gd, альбом — scripts/album_ui.gd.
##
## День — номер суток с 1970 года по местной дате телефона (day_of). Защита от перевода часов назад:
## «день игры» (seen) только растёт; часы ушли назад на день-два — игра считает, что сегодня всё ещё
## последний виденный день (награды этого дня уже выданы — второй раз не дадутся); ушли назад больше чем на
## BIG_BACK дней (часы были неверные и их поправили) — игра верит часам. Каждая награда помечается в paid
## (день -> биты), поэтому за один и тот же день она не выдаётся дважды. Игрока не наказываем: прогресс
## и находки никогда не отнимаются.
##
## Уровень дня: одна раскладка на день (зерно — день, make_level), сложность — по последнему пройденному
## уровню игрока (ref), препятствия и цели — только те, что игрок уже встречал (met). Награда за первую победу
## дня — LEVEL_SHARDS осколков и находка; переигрывать можно сколько угодно (без награды).
## Генератор проверен роботом: tools/daily_bot.gd (≥75% побед «среднего человека» на 60 датах).
##
## Задания дня: 3 из пула TASKS (по зерну дня, только доступные игроку), прогресс — в обычной игре
## (уровни, уровень дня, «Бесконечные глубины»), награда — осколки, за все три — BONUS_SHARDS и находка.

const Levels := preload("res://scripts/levels.gd")
const LevelsCh2 := preload("res://scripts/levels_ch2.gd")
const Endless := preload("res://scripts/endless.gd")
const I18n := preload("res://scripts/i18n.gd")
const Obstacles := preload("res://scripts/obstacles.gd")

const MODE := "daily"
const UNLOCK := 5           # кнопка «День» на главном экране — с 5-го уровня (пройдены первые 4)
const BIG_BACK := 3         # часы назад больше чем на столько дней — верим часам
const LEVEL_SHARDS := 15
const BONUS_SHARDS := 10
const KEEP_DAYS := 60       # сколько дней помнить выданные награды
## Биты paid[день]
const PAID_LEVEL := 1
const PAID_TASK := [2, 4, 8]
const PAID_BONUS := 16

## Пул заданий: need — сколько нужно на ступенях игрока (до 30 уровня / до 100 / дальше), shards — награда,
## req — что игрок должен был встретить (met) или "endless" — открыты «Бесконечные глубины».
const TASKS := {
	"lines": {"need": [10, 14, 18], "shards": 5},
	"crystals": {"need": [12, 16, 20], "shards": 5},
	"x3": {"need": [1, 2, 2], "shards": 7},
	"wins": {"need": [2, 3, 3], "shards": 6},
	"stars3": {"need": [1, 1, 1], "shards": 6},
	"skill": {"need": [1, 2, 2], "shards": 6},
	"daily": {"need": [1, 1, 1], "shards": 5},
	"bombs": {"need": [2, 3, 4], "shards": 6, "req": "bomb"},
	"ff": {"need": [4, 5, 6], "shards": 6, "req": "ff"},
	"ice": {"need": [5, 6, 8], "shards": 6, "req": "ice"},
	"chain": {"need": [4, 5, 6], "shards": 6, "req": "chain"},
	"vine": {"need": [3, 4, 5], "shards": 6, "req": "vine"},
	"deep": {"need": [40, 50, 75], "shards": 7, "req": "endless"},
}
## Задания про препятствия — не больше одного в день
const OBST_TASKS := ["bombs", "ff", "ice", "chain", "vine"]
const TASK_COL := {"lines": Color("#FFB547"), "crystals": Color("#9FF6FF"), "x3": Color("#FF7AC8"), "wins": Color("#3DDC97"),
	"stars3": Color("#FFD36B"), "skill": Color("#B46CFF"), "daily": Color("#FFB547"), "bombs": Color("#FF7A2F"),
	"ff": Color("#E8F05A"), "ice": Color("#8FE3FF"), "chain": Color("#C9D2E0"), "vine": Color("#6EE07A"), "deep": Color("#3FD0FF")}

var seen := 0               # последний виденный день (только растёт, см. sync)
var day := 0                # день текущих заданий и уровня дня
var ref := 0                # уровень игрока, по которому строится уровень дня (на весь день)
var tasks: Array = []       # [{"id", "need", "got"}]
var paid := {}              # день -> биты выданных наград
var clock := -1             # для тестов: «сегодня» (номер дня); -1 — часы телефона
var playing_day := 0        # день уровня дня, который сейчас идёт (награда — за него)
var roll := RandomNumberGenerator.new()  # находка за обычную победу (тесты задают зерно)
var just_done: Array = []   # задания, выполненные только что (daily_ui.gd показывает «Задание выполнено!»)
# опрос состояния игры (не сохраняется)
var _skill_used := 0
var _chain_seen := 0
var _deep_seen := 0
var _lv_key := Vector2i(-1, -1)
var _lv := {}


func _init() -> void:
	roll.randomize()


# ---------- Дата ----------

## Номер дня по словарю даты {"year", "month", "day"}.
static func day_of(d: Dictionary) -> int:
	var u := Time.get_unix_time_from_datetime_dict({"year": int(d.year), "month": int(d.month), "day": int(d.day), "hour": 0, "minute": 0, "second": 0})
	return int(floor(float(u) / 86400.0))


## Сегодня по местной дате телефона.
static func clock_today() -> int:
	return day_of(Time.get_date_dict_from_system())


static func date_of(n: int) -> Dictionary:
	return Time.get_date_dict_from_unix_time(n * 86400)


## «3 декабря» / "December 3"
static func date_text(n: int) -> String:
	var d := date_of(n)
	var m := I18n.t("month_%d" % int(d.month))
	return ("%s %d" % [m, int(d.day)]) if I18n.lang == "en" else ("%d %s" % [int(d.day), m])


## «3 дек» / "Dec 3" (панель уровня дня)
static func date_short(n: int) -> String:
	var d := date_of(n)
	var m := I18n.t("mon_%d" % int(d.month))
	return ("%s %d" % [m, int(d.day)]) if I18n.lang == "en" else ("%d %s" % [int(d.day), m])


## Секунд до следующего дня по часам телефона.
static func secs_to_midnight() -> int:
	var t := Time.get_time_dict_from_system()
	return maxi(0, 86400 - (int(t.hour) * 3600 + int(t.minute) * 60 + int(t.second)))


func today() -> int:
	return clock if clock >= 0 else clock_today()


## Сверить день с часами. Новый день — новые задания и уровень дня. true — день сменился (надо сохранить).
func sync(g) -> bool:
	var t := today()
	if seen <= 0 or t >= seen:
		seen = t
	elif seen - t > BIG_BACK:
		seen = t  # часы поправили — верим им (выданные награды помнит paid)
	if seen == day and not tasks.is_empty():
		return false
	day = seen
	ref = ref_for(int(g.max_level))
	tasks = make_tasks(day, int(g.max_level))
	just_done = []
	for k in paid.keys():
		if int(k) < day - KEEP_DAYS or int(k) > day + KEEP_DAYS:
			paid.erase(k)
	return true


static func unlocked(g) -> bool:
	return int(g.max_level) >= UNLOCK


## Уровень, по которому строится уровень дня: последний пройденный (не меньше 3, не больше готовых уровней).
static func ref_for(max_level: int) -> int:
	return clampi(max_level - 1, 3, Levels.count())


func is_paid(d: int, bit: int) -> bool:
	return (int(paid.get(d, 0)) & bit) != 0


func _mark(d: int, bit: int) -> void:
	paid[d] = int(paid.get(d, 0)) | bit


# ---------- Что игрок уже встречал ----------

## Что встречалось в уровнях 1..upto: pet, chest (цели), bomb, chain, ice, vine, ff, ffgoal.
static func met(upto: int) -> Dictionary:
	var m := {}
	for k in range(1, mini(upto, Levels.count()) + 1):
		var p: Dictionary = Levels.LEVELS[k - 1] if k <= Levels.LEVELS.size() else LevelsCh2.LEVELS[k - Levels.LEVELS.size() - 1]
		var gl := str(p.get("goal", ""))
		if gl == "pet":
			m.pet = true
		elif gl == "chest":
			m.chest = true
		elif gl == "fireflies":
			m.ffgoal = true
		if int(p.get("bomb", 0)) > 0:
			m.bomb = true
		if int(p.get("chain", 0)) + int(p.get("chain_s", 0)) > 0:
			m.chain = true
		if int(p.get("ice", 0)) + int(p.get("ice_gem", 0)) > 0:
			m.ice = true
		if int(p.get("vine", 0)) > 0:
			m.vine = true
		if int(p.get("ff", 0)) > 0:
			m.ff = true
	return m


# ---------- Уровень дня ----------

## Строка уровня дня (формат scripts/levels.gd + препятствия obstacles.gd) — для дня d и уровня игрока r.
## Всегда одна и та же для одних d и r. Поле theme — главная тема дня (для названия), tip — не нужен.
static func make_level(d: int, r: int) -> Dictionary:
	var m := met(r)
	var rng := RandomNumberGenerator.new()
	rng.seed = d * 104729 + 9173
	var k := clampf(float(r - 1) / 199.0, 0.0, 1.0)  # 0 — начало игры, 1 — конец главы 2
	var p := {}
	p.rows = 3 if rng.randf() < 0.6 - 0.35 * k else 4
	p.h2 = snappedf(0.55 + 0.3 * k, 0.01)
	p.c = clampi(4 + roundi(3.0 * k) + rng.randi_range(0, 1), 3, 8)
	p.deep = clampi(1 + roundi(2.0 * k), 1, 3)
	p.hang = 1
	p.h3 = snappedf(1.0 + 0.6 * k, 0.01)
	p.seed = 1000003 + posmod(d * 7919 + 13, 2500000)
	# цель: кристаллы чаще; кротёнок, тайник, светлячки — если встречались
	var goals: Array = ["crystals", "crystals", "crystals"]
	if m.has("pet"):
		goals.append("pet")
	if m.has("chest"):
		goals.append("chest")
	if m.has("ffgoal"):
		goals.append("fireflies")
	var goal: String = goals[rng.randi_range(0, goals.size() - 1)]
	if goal != "crystals":
		p.goal = goal
	# препятствия: одно (на высоких уровнях иногда два) из встреченных
	var obst: Array = []
	for o in ["chain", "ice", "vine", "ff"]:
		if m.has(o):
			obst.append(o)
	_shuffle(obst, rng)
	var n_ob := 0
	if not obst.is_empty():
		n_ob = 2 if (obst.size() >= 2 and k > 0.75 and rng.randf() < 0.4) else 1
	if goal == "fireflies" and not obst.slice(0, n_ob).has("ff"):
		obst.erase("ff")
		obst.push_front("ff")
		n_ob = maxi(n_ob, 1)
	var chosen: Array = obst.slice(0, n_ob)
	for o in chosen:
		match o:
			"chain":
				p.chain = 1 + rng.randi_range(0, 1) if goal == "crystals" else 0
				p.chain_s = 1 + rng.randi_range(0, 1)
			"ice":
				p.ice = 2
				p.ice_gem = 1 if goal == "crystals" else 0
			"vine":
				p.vine = 1 + (1 if k > 0.85 and rng.randf() < 0.5 else 0)
				p.vine_every = 4
			"ff":
				p.ff = 3 if goal == "fireflies" else 2
				p.ff_every = 4
				if goal == "fireflies":
					p.ff_need = 3
	if m.has("bomb") and rng.randf() < 0.45:
		p.bomb = 1
	if goal == "pet":
		p.moves = 55
	elif goal == "fireflies":
		p.c = mini(int(p.c), 3)
	p.par = 8 + roundi(6.0 * k)
	p.base = Levels.base_speed(r)
	p.ramp = Levels.ramp_sec(r) + 2.0
	p.speed = p.base
	p.theme = str(chosen[0]) if not chosen.is_empty() else (goal if goal != "crystals" else ("bomb" if p.has("bomb") else "crystals"))
	return p


static func _shuffle(a: Array, r: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## Строка уровня дня на сегодня (после sync). Запоминается: окно «Сегодня» рисует её каждый кадр.
func level_today() -> Dictionary:
	return level_of(day)


## Строка уровня дня d для уровня игрока ref (с запоминанием последней).
func level_of(d: int) -> Dictionary:
	if _lv_key != Vector2i(d, ref):
		_lv_key = Vector2i(d, ref)
		_lv = make_level(d, ref)
	return _lv.duplicate()


## Начать уровень дня в игре g.
func start(g) -> void:
	sync(g)
	playing_day = day
	g.start_level(ref, level_today())


func level_paid() -> bool:
	return is_paid(day, PAID_LEVEL)


## Победа в уровне дня (game.gd _win при mode == MODE): награда за первую победу дня, задания, окно победы.
func win(g) -> void:
	g.has_piece = false
	g.last_stars = 0
	g.boost_offer = []  # тайник-цель в уровне дня не даёт бустер на следующий уровень
	var rw := {"total": 0, "daily": 0, "first": false}
	var d := playing_day if playing_day > 0 else day
	if not is_paid(d, PAID_LEVEL):
		_mark(d, PAID_LEVEL)
		rw.first = true
		rw.daily = LEVEL_SHARDS
		g.meta.shards += LEVEL_SHARDS
		var f: Dictionary = g.finds.add(g.finds.pick(roll))
		rw.find = f
		rw.total = LEVEL_SHARDS + int(f.shards)
	g.last_reward = rw
	on_event(g, "daily", 1)
	on_event(g, "wins", 1)
	g._save()
	g._set_state(g.State.WIN)
	g.state_time = -g.RESULT_BEAT
	g.play_hero.on_win()
	g.hero_says("win")
	if g.screens:
		g.screens.poke_hero()
	g.play("levelup")
	for i in 60:
		var c: Color = g.GEMS[i % g.GEMS.size()]
		g.particles.append({"p": Vector2(randf() * g.W, g.H * 0.35), "v": Vector2(randf_range(-200, 200), randf_range(-500, -100)),
			"col": c, "life": randf_range(1.0, 1.8), "max": 1.8, "rot": randf() * TAU, "s": randf_range(5, 10)})


## Обычная победа на уровне (game.gd _win): задания и редкая находка.
func on_level_win(g) -> void:
	on_event(g, "wins", 1)
	if int(g.last_stars) >= 3:
		on_event(g, "stars3", 1)
	if unlocked(g) and roll.randf() < g.finds.WIN_CHANCE:
		g.finds.grant_random(roll)


# ---------- Задания ----------

static func tier_of(max_level: int) -> int:
	return 0 if max_level <= 30 else (1 if max_level <= 100 else 2)


## Можно ли давать задание id игроку с уровнем max_level.
static func task_ok(id: String, max_level: int, m: Dictionary) -> bool:
	var req := str(TASKS[id].get("req", ""))
	if req == "":
		return true
	if req == "endless":
		return max_level >= Endless.UNLOCK
	return m.has(req)


## Три задания дня d (по зерну дня, только доступные; про препятствия — не больше одного).
static func make_tasks(d: int, max_level: int) -> Array:
	var m := met(max_level - 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = d * 7907 + 271
	var pool: Array = []
	for id in TASKS:
		if task_ok(id, max_level, m):
			pool.append(id)
	pool.sort()
	_shuffle(pool, rng)
	# задание про препятствие — вперёд, если есть: день про новинки интереснее
	for id in pool.duplicate():
		if OBST_TASKS.has(id) and rng.randf() < 0.6:
			pool.erase(id)
			pool.push_front(id)
			break
	var out: Array = []
	var obst := false
	var tr := tier_of(max_level)
	for id in pool:
		if out.size() >= 3:
			break
		if OBST_TASKS.has(id):
			if obst:
				continue
			obst = true
		out.append({"id": id, "need": int(TASKS[id].need[tr]), "got": 0})
	return out


static func task_shards(id: String) -> int:
	return int(TASKS.get(id, {}).get("shards", 5))


## Текст задания: «Сделай каскад ×3: 2 раза» и т.п.
static func task_text(t: Dictionary) -> String:
	var n := int(t.need)
	var key := "task_" + str(t.id)
	if I18n.has(key + "_forms"):
		return I18n.t(key) % [n, I18n.forms(key + "_forms", n)]
	if t.id == "deep":
		return I18n.t(key) % n
	return I18n.t(key) % n if I18n.t(key).contains("%d") else I18n.t(key)


func task_done(i: int) -> bool:
	return i >= 0 and i < tasks.size() and int(tasks[i].got) >= int(tasks[i].need)


func task_claimed(i: int) -> bool:
	return is_paid(day, PAID_TASK[clampi(i, 0, 2)])


func can_claim(i: int) -> bool:
	return task_done(i) and not task_claimed(i)


func done_count() -> int:
	var n := 0
	for i in tasks.size():
		if task_done(i):
			n += 1
	return n


func all_claimed() -> bool:
	for i in tasks.size():
		if not task_claimed(i):
			return false
	return not tasks.is_empty()


func bonus_ready() -> bool:
	return all_claimed() and not is_paid(day, PAID_BONUS)


func bonus_paid() -> bool:
	return is_paid(day, PAID_BONUS)


## Есть что забрать или уровень дня ещё не пройден (точка на кнопке «День»).
func has_news() -> bool:
	if not level_paid():
		return true
	for i in tasks.size():
		if can_claim(i):
			return true
	return bonus_ready()


## Забрать награду задания i. Возвращает осколки (0 — нельзя).
func claim(g, i: int) -> int:
	if not can_claim(i):
		return 0
	_mark(day, PAID_TASK[i])
	var s := task_shards(str(tasks[i].id))
	g.meta.shards += s
	g._save()
	return s


## Бонус за все три задания: осколки и находка. Возвращает итог находки ({} — нельзя).
func claim_bonus(g) -> Dictionary:
	if not bonus_ready():
		return {}
	_mark(day, PAID_BONUS)
	g.meta.shards += BONUS_SHARDS
	var f: Dictionary = g.finds.add(g.finds.pick(roll))
	f.bonus = BONUS_SHARDS
	g._save()
	return f


## Событие игры: kind — id задания, n — сколько прибавить.
func on_event(_g, kind: String, n: int) -> void:
	if n <= 0:
		return
	for t in tasks:
		if t.id == kind and int(t.got) < int(t.need):
			t.got = mini(int(t.need), int(t.got) + n)
			if int(t.got) >= int(t.need):
				just_done.append(kind)


## Событие «рекорд»: значение value (глубина забега) — прогресс = лучшее за день.
func on_max(kind: String, value: int) -> void:
	for t in tasks:
		if t.id == kind and int(t.got) < int(t.need) and value > int(t.got):
			t.got = mini(int(t.need), value)
			if int(t.got) >= int(t.need):
				just_done.append(kind)


## Очистка рядов (game.gd _check_lines): ряды, кристаллы, каскад ×3, бомбы, светлячки, лёд, цепи, лоза.
## gone — клетки, что исчезают (до очистки поля), ob — итог Obstacles.process.
func on_clear(g, rows: int, freed: int, ob: Dictionary, gone: Array) -> void:
	on_event(g, "lines", rows)
	on_event(g, "crystals", freed)
	var ch := int(g.chain)
	if ch < _chain_seen:
		_chain_seen = 0
	if ch >= 3 and _chain_seen < 3:
		on_event(g, "x3", 1)
	_chain_seen = ch
	on_event(g, "bombs", g.blast_bombs.size())
	on_event(g, "ff", int(ob.get("ff", 0)))
	on_event(g, "chain", int(ob.get("broken", 0)))
	var ice := int(ob.get("cracked", 0))
	var vines := 0
	var keep: Dictionary = ob.get("keep", {})
	for i in gone:
		if keep.has(i):
			continue
		var v: int = g.board[i]
		if v == Obstacles.ICE_CRACK or v == Obstacles.ICE_GEM_CRACK:
			ice += 1
		elif v == Obstacles.VINE:
			vines += 1
	on_event(g, "ice", ice)
	on_event(g, "vine", vines)


## Каждый кадр (game.gd _process): приём героя, глубина забега.
func poll(g) -> void:
	var used := int(g.skill.used)
	if used > _skill_used:
		on_event(g, "skill", used - _skill_used)
	_skill_used = used
	if str(g.mode) == Endless.MODE and not g.deep.is_empty():
		var m := Endless.depth(g.deep)
		if m > _deep_seen:
			on_max("deep", m)
		_deep_seen = m
	else:
		_deep_seen = 0


# ---------- Сохранение: раздел [daily] ----------

func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("daily", "seen", seen)
	cfg.set_value("daily", "day", day)
	cfg.set_value("daily", "ref", ref)
	cfg.set_value("daily", "tasks", tasks.duplicate(true))
	cfg.set_value("daily", "paid", paid.duplicate())


func load_from(cfg: ConfigFile) -> void:
	seen = _int(cfg.get_value("daily", "seen", 0), 0, 10000000)
	day = _int(cfg.get_value("daily", "day", 0), 0, 10000000)
	ref = _int(cfg.get_value("daily", "ref", 0), 0, 100000)
	tasks = []
	var ts = cfg.get_value("daily", "tasks", [])
	if ts is Array and ts.size() <= 3:
		for t in ts:
			if t is Dictionary and t.get("id") is String and TASKS.has(t.id):
				var need := _int(t.get("need", 1), 1, 1000)
				tasks.append({"id": t.id, "need": need, "got": _int(t.get("got", 0), 0, need)})
	paid = {}
	var pd = cfg.get_value("daily", "paid", {})
	if pd is Dictionary:
		for k in pd:
			if (k is int or k is float) and (pd[k] is int or pd[k] is float):
				paid[int(k)] = int(pd[k]) & 31
	if tasks.size() != 3 or ref <= 0:
		tasks = []  # повреждено — задания дня соберутся заново при sync (выданное помнит paid)


static func _int(v, lo: int, hi: int) -> int:
	return clampi(int(v), lo, hi) if (v is int or v is float) else lo
