class_name TownMap
extends Node2D
## 고퀄 마을 맵. 단일 배경 이미지 + 셰이딩 건물/소품 + 깊이정렬 + NPC + 밤낮.
## 조이스틱/탭 이동, 건물 근처에서 입장 가능(near_changed).

signal entered(action: String)
signal near_changed(label: String, action: String)

const MAP := 1600.0
const SPEED := 300.0
const ENTER_RADIUS := 150.0

const BUILDINGS := [
	{"spr": "guild",    "pos": Vector2(360, 470),  "label": "모험가 길드", "action": "tab:1", "fy": 150},
	{"spr": "board",    "pos": Vector2(800, 420),  "label": "의뢰 게시판", "action": "tab:2", "fy": 110},
	{"spr": "training", "pos": Vector2(1240, 470), "label": "직업 훈련소", "action": "tab:3", "fy": 150},
	{"spr": "market",   "pos": Vector2(330, 820),  "label": "시장",       "action": "tab:4", "fy": 150},
	{"spr": "library",  "pos": Vector2(1270, 820), "label": "도서관",     "action": "tab:6", "fy": 170},
	{"spr": "home",     "pos": Vector2(360, 1180), "label": "우리집",     "action": "tab:5", "fy": 150},
	{"spr": "hall",     "pos": Vector2(800, 1210), "label": "마을회관",   "action": "tab:7", "fy": 180},
	{"spr": "dungeon",  "pos": Vector2(1240, 1180),"label": "던전 입구",  "action": "tab:1", "fy": 150},
	{"spr": "well",     "pos": Vector2(620, 770),  "label": "우물(낚시)", "action": "fish",  "fy": 90},
	{"spr": "signpost", "pos": Vector2(980, 760),  "label": "여행 안내판", "action": "world", "fy": 110},
]

var _player: Sprite2D
var _cam: Camera2D
var _target: Vector2
var _move_dir := Vector2.ZERO
var _tint: CanvasModulate
var _npcs: Array = []
var _near := ""

func _ready() -> void:
	# 바닥(단일 이미지)
	var ground := Sprite2D.new()
	ground.texture = _tex("res://assets/town/ground.png")
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.centered = false
	ground.z_index = -1000
	add_child(ground)
	# 외곽 울타리/장식
	_decorate()
	for b in BUILDINGS:
		var spr_name: String = b.spr
		if spr_name == "hall":
			spr_name = _hall_name()
		var s := _place(spr_name, b.pos, b.get("fy", 140))
		if b.spr == "hall":
			_hall_spr = s
			_hall_pos = b.pos
		_label(b.label, b.pos, b.get("fy", 140))
	if not Events.title_changed.is_connected(_on_title):
		Events.title_changed.connect(_on_title)
	_spawn_npcs()
	for i in Player.decor:
		_place_decor(i)
	_build_player()
	# 밤낮 틴트
	_tint = CanvasModulate.new()
	add_child(_tint)
	_update_daynight()
	if not Events.day_passed.is_connected(_on_day):
		Events.day_passed.connect(_on_day)
	if not Events.season_changed.is_connected(_on_season):
		Events.season_changed.connect(_on_season)
	_cam = Camera2D.new()
	_cam.position_smoothing_enabled = true
	_cam.position_smoothing_speed = 8.0
	_cam.limit_left = 0; _cam.limit_top = 0
	_cam.limit_right = int(MAP); _cam.limit_bottom = int(MAP)
	_player.add_child(_cam)
	_cam.make_current()
	_build_ambient()
	_target = _player.position

func _tex(p: String) -> Texture2D:
	return load(p) if ResourceLoader.exists(p) else null

var _petals: CPUParticles2D
var _fireflies: CPUParticles2D

