extends SceneTree
## Все нарисованные картинки героев и гардероба импортируются со сжатием (lossy WebP),
## иначе размер игры вырастает в разы (урок 0.18: 69 МБ вместо 33).

func _init() -> void:
	var bad := []
	var total := 0
	for root in ["res://assets/heroes_art", "res://assets/wardrobe_art"]:
		_scan(root, bad)
	for d in ["res://assets/heroes_art", "res://assets/wardrobe_art"]:
		total += _count(d)
	if bad.is_empty() and total > 0:
		print("  ok   все %d картинок героев и гардероба сжаты (compress/mode=1)" % total)
		print("Итог: ВСЁ ОК")
	else:
		print("  FAIL картинки без сжатия: %s" % str(bad.slice(0, 10)))
		print("Итог: ЕСТЬ ОШИБКИ")
	quit()

func _scan(dir: String, bad: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".webp.import"):
			var t := FileAccess.get_file_as_string(dir + "/" + f)
			if not t.contains("compress/mode=1"):
				bad.append(f)
	for sub in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + sub, bad)

func _count(dir: String) -> int:
	var n := 0
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".webp.import"):
			n += 1
	for sub in DirAccess.get_directories_at(dir):
		n += _count(dir + "/" + sub)
	return n
