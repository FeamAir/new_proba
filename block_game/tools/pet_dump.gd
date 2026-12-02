extends SceneTree
## 0.21: раскладки уровней с кротёнком текстом (для подбора): K — кротёнок, # — камень, * — кристалл,
## B — бомба, < или > — норка в стене. И прогноз: дойдёт ли кротёнок до норки сам, без фигур.
## Запуск: godot --headless --path block_game -s tools/pet_dump.gd -- 13 19 33:-1:3
## (уровень или уровень:сторона:ряд норки снизу[:высота кротёнка] — как поля side, door, perch строки уровня).
## --quiet=1 — только строка итога. Прогресс игрока не трогается (уровень только раскладывается).

const PetWalk := preload("res://scripts/pet_walk.gd")


func _initialize() -> void:
	var G = load("res://scripts/game.gd").new()
	G.tut.enabled = false
	G.assist.track = false
	var quiet := false
	var lv: Array = []
	for a in OS.get_cmdline_user_args():
		if a == "--quiet=1":
			quiet = true
		elif a.split(":")[0].is_valid_int():
			lv.append(a)
	for a in lv:
		var parts: PackedStringArray = a.split(":")
		var n := int(parts[0])
		G.level_override = {}
		if parts.size() >= 3:
			G.level_override = {"side": int(parts[1]), "door": int(parts[2])}
		if parts.size() >= 4:
			G.level_override["perch"] = int(parts[3])
		G.start_level(n)
		var fc: Dictionary = PetWalk.forecast(G.board, G.piece_ids, G.COLS, G.ROWS, G.EMPTY, {"dir": G.pet_dir, "side": G.pet_side, "door": G.pet_door}, 40)
		print("уровень %s: цель %s, норка %s, ряд %d снизу, запас %d, par %d, сам дойдёт: %s" % [a, G.goal, "слева" if G.pet_side < 0 else "справа",
			G.ROWS - G.pet_door, G.pet_moves, G.par, ("за %d шагов" % fc.home) if fc.home >= 0 else "нет"])
		if quiet:
			continue
		for y in G.ROWS:
			var s := "<" if (G.pet_side < 0 and y == G.pet_door) else "|"
			for x in G.COLS:
				var v: int = G.board[y * G.COLS + x]
				s += "." if v == G.EMPTY else ("K" if v == G.PET else ("#" if v == G.STONE else ("*" if v == G.CRYSTAL else ("B" if v == G.BOMB else "?"))))
			s += ">" if (G.pet_side > 0 and y == G.pet_door) else "|"
			print(s)
	G.free()
	quit(0)