## 화면을 덮는 분위기 파티클(카메라에 부착). 낮엔 벚꽃잎, 밤엔 반딧불.
func _build_ambient() -> void:
	_petals = CPUParticles2D.new()
	_petals.texture = _tex("res://assets/town/petal.png")
	_petals.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_petals.amount = 28
	_petals.lifetime = 7.0
	_petals.position = Vector2(0, -420)
	_petals.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_petals.emission_rect_extents = Vector2(460, 20)
	_petals.direction = Vector2(0.3, 1)
	_petals.spread = 25.0
	_petals.gravity = Vector2(0, 30)
	_petals.initial_velocity_min = 40.0
	_petals.initial_velocity_max = 90.0
	_petals.angular_velocity_min = -60.0
	_petals.angular_velocity_max = 60.0
	_petals.scale_amount_min = 0.6
	_petals.scale_amount_max = 1.2
	_petals.z_index = 3000
	_cam.add_child(_petals)

	_fireflies = CPUParticles2D.new()
	_fireflies.texture = _tex("res://assets/town/firefly.png")
	_fireflies.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fireflies.amount = 22
	_fireflies.lifetime = 4.0
	_fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_fireflies.emission_rect_extents = Vector2(440, 640)
	_fireflies.gravity = Vector2.ZERO
	_fireflies.initial_velocity_min = 8.0
	_fireflies.initial_velocity_max = 26.0
	_fireflies.direction = Vector2(0, -1)
	_fireflies.spread = 180.0
	_fireflies.z_index = 3000
	_fireflies.emitting = false
	_cam.add_child(_fireflies)

	# 비(가끔)
	_rain = CPUParticles2D.new()
	_rain.amount = 90
	_rain.lifetime = 1.0
	_rain.position = Vector2(0, -440)
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(480, 10)
	_rain.direction = Vector2(0.25, 1)
	_rain.spread = 0.0
	_rain.gravity = Vector2(60, 1400)
	_rain.initial_velocity_min = 700.0
	_rain.initial_velocity_max = 900.0
	_rain.scale_amount_min = 1.0
	_rain.scale_amount_max = 2.0
	_rain.color = Color(0.7, 0.85, 1.0, 0.6)
	_rain.z_index = 3500
	_rain.emitting = false
	_cam.add_child(_rain)

	# 눈(가끔)
	_snow = CPUParticles2D.new()
	_snow.texture = _tex("res://assets/town/petal.png")
	_snow.amount = 50
	_snow.lifetime = 6.0
	_snow.position = Vector2(0, -440)
	_snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_snow.emission_rect_extents = Vector2(480, 10)
	_snow.direction = Vector2(0.1, 1)
	_snow.spread = 20.0
	_snow.gravity = Vector2(10, 60)
	_snow.initial_velocity_min = 30.0
	_snow.initial_velocity_max = 60.0
	_snow.scale_amount_min = 0.5
	_snow.scale_amount_max = 1.0
	_snow.color = Color(1, 1, 1, 0.92)
	_snow.z_index = 3400
	_snow.emitting = false
	_cam.add_child(_snow)
	_apply_season(Economy.season())

func _sprite(path: String, pos: Vector2, anchor_bottom := true) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _tex(path)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos
	add_child(s)
	return s

var _hall_spr: Sprite2D
var _hall_pos: Vector2

## 작위에 따라 중앙 건물 진화: 평민~기사=마을회관, 남작~국왕=영주성, 황제↑=황궁
func _hall_name() -> String:
	if Player.title_rank >= 15: return "palace"
	elif Player.title_rank >= 6: return "castle"
	return "hall"

func _on_title(_id: String) -> void:
	if _hall_spr == null: return
	var t := _tex("res://assets/town/%s.png" % _hall_name())
	if t:
		_hall_spr.texture = t   # 진화 스프라이트가 없으면 기존 모습 유지(빈 건물 방지)
	# 승급 반짝 연출
	_hall_spr.modulate = Color(2, 2, 1.6)
	create_tween().tween_property(_hall_spr, "modulate", Color.WHITE, 0.6)

func _place(spr: String, pos: Vector2, fy: float) -> Sprite2D:
	var s := _sprite("res://assets/town/%s.png" % spr, pos)
	s.z_index = int(pos.y + fy * 0.5)   # 발밑 기준 깊이정렬
	return s

