extends SceneTree
## Cascado 0.23: проверка генератора «Уровня дня» (scripts/daily.gd make_level) роботом tools/level_bot.gd.
## Запуск (из корня репозитория):
##   godot --headless --path block_game -s tools/daily_bot.gd -- --dates=60 --games=10 --refs=10,40,90,130,170,200
## Параметры:
##   --dates=N    сколько дней подряд (с --day0, по умолчанию 20000 — 4 октября 2024)
##   --games=N    партий на день и уровень игрока
##   --refs=a,b   уровни игрока (Daily.ref — последний пройденный уровень), по умолчанию 10,40,90,130,170,200
##   --human=1    «средний человек» (--tuck=1 --err=0.05 --pace=3 со «спешкой»), по умолчанию 1; 0 — «хорошая игра»
##   --csv=путь   итог по дням в CSV
## Печатает долю побед по каждому уровню игрока (среднее по дням и самый трудный день) и общий итог.
## Требование (docs/daily_0_23.md): среднее ≥ 75% побед «среднего человека», и в каждом дне есть победы.
## Прогресс игрока (user://save.cfg) сохраняется до прогона и возвращается после.

const SAVE := "user://save.cfg"
const Daily := preload("res://scripts/daily.gd")


func _initialize() -> void:
	var args := {"dates": "60", "games": "10", "refs": "10,40,90,130,170,200", "human": "1", "day0": "20000", "csv": "", "seed": "1"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	var had_save := FileAccess.file_exists(SAVE)
	var save_bytes := FileAccess.get_file_as_bytes(SAVE) if had_save else PackedByteArray()
	var G = load("res://scripts/game.gd").new()
	root.add_child(G)
	G.tut.enabled = false
	G.assist.track = false
	G.meta.lantern = 0
	G.meta.boost_next = ""
	var bot = load("res://tools/level_bot.gd").new()
	bot.G = G
	bot.COLS = G.COLS
	bot.ROWS = G.ROWS
	bot.EMPTY = G.EMPTY
	bot.CRYSTAL = G.CRYSTAL
	bot.tuck = true
	if args.human == "1":
		bot.err = 0.05
		bot.pace = 3.0
		bot.rush = true
	var dates := int(args.dates)
	var games := int(args.games)
	var day0 := int(args.day0)
	var lines: Array = ["ref,day,theme,goal,wins,games,avg_pieces"]
	var t0 := Time.get_ticks_msec()
	var all_w := 0
	var all_n := 0
	var worst_all := 101.0
	for rs in String(args.refs).split(","):
		var ref := int(rs)
		var w_sum := 0
		var n_sum := 0
		var worst := 101.0
		var worst_day := 0
		var zero_days := 0
		var themes := {}
		for di in dates:
			var d := day0 + di
			var row: Dictionary = Daily.make_level(d, ref)
			themes[row.theme] = int(themes.get(row.theme, 0)) + 1
			var wins := 0
			var pieces := 0
			for gi in games:
				seed(int(args.seed) * 100003 + d * 1009 + gi * 7 + ref)
				G.level_override = {"base": row.base, "ramp": row.ramp}
				G.daily.playing_day = d
				G.start_level(ref, row)
				var r: Dictionary = bot._play(200)
				pieces += int(r.pieces)
				if r.win:
					wins += 1
			var pct := 100.0 * wins / games
			if pct < worst:
				worst = pct
				worst_day = d
			if wins == 0:
				zero_days += 1
			w_sum += wins
			n_sum += games
			lines.append("%d,%d,%s,%s,%d,%d,%.1f" % [ref, d, row.theme, str(row.get("goal", "crystals")), wins, games, float(pieces) / games])
		all_w += w_sum
		all_n += n_sum
		worst_all = minf(worst_all, worst)
		print("уровень игрока %3d: побед %.1f%% (%d партий), самый трудный день %d — %.0f%%, дней без побед %d, темы %s" % [ref, 100.0 * w_sum / maxi(n_sum, 1), n_sum, worst_day, worst, zero_days, str(themes)])
	print("ИТОГ: побед %.1f%% из %d партий, самый трудный день %.0f%%, время %.0f с" % [100.0 * all_w / maxi(all_n, 1), all_n, worst_all, (Time.get_ticks_msec() - t0) / 1000.0])
	if args.csv != "":
		var f := FileAccess.open(args.csv, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
			f.close()
	if had_save:
		var f2 := FileAccess.open(SAVE, FileAccess.WRITE)
		f2.store_buffer(save_bytes)
		f2.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	bot.free()
	G.free()
	quit(0)
