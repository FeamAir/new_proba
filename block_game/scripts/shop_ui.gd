extends RefCounted
## Cascado 0.23: «Лавка Уха» — филин Ух продаёт бустеры за осколки (scripts/boosters.gd; ТОЛЬКО осколки,
## никаких денег и рекламы). Вход — кнопка на главном экране (scripts/boost_ui.gd), с уровня 11.
## Вверху — Ух (картинка мастера, как в кузнице) и его реплика, ниже — «Товар дня» (по дате: 2 штуки
## одного вида по цене одной, раз в день), затем пять бустеров: значок, что делает, сколько есть, цена.
## Покупка — одно касание (бустеры недорогие и копятся в запасе); не хватает осколков — Ух подскажет.
## Здесь же окно «Лавка Уха открылась!» с подарком (meta.notice_boost) — один раз, на спокойном главном экране.

const I18n := preload("res://scripts/i18n.gd")
const Boosters := preload("res://scripts/boosters.gd")
const SpecialsDraw := preload("res://scripts/specials_draw.gd")
const Rarity := preload("res://scripts/rarity.gd")

const ROW_TOP := 548.0
const ROW_H := 124.0
const ROW_GAP := 8.0
const SAYS := 4

var g
var c
var open := false
var mode := ""           # "shop" — лавка, "welcome" — «Лавка открылась!» с подарком
var t := 0.0
var react := 99.0
var say_i := 0
var line := ""           # реплика Уха
var toast := ""
var toast_t := 0.0
var pops: Array = []     # {"p": Vector2, "t": сек, "s": текст, "col"}
var rects := {}


func _init(game, canvas) -> void:
	g = game
	c = canvas


func open_shop() -> void:
	open = true
	mode = "shop"
	t = 0.0
	toast_t = 0.0
	pops.clear()
	say_i = (say_i % SAYS) + 1
	line = I18n.t("shop_say_%d" % say_i)


func open_welcome() -> void:
	open = true
	mode = "welcome"
	t = 0.0
	g.play("levelup", 1.1, -4.0)


func back() -> void:
	if mode == "welcome":
		_close_welcome()
		return
	open = false
	g.play("click", 0.9)


func _close_welcome() -> void:
	g.meta.notice_boost = false
	g._save()
	open = false


## Подарок показывается на спокойном главном экране (как окно ветерана в chapter_ui.gd).
func _calm() -> bool:
	if g.state != g.State.HOME or g.state_time < 1.0:
		return false
	if g.home3d and g.home3d.loading():
		return false
	if g.notice_ui and (g.notice_ui.active() or g.notice_ui.hint_showing()):
		return false
	if g.chapter_ui and g.chapter_ui.active():
		return false
	if g.tour and g.tour.active():
		return false
	if g.decor_ui and g.decor_ui.active:
		return false
	if g.boost_ui and g.boost_ui.prelevel.open:
		return false
	return true


func update(delta: float) -> void:
	if not open and g.meta.notice_boost and _calm():
		open_welcome()
	if not open:
		return
	if g.state != g.State.HOME:
		open = false  # лавка живёт только на главном экране
		return
	t += delta
	react += delta
	toast_t = maxf(0.0, toast_t - delta)
	for p in pops:
		p.t += delta
	pops = pops.filter(func(p): return p.t < 1.1)


func _say(s: String) -> void:
	toast = s
	toast_t = 2.0


## Купить бустер k (из списка). Возвращает итог Boosters.buy.
func buy(k: String) -> String:
	var res := Boosters.buy(g.meta, k)
	_after(res, k, 1, Boosters.PRICES.get(k, 0))
	return res


func buy_deal() -> String:
	var d := Boosters.today()
	var k := Boosters.deal_kind(d)
	var res := Boosters.buy_deal(g.meta, d)
	_after(res, k, Boosters.DEAL_N, Boosters.deal_price(k))
	return res


func _after(res: String, k: String, n: int, price: int) -> void:
	match res:
		"ok":
			g.play("crystal", 1.15)
			react = 0.0
			line = I18n.t("shop_thanks")
			var r: Rect2 = rects.get("buy_" + k, rects.get("deal", Rect2(300, 600, 100, 60)))
			pops.append({"p": r.get_center(), "t": 0.0, "s": "+%d" % n, "col": Boosters.COLORS[k]})
			g._save()
		"poor":
			g.play("land", 0.8, -4.0)
			line = I18n.t("shop_poor")
			_say(I18n.t("shop_need") % [price - int(g.meta.shards), I18n.forms("shards_forms", price - int(g.meta.shards))])
		"full":
			g.play("land", 0.8, -4.0)
			_say(I18n.t("shop_full") % Boosters.MAX_STACK)
		"sold":
			g.play("land", 0.8, -4.0)
			_say(I18n.t("shop_sold"))


