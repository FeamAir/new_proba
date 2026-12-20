extends Node2D
## Cascado 0.26: заставка студии OWLIGHT Games — один раз при холодном запуске, перед «Домом».
## Бронзовая сова в золотом кольце (assets/intro/, исходники и скрипт — branding/final/):
##   0.0–0.5 с  сова проступает из темноты и чуть подрастает (первый кадр = картинка загрузки движка
##              assets/splash.png: то же место, размер и яркость — перехода не видно);
##   0.4–0.9 с  по золоту кольца и металлу пробегает мягкий блик (шейдер);
##   0.8–1.3 с  загораются глаза: погашенные → светящиеся, тёплое сияние с лёгкой пульсацией (сложение света);
##   1.0–1.5 с  под знаком проявляется надпись OWLIGHT / GAMES (картинка, шрифт Cinzel, SIL OFL);
##   1.55–1.85 с короткая пауза и уход в темноту → игра (game.gd: go_home()).
## Касание — пропуск (game.gd). Время идёт по кадрам, но не больше 1/20 с за кадр: если кадр долгий
## (прогрев 3D-дома, сборка шейдера), заставка не перескакивает через половину, а продолжает с того же места.
## Рисует только сам себя (Node2D поверх игры); game.gd удаляет узел при выходе из заставки.

const DURATION := 1.85
const MEDAL := 600.0        # сторона картинки знака на экране (= размер картинки, branding/final/make_final.py)
const MEDAL_DY := -90.0     # центр знака от центра экрана (в кадре 1280 — на высоте 550)
const BOOT_DIM := 0.30      # яркость и масштаб первого кадра = картинка загрузки движка
const BOOT_SCALE := 0.94
const WORD_W := 480.0       # ширина надписи на экране
const BG := Color(3 / 255.0, 3 / 255.0, 3 / 255.0)  # чёрный исходной картинки (= boot_splash/bg_color)
# глаза на картинке знака: смещение от центра (доля стороны) и радиус светящегося ободка
const EYES := [Vector2(-0.0634, -0.0819), Vector2(0.1227, -0.0837)]
const EYE_R := 0.042
const TEX_OFF := "res://assets/intro/owl_off.webp"
const TEX_ON := "res://assets/intro/owl_on.webp"
const TEX_WORD := "res://assets/intro/wordmark.webp"