func _label(text: String, pos: Vector2, fy: float) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", Color(0.30, 0.25, 0.36))
	l.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.95))
	l.add_theme_constant_override("outline_size", 7)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos + Vector2(-70, fy * 0.5 + 6)
	l.custom_minimum_size = Vector2(140, 0)
	l.z_index = 4000
	add_child(l)

func _decorate() -> void:
	# 가로등
	for p in [Vector2(640, 620), Vector2(960, 620), Vector2(640, 900), Vector2(960, 900)]:
		_sprite("res://assets/town/lamp.png", p).z_index = int(p.y)
	# 나무 외곽
	for p in [Vector2(180, 240), Vector2(1420, 240), Vector2(170, 1400), Vector2(1430, 1400),
			Vector2(520, 200), Vector2(1080, 200), Vector2(200, 760), Vector2(1400, 760)]:
		_sprite("res://assets/town/tree.png", p).z_index = int(p.y)
	# 꽃밭/통
	for p in [Vector2(520, 720), Vector2(1080, 720), Vector2(700, 1100), Vector2(900, 1100)]:
		_sprite("res://assets/town/flowerbed.png", p).z_index = int(p.y)
	for p in [Vector2(470, 540), Vector2(1130, 540)]:
		_sprite("res://assets/town/barrel.png", p).z_index = int(p.y)
	# 울타리(아래쪽 가장자리)
	for x in range(120, 1480, 192):
		_sprite("res://assets/town/fence.png", Vector2(x, 1500)).z_index = 1500
	# 환경 소품(분위기 풍성하게) — 덤불·바위·꽃·벤치·연못·건초·랜턴·상자
	var env := [
		["bush", Vector2(300, 650)], ["bush", Vector2(1300, 660)], ["bush", Vector2(470, 1280)],
		["rock", Vector2(1180, 640)], ["rock", Vector2(250, 980)],
		["flowers", Vector2(700, 690)], ["flowers", Vector2(940, 690)], ["flowers", Vector2(560, 1120)],
		["bench", Vector2(720, 920)], ["bench", Vector2(900, 920)],
		["pond", Vector2(1150, 1120)], ["hay", Vector2(1320, 1000)],
		["crate", Vector2(360, 720)], ["crate", Vector2(400, 740)],
		["lantern", Vector2(840, 640)], ["lantern", Vector2(760, 1000)],
		["bush", Vector2(1380, 1300)], ["flowers", Vector2(1080, 1150)],
	]
	for e in env:
		var sp := _sprite("res://assets/town/%s.png" % e[0], e[1])
		if sp: sp.z_index = int(e[1].y)

const PSCALE := 0.5
var _anim_t := 0.0
var _is_moving := false

const DECOR_KINDS := ["flowerbed", "tree", "lamp", "bush", "flowers", "bench", "pond", "hay", "lantern", "rock"]
const DECOR_SLOTS := [
	Vector2(440, 480), Vector2(1160, 480), Vector2(440, 880), Vector2(1160, 880),
	Vector2(560, 560), Vector2(1040, 560), Vector2(560, 1040), Vector2(1040, 1040),
	Vector2(360, 660), Vector2(1240, 660), Vector2(720, 480), Vector2(880, 480),
]

func _place_decor(i: int) -> void:
	var slot: Vector2 = DECOR_SLOTS[i % DECOR_SLOTS.size()] + Vector2((i / DECOR_SLOTS.size()) * 36, 0)
	var kind: String = DECOR_KINDS[i % DECOR_KINDS.size()]
	var s := _sprite("res://assets/town/%s.png" % kind, slot)
	s.scale = Vector2(0.7, 0.7)
	s.z_index = int(slot.y)
	_decor_nodes.append(s)

var _decor_nodes: Array = []

## 세이브 로드/새 게임 후 마을 비주얼을 현재 플레이어 상태로 재동기화.
func refresh_all() -> void:
	_on_title("")            # 마을회관→영주성→황궁 스프라이트 갱신
	refresh_player_look()
	for n in _decor_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_decor_nodes.clear()
	for i in Player.decor:
		_place_decor(i)

## 새 장식 1개 추가(구매 시 즉시 반영).
func add_decor() -> void:
	if Player.decor > 0:
		_place_decor(Player.decor - 1)