func tap(pos: Vector2) -> void:
	if t < 0.25:
		return
	if mode == "welcome":
		if rects.get("go", Rect2()).has_point(pos):
			_close_welcome()
			open_shop()
			g.play("click")
		elif rects.get("ok", Rect2()).has_point(pos):
			_close_welcome()
			g.play("crystal")
		return
	if rects.get("back", Rect2()).has_point(pos):
		back()
		return
	if rects.get("master", Rect2()).has_point(pos):
		react = 0.0
		say_i = (say_i % SAYS) + 1
		line = I18n.t("shop_say_%d" % say_i)
		g.play("crystal", 1.3, -6.0)
		return
	if rects.get("deal", Rect2()).has_point(pos):
		buy_deal()
		return
	for k in Boosters.KINDS:
		if rects.get("buy_" + k, Rect2()).grow(6).has_point(pos):
			buy(k)
			return


# ---------- Рисование ----------

func draw() -> void:
	rects.clear()
	if mode == "welcome":
		_draw_welcome()
		return
	var H: float = g.H
	c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(c.W, 0), Vector2(c.W, H), Vector2(0, H)]),
		PackedColorArray([Color("#120B24"), Color("#120B24"), Color("#24154A"), Color("#24154A")]))
	# шапка
	rects.back = c.back_button(Rect2(20, 30, 92, 76))
	var title := I18n.t("shop_title")
	c.text(Vector2(132, 84), title, c.fit(title, 380, 42), c.TEXT)
	c.shards_pill(c.W - 20, 38, int(g.meta.shards))
	# Ух и реплика
	var ob := Rect2(20, 122, 680, 250)
	c._rbox(ob, Color(0.07, 0.04, 0.15, 0.92), 30)
	Rarity.soft_disc(c, Vector2(118, 280), 110, Color(1.0, 0.8, 0.45, 0.18))
	_stall_back(ob)
	g.screens.hero.draw_master(c, Vector2(118, 282), 0.7, g.t_total, react, "talk")
	rects.master = Rect2(30, 170, 170, 200)
	var br := Rect2(222, 140, 460, 120)
	c._rbox(br, Color("#F4EEFF"), 22)
	c.draw_colored_polygon(PackedVector2Array([Vector2(226, 210), Vector2(226, 240), Vector2(196, 236)]), Color("#F4EEFF"))
	c.draw_multiline_string(c.font, br.position + Vector2(16, 36), line, HORIZONTAL_ALIGNMENT_CENTER, br.size.x - 32, c.fit(line, (br.size.x - 32) * 2.6, 24), 3, Color("#2A1A4F"))
	var free := I18n.t("shop_free")
	c.ftext(452, 300, free, 22, c.DIM, 440)
	c.ftext(452, 340, I18n.t("shop_have") % Boosters.total(g.meta), 24, Color("#FFD9F4"), 440)
	_draw_deal(Rect2(20, 384, 680, 150))
	for i in Boosters.KINDS.size():
		var k: String = Boosters.KINDS[i]
		_draw_row(Rect2(20, ROW_TOP + i * (ROW_H + ROW_GAP), 680, ROW_H), k)
	# всплывающие «+1»
	for p in pops:
		var k: float = p.t / 1.1
		c.ctext(p.p.x, p.p.y - 30 - 60 * k, p.s, 40, Color(p.col.lightened(0.3), 1.0 - k), 200)
	if toast_t > 0.0:
		var a := clampf(toast_t / 0.3, 0.0, 1.0)
		var w := minf(680.0, c.font.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 60.0)
		var tr := Rect2((c.W - w) / 2.0, H - 120, w, 64)
		c._rbox(tr, Color(0.08, 0.04, 0.16, 0.95 * a), 30)
		c.ftext(c.W / 2.0, tr.position.y + 42, toast, 28, Color(c.TEXT, a), w - 20)


## Полосатый навес лавки за Ухом
func _stall_back(ob: Rect2) -> void:
	var x0 := ob.position.x + 14
	var y0 := ob.position.y + 14
	var n := 5
	var w := 180.0 / n
	for i in n:
		var col := Color("#FF6B8A") if i % 2 == 0 else Color("#FFE9C2")
		c.draw_colored_polygon(PackedVector2Array([Vector2(x0 + i * w, y0), Vector2(x0 + (i + 1) * w, y0),
			Vector2(x0 + (i + 1) * w, y0 + 34), Vector2(x0 + i * w, y0 + 34)]), Color(col, 0.55))
		c.draw_circle(Vector2(x0 + (i + 0.5) * w, y0 + 34), w / 2.0, Color(col, 0.55), true, -1.0, true)


