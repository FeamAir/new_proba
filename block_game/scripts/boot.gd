extends Node
## Cascado 0.26: лёгкая первая сцена (main.tscn). Зачем: игра (scripts/game.gd и всё, что она подгружает,
## особенно 3D-дом) собирается ~2 с на компьютере и дольше на телефоне. Раньше всё это время движок
## показывал неподвижную картинку загрузки — казалось, что игра зависла.
## Теперь: в первом же кадре — заставка студии (scripts/studio_intro.gd, крошечная), а игра грузится
## в фоновом потоке (ResourceLoader.load_threaded_request). Пока грузится — заставка «живёт» по кругу
## (hold), как только загрузилась — узел игры ("Game") встаёт в корень, забирает заставку себе и доводит её
## до конца (game.gd, состояние SPLASH), а этот узел удаляется.
## Касание во время загрузки запоминается: игра пропустит заставку сразу, как загрузится.

const StudioIntro := preload("res://scripts/studio_intro.gd")
const GAME := "res://scripts/game.gd"

var intro
var game: Node
var skip_asked := false
var started_ms := 0
var _threaded := false


func _ready() -> void:
	started_ms = Time.get_ticks_msec()
	get_tree().set_quit_on_go_back(false)
	intro = StudioIntro.new()
	intro.hold = true
	add_child(intro)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_threaded = ResourceLoader.load_threaded_request(GAME) == OK


func _layout() -> void:
	if intro:
		intro.layout(Vector2(720.0, maxf(1280.0, get_viewport().get_visible_rect().size.y)))


func _process(delta: float) -> void:
	if game != null:
		return
	intro.advance(delta)
	var scr: Script = null
	if _threaded:
		var st := ResourceLoader.load_threaded_get_status(GAME)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			scr = ResourceLoader.load_threaded_get(GAME)
	if scr == null:
		scr = load(GAME)  # фоновая загрузка не удалась — грузим как раньше
	start_game(scr)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		skip_asked = true


## Игра загрузилась: узел игры — в корень (как раньше, /root/Game), заставка — ему.
func start_game(scr: Script) -> void:
	game = scr.new()
	game.name = "Game"
	remove_child(intro)
	intro.hold = false
	game.intro = intro
	var root := get_tree().root
	root.add_child(game)
	get_tree().current_scene = game
	if skip_asked:
		intro.skip()
	print("Cascado: игра загрузилась за %d мс (заставка шла с первого кадра)" % (Time.get_ticks_msec() - started_ms))
	queue_free()