## 외형 변경을 맵 캐릭터에 즉시 반영.
func refresh_player_look() -> void:
	if _player:
		_player.texture = _tex(Player.sprite_path())

func _build_player() -> void:
	_player = _sprite(Player.sprite_path(), Vector2(800, 920))
	_player.scale = Vector2(PSCALE, PSCALE)

## 귀여운 캐릭터 애니메이션: 걸을 땐 통통 튀고, 멈추면 부드럽게 숨쉬기.
func _animate_player(delta: float, moving: bool) -> void:
	_anim_t += delta * (14.0 if moving else 3.0)
	if moving:
		var b: float = abs(sin(_anim_t)) * 0.12
		_player.scale = Vector2(PSCALE * (1.0 + b * 0.4), PSCALE * (1.0 - b))
		_player.rotation = sin(_anim_t * 0.5) * 0.06
	else:
		var br: float = sin(_anim_t) * 0.03
		_player.scale = Vector2(PSCALE, PSCALE * (1.0 + br))
		_player.rotation = lerp(_player.rotation, 0.0, delta * 8.0)

const NPC_INFO := [
	{"id": "mina",  "name": "미나",   "fav": "tomato",  "trait": "꽃을 좋아하는 명랑한 소녀"},
	{"id": "toby",  "name": "토비",   "fav": "bread",   "trait": "먹보 막내, 빵이라면 사족을 못 써요"},
	{"id": "elder", "name": "이장님", "fav": "pumpkin", "trait": "마을의 큰 어른, 호박을 즐겨요"},
	{"id": "luna",  "name": "루나",   "fav": "wheat",   "trait": "조용한 도서관지기"},
]

func _spawn_npcs() -> void:
	for i in 4:
		var n := _sprite("res://assets/town/npc%d.png" % i, Vector2(randf_range(450, 1150), randf_range(560, 1050)))
		n.scale = Vector2(0.7, 0.7)
		_npcs.append({"node": n, "target": n.position, "wait": 0.0, "info": NPC_INFO[i]})

# ---- 입력 ----
func set_move_dir(v: Vector2) -> void:
	_move_dir = v

func _input(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if not tap:
		return
	var world := get_global_mouse_position()
	# 주민 탭 → 대화
	for d in _npcs:
		if world.distance_to(d.node.position) < 60.0:
			_npc_talk(d.node, d.get("info", {}))
			return
	# 건물 직접 탭 → 그 앞으로 이동 후 입장
	for b in BUILDINGS:
		if world.distance_to(b.pos) < 110.0:
			_target = b.pos + Vector2(0, 80)
			_move_dir = Vector2.ZERO
			set_meta("goto_action", b.action)
			return
	set_meta("goto_action", "")
	_target = Vector2(clampf(world.x, 40, MAP - 40), clampf(world.y, 40, MAP - 40))

const NPC_LINES := [
	"오늘도 평화로운 마을이에요~ 🌸", "모험가님, 의뢰 게시판 보셨어요?",
	"분수에 동전을 던지면 소원이 이뤄진대요!", "대장간 아저씨 솜씨가 정말 좋더라고요.",
	"언젠가 이 마을이 큰 성이 될 거예요. ✨", "시장에 신선한 작물이 들어왔대요!",
	"무리하지 마세요~ 쉬엄쉬엄 하셔도 돼요.", "도서관에서 새 도감을 봤어요. 신기해!",
]

func _npc_talk(npc: Sprite2D, info: Dictionary = {}) -> void:
	var nid: String = info.get("id", "")
	var nname: String = info.get("name", "주민")
	var line: String = NPC_LINES[randi() % NPC_LINES.size()]
	var heart := ""
	if nid != "":
		var res := Player.meet_npc(nid)
		var lvl: int = int(res.get("level", 0))
		heart = " " + "💗".repeat(clampi(int((lvl + 4) / 5), 1, 4))
		if res.get("gained", false):
			Events.sfx.emit("sparkle")
			var rw: String = res.get("reward", "")
			if rw != "":
				Events.toast.emit("%s — %s" % [nname, rw])
	# 말풍선
	var bubble := Label.new()
	bubble.text = "%s%s\n%s" % [nname, heart, line]
	bubble.add_theme_font_size_override("font_size", 22)
	bubble.add_theme_color_override("font_color", Color(0.30, 0.25, 0.36))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.96); sb.set_corner_radius_all(12); sb.set_content_margin_all(10)
	sb.shadow_color = Color(0,0,0,0.15); sb.shadow_size = 4
	bubble.add_theme_stylebox_override("normal", sb)
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.custom_minimum_size = Vector2(220, 0)
	bubble.position = npc.position + Vector2(-110, -110)
	bubble.z_index = 5000
	add_child(bubble)
	# 살짝 통통 등장 후 사라짐
	bubble.scale = Vector2(0.6, 0.6)
	bubble.pivot_offset = Vector2(110, 50)
	var tw := create_tween()
	tw.tween_property(bubble, "scale", Vector2(1, 1), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.2)
	tw.tween_property(bubble, "modulate:a", 0.0, 0.4)
	tw.tween_callback(bubble.queue_free)
	# 주민도 인사하듯 통통
	var nt := create_tween()
	nt.tween_property(npc, "scale", Vector2(0.8, 0.62), 0.12)
	nt.tween_property(npc, "scale", Vector2(0.7, 0.7), 0.15)

