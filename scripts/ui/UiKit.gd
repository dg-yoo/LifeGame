class_name UiKit
extends RefCounted
## 귀여운 파스텔 톤 UI 위젯 헬퍼 모음. 코드 기반 UI를 일관된 스타일로 빠르게 구성.

## 전역 글자 크기 배율(접근성). SfxManager가 설정에서 로드해 지정.
static var text_scale: float = 1.0
## 모션 줄이기(접근성/배터리). 켜면 버튼 통통·팝 연출을 생략.
static var reduce_motion: bool = false
static func fs(size: int) -> int:
	return int(round(size * text_scale))

const PINK := Color("#FF8FB1")
const PINK_SOFT := Color("#FFD8E4")
const PURPLE := Color("#A78BFA")
const PURPLE_SOFT := Color("#E9DEFF")
const CREAM := Color("#FFF7FB")
const INK := Color("#5B5066")
const MINT := Color("#8FE3C8")
const GOLD := Color("#F6C453")
const DANGER := Color("#FF6B81")

static func _box(bg: Color, radius: int = 16, border: Color = Color(0,0,0,0), bw: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(10)
	if bw > 0:
		sb.set_border_width_all(bw)
		sb.border_color = border
	return sb

static func panel(bg: Color = CREAM) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(bg, 18, PURPLE_SOFT, 2))
	return p

static func card(child: Control, bg: Color = CREAM) -> PanelContainer:
	var p := panel(bg)
	p.add_child(child)
	return p

static func label(text: String, size: int = 22, color: Color = INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# HBox 안에서 폭을 받지 못해 한 글자씩 줄바꿈되는 것을 방지(가로로 채움).
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(40, 0)
	if bold:
		l.add_theme_constant_override("outline_size", 1)
	return l

static func title(text: String) -> Label:
	return label(text, 30, PURPLE, true)

static func button(text: String, color: Color = PINK, on_press: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", fs(22))
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color("#FFE6EE"))
	b.add_theme_stylebox_override("normal", _box(color, 14))
	b.add_theme_stylebox_override("hover", _box(color.lightened(0.08), 14))
	b.add_theme_stylebox_override("pressed", _box(color.darkened(0.12), 14))
	b.add_theme_stylebox_override("disabled", _box(Color("#D9D2E0"), 14))
	b.custom_minimum_size = Vector2(0, 52)
	b.pressed.connect(func(): SfxManager.ui_click())
	# 눌림 통통 반응 (모션 줄이기 시 생략)
	b.button_down.connect(func():
		if reduce_motion: return
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(0.95, 0.92), 0.06))
	b.button_up.connect(func():
		if reduce_motion: return
		b.create_tween().tween_property(b, "scale", Vector2(1, 1), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b

## 픽셀 아트 스프라이트(또렷하게 NEAREST 필터). 없으면 빈 노드 반환.
static func sprite(path: String, size: int = 96) -> Control:
	if not ResourceLoader.exists(path):
		var c := Control.new()
		c.custom_minimum_size = Vector2(size, size)
		return c
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size)
	return tr

static func monster_sprite(monster_id: String, size: int = 96) -> Control:
	return sprite("res://assets/sprites/%s.png" % monster_id, size)

static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func fmt_gold(n: int) -> String:
	# 만/억/조 단위 축약(거대 수치 가독성). 1만 미만은 콤마 표기.
	var neg := n < 0
	var v := absi(n)
	var s := ""
	if v < 10000:
		s = _commas(v)
	elif v < 100000000:
		s = _unit(float(v) / 10000.0, "만")
	elif v < 1000000000000:
		s = _unit(float(v) / 100000000.0, "억")
	else:
		s = _unit(float(v) / 1000000000000.0, "조")
	return ("-" if neg else "") + s

static func _unit(x: float, suf: String) -> String:
	var s := ("%d" % int(x)) if x >= 100.0 else ("%.1f" % x)
	if s.ends_with(".0"):
		s = s.substr(0, s.length() - 2)
	return s + suf

static func _commas(v: int) -> String:
	var s := str(v)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i != 0:
			out = "," + out
	return out
