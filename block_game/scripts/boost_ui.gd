extends RefCounted
## Cascado 0.23 (часть B): окна бустеров — один слой CanvasLayer над игрой и 3D-домом
## (scripts/boost_canvas.gd) и три окна на нём:
##   prelevel — экран перед уровнем (scripts/prelevel_ui.gd),
##   cards    — карточки-награды после победы (scripts/reward_cards.gd),
##   shop     — «Лавка Уха» и сообщение «Лавка открылась!» (scripts/shop_ui.gd).
## Связь с game.gd — короткие вызовы: update, tap (открытое окно забирает касания), back («Назад»),
## before_level (play_level), take_pending (start_level), on_win (_win), кнопка лавки на главном экране.

const Canvas := preload("res://scripts/boost_canvas.gd")
const PreLevel := preload("res://scripts/prelevel_ui.gd")
const Cards := preload("res://scripts/reward_cards.gd")
const Shop := preload("res://scripts/shop_ui.gd")
const Boosters := preload("res://scripts/boosters.gd")
const I18n := preload("res://scripts/i18n.gd")

var g
var layer: CanvasLayer
var node
var prelevel
var cards
var shop


func _init(game) -> void:
	g = game
	node = Canvas.new()
	node.g = game
	node.painter = _draw
	layer = CanvasLayer.new()
	layer.layer = 19  # под окнами notice_ui (20) и chapter_ui (21)
	layer.add_child(node)
	g.add_child(layer)
	node.visible = false
	prelevel = PreLevel.new(game, node)
	cards = Cards.new(game, node)
	shop = Shop.new(game, node)


## Открыто окно, которое забирает касания
func active() -> bool:
	return prelevel.open or shop.open or cards.blocking()


func update(delta: float) -> void:
	node.font = g.font
	node.t_total = g.t_total
	node.H = g.H
	prelevel.update(delta)
	cards.update(delta)
	shop.update(delta)
	node.visible = prelevel.open or shop.open or cards.visible()
	if node.visible:
		node.queue_redraw()


func _draw() -> void:
	if cards.visible():
		cards.draw()
	if prelevel.open:
		prelevel.draw()
	if shop.open:
		shop.draw()


## Касание: true — забрано открытым окном.
func tap(pos: Vector2) -> bool:
	if shop.open:
		shop.tap(pos)
		return true
	if prelevel.open:
		prelevel.tap(pos)
		return true
	if cards.blocking():
		cards.tap(pos)
		return true
	return false


## «Назад» телефона: true — закрыто окно.
func back() -> bool:
	if shop.open:
		shop.back()
		return true
	if prelevel.open:
		prelevel.close()
		return true
	if cards.blocking():
		cards.back()
		return true
	return false


## game.gd play_level: показать экран перед уровнем (true — показан, уровень начнётся кнопкой «Играть»).
func before_level(n: int) -> bool:
	if not prelevel.wants(n):
		return false
	prelevel.open_for(n)
	return true


## game.gd start_level: бустеры, выбранные для уровня n (уже списаны из запаса).
func take_pending(n: int) -> Array:
	return prelevel.take(n)


## game.gd _win (до записи новых звёзд): счётчик побед и, если пора, три карточки.
func on_win(first: bool, old_stars: int) -> void:
	cards.on_win(first, old_stars)


# ---------- Кнопка «Лавка Уха» на главном экране (рисуется на узле игры) ----------

func home_rect() -> Rect2:
	return Rect2(g.W - 128, 240, 108, 108)


func draw_home_button() -> void:
	if not Boosters.unlocked(g.max_level):
		return
	var r := home_rect()
	var deal := not Boosters.deal_sold(g.meta, Boosters.today())
	if deal:
		var pulse := 0.5 + 0.5 * sin(g.t_total * 3.0)
		g._rbox(r.grow(3 + 2 * pulse), Color(Boosters.COLORS.hint, 0.22), 32)
	g._rbox(r, Color(0.1, 0.06, 0.2, 0.85), 30)
	Shop.stall_icon(g, r.get_center() + Vector2(0, -12), 54)
	var lbl := I18n.t("shop_btn")
	var fs: int = g.screens.fit_size(lbl, r.size.x - 8, 20)
	g.draw_string(g.font, Vector2(r.position.x, r.end.y - 12), lbl, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, g.TEXT)
	if deal:
		g.draw_circle(r.position + Vector2(r.size.x - 12, 12), 11, Color("#FF5A7A"), true, -1.0, true)
		g.draw_string(g.font, r.position + Vector2(r.size.x - 23, 20), "%", HORIZONTAL_ALIGNMENT_CENTER, 22, 16, Color.WHITE)


func tap_home(pos: Vector2) -> bool:
	if not Boosters.unlocked(g.max_level) or not home_rect().has_point(pos):
		return false
	g.play("click")
	shop.open_shop()
	return true