const MEDAL_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D eyes_on : source_color, filter_linear;
uniform float lit = 0.0;
uniform float bright = 1.0;
uniform float sweep = -9.0;
uniform vec3 bg = vec3(0.0118);
void fragment() {
	vec3 c = mix(texture(TEXTURE, UV).rgb, texture(eyes_on, UV).rgb, lit);
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec2 p = UV - 0.5;
	float d = p.x * 0.8 + p.y * 0.6 - sweep;
	float band = exp(-d * d / 0.0016) + 0.35 * exp(-d * d / 0.012);
	float metal = smoothstep(0.22, 0.62, lum);
	float r = length(p) * 2.0;
	float ring = smoothstep(0.83, 0.85, r) * (1.0 - smoothstep(0.89, 0.9, r));
	c += band * (metal * 0.55 + ring * 0.6) * vec3(1.0, 0.87, 0.6);
	c = bg + (c - bg) * bright;
	COLOR = vec4(c, 1.0);
}
"""

const GLOW_SHADER := """
shader_type canvas_item;
render_mode unshaded, blend_add;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = clamp(1.0 - r, 0.0, 1.0);
	COLOR = vec4(COLOR.rgb * a * a * COLOR.a, 1.0);
}
"""

var t := 0.0
var screen := Vector2(720, 1280)
var tex_off: Texture2D
var tex_on: Texture2D
var tex_word: Texture2D
var medal := Node2D.new()
var glow := Node2D.new()
var word := Node2D.new()
var _mat := ShaderMaterial.new()


func _init() -> void:
	name = "StudioIntro"
	z_index = 100
	tex_off = load(TEX_OFF)
	tex_on = load(TEX_ON)
	tex_word = load(TEX_WORD)
	var sh := Shader.new()
	sh.code = MEDAL_SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("eyes_on", tex_on)
	_mat.set_shader_parameter("bg", Vector3(BG.r, BG.g, BG.b))
	medal.material = _mat
	var gsh := Shader.new()
	gsh.code = GLOW_SHADER
	var gm := ShaderMaterial.new()
	gm.shader = gsh
	glow.material = gm
	for n in [medal, glow, word]:
		add_child(n)
	medal.draw.connect(_draw_medal)
	glow.draw.connect(_draw_glow)
	word.draw.connect(_draw_word)
	_apply()


## Размер экрана (точки игры: ширина 720, высота — по телефону).
func layout(size: Vector2) -> void:
	screen = size
	_apply()


## Шаг времени; true — заставка закончилась.
func advance(delta: float) -> bool:
	t += minf(delta, 1.0 / 20.0)
	_apply()
	return done()


func done() -> bool:
	return t >= DURATION


func skip() -> void:
	t = DURATION
	_apply()


func center() -> Vector2:
	return Vector2(screen.x / 2.0, screen.y / 2.0 + MEDAL_DY)


# ---------- кривые времени ----------

func appear() -> float:
	var u := clampf(t / 0.5, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)


func fade_out() -> float:
	return 1.0 - smoothstep(1.55, DURATION, t)


func sweep_pos() -> float:
	if t < 0.4 or t > 0.9:
		return -9.0
	return lerpf(-0.8, 0.8, smoothstep(0.4, 0.9, t))


func eyes_lit() -> float:
	return smoothstep(0.8, 1.15, t)


func glow_power() -> float:
	var l := eyes_lit()
	var pulse := 0.85 + 0.15 * sin(TAU * 1.6 * maxf(0.0, t - 0.8))
	var flash := 0.3 * exp(-pow((t - 1.12) / 0.13, 2.0))
	return (l * pulse + flash * l) * fade_out()


func word_alpha() -> float:
	return smoothstep(1.0, 1.5, t) * fade_out()


func _apply() -> void:
	_mat.set_shader_parameter("lit", eyes_lit())
	_mat.set_shader_parameter("bright", lerpf(BOOT_DIM, 1.0, appear()) * fade_out())
	_mat.set_shader_parameter("sweep", sweep_pos())
	queue_redraw()
	for n in [medal, glow, word]:
		n.queue_redraw()


# ---------- рисование ----------

func _medal_rect() -> Rect2:
	var s := MEDAL * lerpf(BOOT_SCALE, 1.0, appear())
	return Rect2(center() - Vector2(s, s) / 2.0, Vector2(s, s))


func _draw() -> void:
	draw_rect(Rect2(Vector2(-4, -4), screen + Vector2(8, 8)), BG)


func _draw_medal() -> void:
	if tex_off:
		medal.draw_texture_rect(tex_off, _medal_rect(), false)


func _draw_glow() -> void:
	var p := glow_power()
	if p <= 0.001:
		return
	var r := _medal_rect()
	for e in EYES:
		var c: Vector2 = r.get_center() + e * r.size.x
		var er := EYE_R * r.size.x
		# широкое тёплое сияние и яркое ядро
		var halo := er * 4.2
		glow.draw_rect(Rect2(c - Vector2(halo, halo), Vector2(halo, halo) * 2.0), Color(0.55, 0.3, 0.08, 0.55 * p))
		var core := er * 1.7
		glow.draw_rect(Rect2(c - Vector2(core, core), Vector2(core, core) * 2.0), Color(1.0, 0.72, 0.36, 0.3 * p))


func _draw_word() -> void:
	var a := word_alpha()
	if a <= 0.001 or tex_word == null:
		return
	var ts := tex_word.get_size()
	var w := minf(WORD_W, screen.x - 80.0)
	var h := w * ts.y / ts.x
	var top := center().y + MEDAL * 0.5 + 30.0 + (1.0 - smoothstep(1.0, 1.5, t)) * 16.0
	word.draw_texture_rect(tex_word, Rect2(screen.x / 2.0 - w / 2.0, top, w, h), false, Color(1, 1, 1, a))