func _process(delta: float) -> void:
	if _player == null:
		return
	# 이동: 조이스틱 우선, 없으면 탭 목표
	_is_moving = false
	if _move_dir.length() > 0.15:
		_player.position += _move_dir * SPEED * delta
		_target = _player.position
		set_meta("goto_action", "")
		_is_moving = true
		if abs(_move_dir.x) > 0.05: _player.flip_h = _move_dir.x < 0
	else:
		var to := _target - _player.position
		if to.length() > 6.0:
			_player.position += to.normalized() * min(SPEED * delta, to.length())
			_is_moving = true
			if abs(to.x) > 1.0: _player.flip_h = to.x < 0
		elif String(get_meta("goto_action", "")) != "":
			var act := String(get_meta("goto_action"))
			set_meta("goto_action", "")
			entered.emit(act)
	_player.position.x = clampf(_player.position.x, 40, MAP - 40)
	_player.position.y = clampf(_player.position.y, 40, MAP - 40)
	_player.z_index = int(_player.position.y) + 1
	_animate_player(delta, _is_moving)
	_update_pet(delta)
	_update_weather(delta)
	_update_npcs(delta)
	_update_near()

var _pet: Sprite2D
var _pet_kind := ""
var _pet_t := 0.0
var _rain: CPUParticles2D
var _snow: CPUParticles2D
var _weather_t := 25.0
var _weather := "clear"

## 가끔 날씨 변화(맑음/비/눈). 계절에 따라 확률이 달라진다.
func _update_weather(delta: float) -> void:
	_weather_t -= delta
	if _weather_t <= 0.0:
		# 계절별 날씨 가중치(여름엔 비↑, 겨울엔 눈↑)
		var pool: Array
		match Economy.season():
			1: pool = ["clear", "clear", "rain", "rain", "clear"]   # 여름
			3: pool = ["clear", "clear", "snow", "snow", "clear"]   # 겨울
			_: pool = ["clear", "clear", "clear", "rain", "clear"]
		_weather = pool[randi() % pool.size()]
		_weather_t = randf_range(20.0, 45.0)
		_refresh_ambient_emit()

func _update_pet(delta: float) -> void:
	if Player.pet == "":
		if _pet: _pet.visible = false
		return
	if _pet == null:
		_pet = _sprite("res://assets/town/pet_cat.png", _player.position)
		_pet.scale = Vector2(0.9, 0.9)
	if Player.pet != _pet_kind:
		_pet_kind = Player.pet
		_pet.texture = _tex("res://assets/town/pet_%s.png" % _pet_kind)
	_pet.visible = true
	# 플레이어 뒤를 졸졸 따라옴
	var side := 44.0 if _player.flip_h else -44.0
	var tgt := _player.position + Vector2(side, 26)
	_pet.position = _pet.position.lerp(tgt, clampf(delta * 5.0, 0, 1))
	_pet_t += delta * 8.0
	_pet.scale.y = 0.9 * (1.0 + sin(_pet_t) * 0.06)
	_pet.flip_h = _player.flip_h
	_pet.z_index = int(_pet.position.y)