func _price(r: Rect2, price: int, can: bool, label := "") -> void:
	c._rbox(r.grow(3), Color(c.ACCENT, 0.2 if can else 0.0), 26)
	c._rbox(r, c.ACCENT if can else Color(0.35, 0.28, 0.5), 24)
	c._rbox(Rect2(r.position + Vector2(6, 4), Vector2(r.size.x - 12, r.size.y * 0.42)), Color(1, 1, 1, 0.1), 20)
	var s := str(price)
	var fs := 32
	var tw: float = c.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x0 := r.get_center().x - (tw + 34) / 2.0
	c.shard_icon(Vector2(x0 + 13, r.get_center().y - (8 if label != "" else 0)), 14)
	c.text(Vector2(x0 + 32, r.get_center().y + 11 - (8 if label != "" else 0)), s, fs, c.DARK_TEXT if can else c.TEXT)
	if label != "":
		c.ftext(r.get_center().x, r.end.y - 8, label, 16, Color("#5A3A10") if can else c.DIM, r.size.x - 10)


func _draw_deal(r: Rect2) -> void:
	var d := Boosters.today()
	var k := Boosters.deal_kind(d)
	var sold := Boosters.deal_sold(g.meta, d)
	var col: Color = Boosters.COLORS[k]
	var pulse := 0.5 + 0.5 * sin(g.t_total * 3.0)
	if not sold:
		c._rbox(r.grow(4), Color(Color("#FFD36B"), 0.25 + 0.25 * pulse), 30)
	c._rbox(r, Color(0.2, 0.12, 0.36, 0.98), 26)
	# ленточка «Товар дня»
	var rib := Rect2(r.position + Vector2(18, -14), Vector2(190, 40))
	c._rbox(rib, Color("#FF5A7A"), 14)
	c.ftext(rib.get_center().x, rib.position.y + 29, I18n.t("shop_deal"), 24, Color.WHITE, rib.size.x - 12)
	var ic := r.position + Vector2(92, 84)
	SpecialsDraw.boost_icon(c, ic + Vector2(-14, -6), 80, k, 0.6 if not sold else 0.3)
	SpecialsDraw.boost_icon(c, ic + Vector2(12, 6), 80, k, 1.0 if not sold else 0.4)
	c.pill(Rect2(ic + Vector2(26, -60), Vector2(54, 32)), col.darkened(0.25))
	c.text(ic + Vector2(26, -36), "×%d" % Boosters.DEAL_N, 22, Color.WHITE, 54, HORIZONTAL_ALIGNMENT_CENTER)
	var nm := Boosters.name_of(k)
	c.text(r.position + Vector2(176, 62), nm, c.fit(nm, 320, 30), col.lightened(0.35))
	var dd := I18n.t("shop_deal_d") % [Boosters.DEAL_N, Boosters.DEAL_PAY]
	c.text(r.position + Vector2(176, 98), dd, c.fit(dd, 320, 22), c.TEXT)
	var br := Rect2(r.end.x - 176, r.position.y + 38, 156, 84)
	rects.deal = br
	if sold:
		c._rbox(br, Color(0.3, 0.24, 0.45), 24)
		c.ftext(br.get_center().x, br.position.y + 36, I18n.t("shop_sold_short"), 24, c.TEXT, br.size.x - 12)
		c.ftext(br.get_center().x, br.position.y + 66, I18n.t("shop_tomorrow"), 18, c.DIM, br.size.x - 12)
		c.ftext(r.position.x + 176 + 160, r.position.y + 132, I18n.t("shop_deal_next"), 18, c.DIM, 320)
	else:
		var full := Boosters.deal_full(k)
		c.text(r.position + Vector2(176, 134), str(full), 22, c.DIM)
		var fw: float = c.font.get_string_size(str(full), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		c.draw_line(r.position + Vector2(172, 126), r.position + Vector2(180 + fw, 126), Color("#FF5A7A"), 3.0, true)
		c.text(r.position + Vector2(190 + fw, 134), I18n.t("shop_off") % (100 - 100 * Boosters.DEAL_PAY / Boosters.DEAL_N), 22, Color("#FF9FB0"))
		var p := Boosters.deal_price(k)
		_price(br, p, int(g.meta.shards) >= p, I18n.t("shop_buy"))


func _draw_row(r: Rect2, k: String) -> void:
	var col: Color = Boosters.COLORS[k]
	c._rbox(r, Color(0.12, 0.08, 0.25, 0.96), 24)
	c._rbox(Rect2(r.position, Vector2(8, r.size.y)).grow_individual(0, -16, 0, -16), col, 4)
	var ic := r.position + Vector2(72, r.size.y / 2.0)
	c.draw_circle(ic, 46, Color(col, 0.14), true, -1.0, true)
	SpecialsDraw.boost_icon(c, ic, 92, k, 1.0)
	var nm := Boosters.name_of(k)
	c.text(r.position + Vector2(132, 44), nm, c.fit(nm, 370, 30), col.lightened(0.35))
	var ds := Boosters.desc_of(k)
	c.text(r.position + Vector2(132, 78), ds, c.fit(ds, 370, 21), c.TEXT)
	var n := Boosters.count(g.meta, k)
	c.text(r.position + Vector2(132, 108), I18n.t("shop_count") % n, 20, c.ACCENT if n > 0 else c.DIM)
	var br := Rect2(r.end.x - 172, r.position.y + 22, 156, 80)
	rects["buy_" + k] = br
	var p: int = Boosters.PRICES[k]
	_price(br, p, int(g.meta.shards) >= p and n < Boosters.MAX_STACK, I18n.t("shop_buy"))


func _draw_welcome() -> void:
	var H: float = g.H
	var a := clampf(t / 0.3, 0.0, 1.0)
	c.draw_rect(Rect2(0, 0, c.W, H), Color(0.03, 0.02, 0.07, 0.86 * a))
	var r := Rect2(50, H * 0.5 - 420, 620, 840)
	c._rbox(r.grow(4), Color(Color("#FFD36B"), 0.35 * a), 40)
	c._rbox(r, Color(0.13, 0.08, 0.27, a), 36)
	Rarity.soft_disc(c, Vector2(c.W / 2.0, r.position.y + 160), 150, Color(1.0, 0.8, 0.45, 0.22 * a))
	g.screens.hero.draw_master(c, Vector2(c.W / 2.0, r.position.y + 178), 1.0, g.t_total, 0.0 if t < 0.8 else 99.0, "talk")
	var title := I18n.t("shop_open_title")
	c.shadow_text(c.W / 2.0, r.position.y + 350, title, c.fit(title, 560, 44), Color(c.ACCENT, a), 600)
	var txt := I18n.t("shop_open_text")
	c.draw_multiline_string(c.font, Vector2(r.position.x + 40, r.position.y + 400), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 80, c.fit(txt, (r.size.x - 80) * 3.6, 26), 4, Color(c.TEXT, a))
	var n := Boosters.KINDS.size()
	for i in n:
		var k: String = Boosters.KINDS[i]
		var p := Vector2(r.position.x + 70 + i * 120, r.position.y + 588)
		var bob := sin(g.t_total * 3.0 + i) * 4.0
		c.draw_circle(p, 44, Color(Boosters.COLORS[k], 0.18 * a), true, -1.0, true)
		SpecialsDraw.boost_icon(c, p + Vector2(0, bob), 80, k, a)
		c.text(p + Vector2(-40, 66), "+%d" % int(Boosters.PACK.get(k, 0)), 24, Color(Boosters.COLORS[k].lightened(0.3), a), 80, HORIZONTAL_ALIGNMENT_CENTER)
	rects.go = c.button(Rect2(r.position.x + 40, r.end.y - 168, r.size.x - 80, 86), I18n.t("shop_open_go"), true, 34)
	rects.ok = c.button(Rect2(r.position.x + 140, r.end.y - 70, r.size.x - 280, 56), I18n.t("shop_open_ok"), false, 24)


## Значок лавки для кнопки на главном экране (рисует на узле игры или холсте): навес и бустер на прилавке.
static func stall_icon(g, ctr: Vector2, s: float) -> void:
	var k := s / 54.0
	var w := 52.0 * k
	var x0 := ctr.x - w / 2.0
	var y0 := ctr.y - 22.0 * k
	g.draw_rect(Rect2(x0 + 3 * k, y0, 3 * k, 40 * k), Color("#C98A5C"))
	g.draw_rect(Rect2(x0 + w - 6 * k, y0, 3 * k, 40 * k), Color("#C98A5C"))
	for i in 4:
		var col := Color("#FF6B8A") if i % 2 == 0 else Color("#FFE9C2")
		var sw := w / 4.0
		g.draw_rect(Rect2(x0 + i * sw, y0 - 4 * k, sw, 14 * k), col)
		g.draw_circle(Vector2(x0 + (i + 0.5) * sw, y0 + 10 * k), sw / 2.0, col, true, -1.0, true)
	g.draw_rect(Rect2(x0 - 2 * k, y0 + 30 * k, w + 4 * k, 10 * k), Color("#8A5A3C"))
	SpecialsDraw.boost_icon(g, Vector2(ctr.x, y0 + 22 * k), 30 * k, "bomb")