func _update_npcs(delta: float) -> void:
	for d in _npcs:
		var n: Sprite2D = d.node
		var to: Vector2 = d.target - n.position
		if to.length() < 8.0:
			d.wait -= delta
			if d.wait <= 0.0:
				d.target = n.position + Vector2(randf_range(-200, 200), randf_range(-200, 200))
				d.target.x = clampf(d.target.x, 440, 1160); d.target.y = clampf(d.target.y, 540, 1080)
				d.wait = randf_range(1.0, 3.0)
		else:
			n.position += to.normalized() * 70.0 * delta
			if abs(to.x) > 1.0: n.flip_h = to.x < 0
		n.z_index = int(n.position.y)

func _update_near() -> void:
	var best := ENTER_RADIUS
	var lbl := ""; var act := ""
	for b in BUILDINGS:
		var dd: float = _player.position.distance_to(b.pos)
		if dd < best:
			best = dd; lbl = b.label; act = b.action
	if act != _near:
		_near = act
		near_changed.emit(lbl, act)

# ---- 밤낮 ----
func _on_day(_d: int) -> void:
	_update_daynight()

func _update_daynight() -> void:
	if _tint == null:
		return
	var night := false
	var base: Color
	match Economy.day % 4:
		0: base = Color(1.0, 0.98, 0.92)    # 아침
		1: base = Color(1.0, 1.0, 1.0)      # 한낮
		2: base = Color(1.0, 0.82, 0.66)    # 노을
		_: base = Color(0.55, 0.6, 0.85); night = true   # 밤
	# 계절 색감을 곱해 마을 전체 분위기를 입힌다(가을 따뜻하게·겨울 차갑게).
	var st := _season_tint()
	_tint.color = Color(base.r * st.r, base.g * st.g, base.b * st.b)
	_refresh_ambient_emit()

## 계절별 전반적 색감(곱연산). 1.0 기준에서 살짝만 틀어 자연스럽게.
func _season_tint() -> Color:
	match Economy.season():
		0: return Color(1.0, 0.99, 0.97)   # 봄: 포근한 화이트
		1: return Color(1.0, 1.0, 0.96)    # 여름: 쨍한 햇살
		2: return Color(1.0, 0.90, 0.78)   # 가을: 따뜻한 단풍빛
		_: return Color(0.88, 0.93, 1.0)   # 겨울: 서늘한 푸른빛

# ---- 계절 ----
## 계절에 맞춰 분위기 파티클 색/종류를 바꾼다(봄 벚꽃·여름 잎·가을 낙엽·겨울 눈).
func _apply_season(s: int) -> void:
	if _petals == null:
		return
	match s:
		0: _petals.color = Color(1, 1, 1, 0.95)         # 봄: 벚꽃잎 본연
		1: _petals.color = Color(0.55, 0.85, 0.45, 0.8) # 여름: 푸른 잎
		2: _petals.color = Color(0.95, 0.55, 0.2, 0.95) # 가을: 낙엽
		3: _petals.color = Color(1, 1, 1, 0.0)          # 겨울: 꽃잎 없음(눈)
	_refresh_ambient_emit()

func _on_season(s: int) -> void:
	_apply_season(s)
	_update_daynight()   # 계절 색감 즉시 반영

## 밤낮·날씨·계절을 종합해 어떤 파티클이 나올지 결정.
func _refresh_ambient_emit() -> void:
	var night := Economy.day % 4 == 3
	var winter := Economy.season() == 3
	if _rain: _rain.emitting = _weather == "rain"
	if _snow: _snow.emitting = _weather == "snow" or (winter and _weather == "clear")
	if _fireflies: _fireflies.emitting = night
	# 꽃잎/잎/낙엽은 맑은 낮·겨울이 아닐 때만
	if _petals: _petals.emitting = (not night) and (not winter) and _weather == "clear"
