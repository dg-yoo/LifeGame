extends Control
## 게임 메인 UI 컨트롤러. 코드 기반으로 상단바 + 화면 + 하단 탭을 구성한다.
## 각 탭은 build_* 함수가 content를 다시 그리는 방식(데이터가 작아 단순 재구성).

const TABS := [
	{"icon": "🏠", "name": "마을", "fn": "build_town"},
	{"icon": "⚔️", "name": "모험", "fn": "build_adventure"},
	{"icon": "📜", "name": "의뢰", "fn": "build_quests"},
	{"icon": "💼", "name": "직업", "fn": "build_jobs"},
	{"icon": "📈", "name": "시장", "fn": "build_market"},
	{"icon": "🎒", "name": "가방", "fn": "build_inventory"},
	{"icon": "📖", "name": "도감", "fn": "build_codex"},
	{"icon": "⚙️", "name": "시스템", "fn": "build_system"},
]

# 부동산(부동산 투자) — 보유 시 매일 임대 수익.
const PROPERTIES := [
	{"id": "shack",   "name": "오두막",     "cost": 2000,    "income": 12},
	{"id": "cottage", "name": "농가 주택",  "cost": 9000,    "income": 60},
	{"id": "house",   "name": "마을 저택",  "cost": 35000,   "income": 260},
	{"id": "shop",    "name": "상가 건물",  "cost": 120000,  "income": 950},
	{"id": "manor",   "name": "영지 장원",  "cost": 600000,  "income": 5200},
	{"id": "castle",  "name": "성채",       "cost": 4000000, "income": 38000},
]

var content: VBoxContainer
var tab_buttons: Array[Button] = []
var current_tab: int = 0
var _toast: Label
var _modal_open: bool = false
var _content_margin: MarginContainer
var _scroll: ScrollContainer
var _town_vpc: SubViewportContainer
var _town: Node2D
var _joystick: Control
var _enter_btn: Button
var _near_action := ""
var _tab_badges: Array = []

# 잡화점 판매 품목(골드로 직접 구매). rank=해금 작위
const SHOP_STOCK := [
	{"id": "potion_small", "rank": 0}, {"id": "potion_big", "rank": 0}, {"id": "mana_potion", "rank": 0},
	{"id": "bread", "rank": 0}, {"id": "wooden_sword", "rank": 0}, {"id": "wooden_shield", "rank": 0},
	{"id": "cloth_armor", "rank": 0}, {"id": "iron_sword", "rank": 1}, {"id": "iron_shield", "rank": 1},
	{"id": "leather_armor", "rank": 1}, {"id": "potion_mega", "rank": 4}, {"id": "plate_armor", "rank": 4},
]

# 사냥터(지역). rank=해금 작위, pool=등장 몬스터 id
const REGIONS := [
	{"name": "마을 근교", "icon": "🌳", "rank": 0, "pool": ["slime", "rat", "bat", "bee", "goblin", "wolf", "fox"]},
	{"name": "깊은 숲",   "icon": "🌲", "rank": 1, "pool": ["boar", "spider", "mushroom", "wolf", "treant", "fox"]},
	{"name": "어둠 동굴", "icon": "🕳️", "rank": 3, "pool": ["skeleton", "imp", "ghoul", "wraith", "golem", "scorpion", "crystal_golem"]},
	{"name": "설산",     "icon": "🏔️", "rank": 6, "pool": ["yeti", "harpy", "troll", "manticore", "ice_wolf"]},
	{"name": "마계 입구", "icon": "🔥", "rank": 9, "pool": ["chimera", "manticore", "wraith", "imp", "lava_imp"]},
]

# 월드맵: 자유롭게 여행하며 사냥/채집/탐험하는 지역들. gather=채집 가능 재료.
const WORLD := [
	{"id": "outskirts", "name": "마을 근교", "icon": "🌳", "rank": 0,
	 "lore": "완만한 들판과 풀숲. 모험의 첫걸음.",
	 "pool": ["slime", "rat", "bat", "bee", "goblin", "wolf", "fox"],
	 "gather": ["wheat", "herb", "tomato", "carrot"]},
	{"id": "forest", "name": "깊은 숲", "icon": "🌲", "rank": 1,
	 "lore": "햇빛이 스미는 울창한 숲. 약초와 열매가 풍부.",
	 "pool": ["boar", "spider", "mushroom", "wolf", "treant", "fox"],
	 "gather": ["herb", "grape", "leather", "corn"]},
	{"id": "cave", "name": "어둠 동굴", "icon": "🕳️", "rank": 3,
	 "lore": "광물이 잠든 깊고 어두운 동굴.",
	 "pool": ["skeleton", "imp", "ghoul", "wraith", "golem", "scorpion", "crystal_golem"],
	 "gather": ["iron_ore", "coal", "silver_ore"]},
	{"id": "snow", "name": "설산", "icon": "🏔️", "rank": 6,
	 "lore": "눈보라가 휘몰아치는 험준한 봉우리.",
	 "pool": ["yeti", "harpy", "troll", "manticore", "ice_wolf"],
	 "gather": ["silver_ore", "gemstone", "leather"]},
	{"id": "hell", "name": "마계 입구", "icon": "🔥", "rank": 9,
	 "lore": "붉은 균열 너머, 마기가 흐르는 땅.",
	 "pool": ["chimera", "manticore", "wraith", "imp", "lava_imp"],
	 "gather": ["magic_dust", "gemstone", "ancient_rune"]},
]

# 작위 승급 시 보여줄 서사(평민→…→신)
const TITLE_STORY := {
	"freeman":  "자유의 몸이 되었습니다. 작은 땅 한 켠에서 당신의 이야기가 시작됩니다.",
	"knight":   "기사 서임! 검을 든 당신의 이름이 마을 너머로 퍼지기 시작합니다. ⚔️",
	"baron":    "남작이 되어 첫 영지를 하사받았습니다. 이제 마을을 직접 다스릴 수 있습니다. 🏘️",
	"count":    "백작의 관을 쓰셨습니다. 여러 마을이 당신의 깃발 아래 모입니다.",
	"duke":     "공작 — 왕국의 기둥. 당신의 한마디가 곧 법이 됩니다.",
	"king":     "마침내 왕좌에! 👑 한 나라가 당신을 우러러봅니다.",
	"emperor":  "황제 즉위! 대륙이 당신의 발아래 통일되었습니다. 🏛️",
	"demigod":  "인간의 경지를 넘어 반신(半神)에 이르렀습니다. 세계가 진동합니다. ✨",
	"god":      "신의 권좌에 오르셨습니다. 🌌 당신의 의지가 곧 세상의 섭리입니다. 전설은 영원하리라.",
}
# 챕터 목표: 작위 구간별로 묶은 큰 줄거리 + 구체적 목표 체크리스트.
# metric은 _chapter_metric()에서 현재값을 계산한다. 안내용(달성 시 ✅ 표시).
const CHAPTERS := [
	{"name": "시골 마을의 새 삶", "max_rank": 2,
	 "story": "낯선 마을에 도착한 당신. 작은 일부터 시작해 이름을 알려보세요.",
	 "goals": [
		{"t": "몬스터 5종 발견", "metric": "codex", "n": 5},
		{"t": "몬스터 10마리 처치", "metric": "monsters_killed", "n": 10},
		{"t": "명성 10 달성", "metric": "fame", "n": 10}]},
	{"name": "기사의 길", "max_rank": 4,
	 "story": "검을 들 자격을 증명할 때. 수련과 모험으로 기사가 되어보세요.",
	 "goals": [
		{"t": "직업 숙련도 30", "metric": "proficiency", "n": 30},
		{"t": "던전 1회 클리어", "metric": "dungeons_cleared", "n": 1},
		{"t": "명성 30 달성", "metric": "fame", "n": 30}]},
	{"name": "귀족의 품격", "max_rank": 8,
	 "story": "영지를 다스리는 귀족으로서 마을을 키우고 동료를 들이세요.",
	 "goals": [
		{"t": "펫 입양하기", "metric": "pet", "n": 1},
		{"t": "장비 강화 +3", "metric": "enhance", "n": 3},
		{"t": "네임드 몬스터 처치", "metric": "named_killed", "n": 1},
		{"t": "명성 100 달성", "metric": "fame", "n": 100}]},
	{"name": "대귀족의 위엄", "max_rank": 11,
	 "story": "왕국의 기둥으로서 부와 명예를 두루 갖추세요.",
	 "goals": [
		{"t": "몬스터 20종 발견", "metric": "codex", "n": 20},
		{"t": "아레나 3승", "metric": "arena_wins", "n": 3},
		{"t": "골드 50,000 보유", "metric": "gold", "n": 50000}]},
	{"name": "왕가의 혈통", "max_rank": 14,
	 "story": "한 나라를 짊어질 왕으로서 진정한 강함을 증명하세요.",
	 "goals": [
		{"t": "던전 10회 클리어", "metric": "dungeons_cleared", "n": 10},
		{"t": "직업 숙련도 100", "metric": "proficiency", "n": 100},
		{"t": "명성 1,000 달성", "metric": "fame", "n": 1000}]},
	{"name": "제국의 황제", "max_rank": 16,
	 "story": "대륙을 통일한 황제. 전설의 적들을 토벌하세요.",
	 "goals": [
		{"t": "네임드 10마리 처치", "metric": "named_killed", "n": 10},
		{"t": "장비 강화 +7", "metric": "enhance", "n": 7},
		{"t": "명성 5,000 달성", "metric": "fame", "n": 5000}]},
	{"name": "신화의 영역", "max_rank": 99,
	 "story": "인간을 초월한 존재로서, 세상의 모든 것을 손에 넣으세요.",
	 "goals": [
		{"t": "몬스터 30종 발견", "metric": "codex", "n": 30},
		{"t": "몬스터 1,000마리 처치", "metric": "monsters_killed", "n": 1000},
		{"t": "명성 20,000 달성", "metric": "fame", "n": 20000}]},
]
# 계절이 바뀔 때 열리는 축제(코지 장르의 시즌 이벤트). 선택지 보상은 소소하게.
const FESTIVALS := [
	{"title": "🌸 봄 꽃축제", "desc": "마을 광장에 벚꽃이 흩날립니다. 축제를 즐겨볼까요?",
	 "choices": [
		{"text": "꽃 구경하기", "fame": 20, "msg": "봄 정취에 마을 사람들과 어울렸어요. 🌸"},
		{"text": "꽃 선물 받기", "item": "wheat", "qty": 3, "gold": 200, "msg": "이장님이 씨앗과 용돈을 주셨어요!"}]},
	{"title": "🌻 여름 바다축제", "desc": "무더운 여름, 바닷가에서 축제가 열렸어요!",
	 "choices": [
		{"text": "낚시 대회 참가", "gold": 500, "msg": "월척을 낚아 상금을 받았어요! 🎣"},
		{"text": "수박 나눠먹기", "item": "bread", "qty": 3, "fame": 10, "msg": "시원한 수박을 나누며 인기를 얻었어요. 🍉"}]},
	{"title": "🍂 가을 추수감사제", "desc": "풍성한 수확의 계절, 마을 잔치가 벌어집니다.",
	 "choices": [
		{"text": "추수 돕기", "gold": 400, "fame": 15, "msg": "땀 흘려 일한 보람! 골드와 명성을 얻었어요."},
		{"text": "잔치 즐기기", "item": "potion_small", "qty": 2, "msg": "맛있는 음식과 물약을 챙겼어요. 🥧"}]},
	{"title": "❄️ 겨울 눈꽃축제", "desc": "함박눈 내리는 마을, 따뜻한 겨울 축제예요.",
	 "choices": [
		{"text": "눈싸움 한판!", "fame": 20, "msg": "신나게 뛰놀며 마을의 인기인이 됐어요! ⛄"},
		{"text": "따뜻한 차 한 잔", "gold": 300, "sp": 1, "msg": "난롯가에서 쉬며 영감을 얻었어요. ☕"}]},
]
const MAX_CONTENT_WIDTH := 760   # 폴더블 펼침 화면 등에서 컬럼 최대 폭

# 화면별 임시 상태
var _dungeons: Array = []

func _ready() -> void:
	_setup_theme()
	_build_layout()

## 귀여운 한글 폰트(Jua) + 컬러 이모지 폰트 폴백을 전 UI에 적용(모든 기기 동일 렌더).
func _setup_theme() -> void:
	var jua = load("res://assets/fonts/Jua-Regular.ttf")
	var emoji = load("res://assets/fonts/NotoColorEmoji.ttf")
	if jua == null:
		return
	jua = jua.duplicate()
	if emoji != null:
		jua.fallbacks = [emoji]
	var th := Theme.new()
	th.default_font = jua
	th.default_font_size = 20
	theme = th
	Events.player_changed.connect(_on_state_changed)
	Events.inventory_changed.connect(_on_state_changed)
	Events.market_updated.connect(_on_state_changed)
	Events.quests_changed.connect(_on_state_changed)
	Events.stats_changed.connect(_on_state_changed)
	Events.pass_changed.connect(_update_badges)
	Events.fame_changed.connect(_on_fame_changed)
	Events.gold_changed.connect(_on_gold_changed)
	Events.toast.connect(_show_toast)
	Events.day_passed.connect(_on_day)
	Events.season_changed.connect(_on_season_changed)
	Events.title_changed.connect(_on_title_changed)
	Events.player_changed.connect(_update_badges)
	Events.quests_changed.connect(_update_badges)
	Events.app_resumed.connect(_on_app_resumed)
	_switch_tab(0)
	if "selftest" in OS.get_cmdline_user_args():
		if SaveManager.has_save("main"):
			SaveManager.load_game("main")
		call_deferred("_selftest")
	elif "shots" in OS.get_cmdline_user_args():
		call_deferred("_screenshots")
	elif "soak" in OS.get_cmdline_user_args():
		call_deferred("_soak")
	elif "balance" in OS.get_cmdline_user_args():
		call_deferred("_balance")
	else:
		_show_start_screen()

## 마을 맵을 장시간 구동하며 런타임 안정성 점검(개발용).
func _soak() -> void:
	Player.reset_new_game(); QuestManager._fill_all()
	Player.pet = "dog"; Player.decor = 6
	if _town:
		for i in 6: _town._place_decor(i)
	_switch_tab(0)
	# 여러 게임일 경과(밤낮/날씨 전환 트리거) + 조이스틱 이동 시뮬
	for t in 80:
		if _town and _town.has_method("set_move_dir"):
			_town.set_move_dir(Vector2(sin(t * 0.4), cos(t * 0.3)))
		Economy.advance_day()
		await get_tree().create_timer(0.15).timeout
	print("=== SOAK OK (day=%d) ===" % Economy.day)
	get_tree().quit()

## 진행 밸런스 시뮬레이션: 신규 캐릭터를 자동으로 키우며 난이도/경제 곡선을 출력(개발용).
func _balance() -> void:
	Player.reset_new_game()
	print("=== BALANCE START ===")
	print("  round | 작위 | 전투력 | 골드 | 명성 | 단일전투 승률%")
	for rnd in 30:
		# SP를 현재 직업 스킬에 투자
		for s in Database.job(Player.current_job).get("skills", []):
			var sid: String = s.id
			var guard := 0
			while Player.skill_unlocked(sid) and Player.skill_points >= Player.skill_cost(sid) and guard < 50:
				if not Player.upgrade_skill(sid):
					break
				guard += 1
		_auto_equip()
		# 자동 사냥 25회(골드/명성/SP/전리품 축적)
		var skills := Combat.available_skills()
		for i in 25:
			Player.hp = Player.max_hp(); Player.mp = Player.max_mp()
			var b := Combat.new(Database.random_monster("normal"))
			var g := 0
			while not b.finished and g < 300:
				if not skills.is_empty() and g % 2 == 0 and Player.mp >= 12:
					b.use_skill(skills[0])
				else:
					b.player_action("attack")
				g += 1
		for d in 4:
			Economy.advance_day()
		if Player.can_promote():
			Player.promote()
		if rnd % 3 == 0:
			print("  r%2d | %s | CP %5.0f | %10s G | fame %8d | win %.0f%%" % [
				rnd, Player.title_name(), Player.combat_power(),
				UiKit.fmt_gold(Player.gold), Player.fame, _sim_winrate(20) * 100.0])
	print("=== BALANCE OK ===")
	get_tree().quit()

## 회복 없이 단일 전투를 N회 치러 per-fight 승률을 측정(난이도 지표).
func _sim_winrate(trials: int) -> float:
	var skills := Combat.available_skills()
	var w := 0
	for i in trials:
		Player.hp = Player.max_hp(); Player.mp = Player.max_mp()
		var b := Combat.new(Database.random_monster("normal"))
		var g := 0
		while not b.finished and g < 300:
			if not skills.is_empty() and g % 2 == 0 and Player.mp >= 12:
				b.use_skill(skills[0])
			else:
				b.player_action("attack")
			g += 1
		if b.player_won:
			w += 1
	return float(w) / float(max(1, trials))

## 개발용: 각 화면을 렌더링해 PNG로 저장(미리보기용).
func _screenshots() -> void:
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	# 샘플 상태 세팅(화면이 풍성하게 보이도록)
	Player.add_gold(50000); Player.add_fame(8000); Player.add_skill_points(40)
	Player.add_item("iron_sword", 1); Player.equip("iron_sword")
	Player.add_item("iron_shield", 1); Player.equip("iron_shield")
	Player.add_item("leather_armor", 1); Player.equip("leather_armor")
	Player.add_item("potion_small", 5); Player.add_item("iron_ore", 30)
	Player.add_item("mythril", 8); Player.add_item("herb", 20); Player.add_item("magic_dust", 12)
	Player.upgrade_skill("kn_slash"); Player.upgrade_skill("kn_guard"); Player.upgrade_skill("kn_crit")
	Player.enhance_equip("weapon"); Player.enchant_equip("weapon")
	for mid in ["slime", "goblin", "wolf", "orc", "skeleton", "golem", "harpy", "troll", "named_lich", "boss_minotaur"]:
		Events.monster_encountered.emit(mid)
	Player.title_rank = 10; Player._recompute_pools()
	Player.pet = "cat"; Player.decor = 8
	if _town:
		_town._on_title("")  # 스토리 없이 영주성 비주얼만 갱신
		for i in 8: _town._place_decor(i)
	var shots := [[0, "town"], [1, "adventure"], [2, "quests"], [3, "jobs"], [4, "market"], [5, "inventory"], [6, "codex"], [7, "system"]]
	for s in shots:
		_switch_tab(s[0])
		await _await_frames(3)
		_save_shot("%s/%02d_%s.png" % [dir, s[0], s[1]])
	# 계절별 마을 비주얼(가을 단풍빛·겨울 푸른빛) 확인용
	for sd in [[33, "autumn"], [49, "winter"]]:
		Economy.day = int(sd[0])
		Events.season_changed.emit(Economy.season())
		Events.day_passed.emit(Economy.day)
		_switch_tab(0)
		await _await_frames(4)
		_save_shot("%s/09_town_%s.png" % [dir, sd[1]])
	Economy.day = 0
	# 전투 화면 (보스로 — 배지/연출 확인)
	_start_combat(Database.monster("boss_minotaur"))
	await _await_frames(4)
	_save_shot("%s/08_combat.png" % dir)
	print("SHOTS DONE: ", dir)
	get_tree().quit()

func _await_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

func _save_shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("  shot: ", path)

## 개발용 자가 점검: 주요 코드 경로를 한 번씩 실행해 런타임 오류를 잡는다.
func _selftest() -> void:
	print("=== SELFTEST START ===")
	for t in TABS:
		_clear(content); call(t.fn)
		print("  tab ok: ", t.name)
	Player.add_gold(100000); Player.add_skill_points(500); Player.add_fame(5000000)
	Player.add_item("iron_ore", 50); Player.add_item("coal", 50); Player.add_item("mythril", 20)
	Player.add_item("wheat", 20); Player.add_item("tomato", 20); Player.add_item("pumpkin", 20)
	Player.add_item("potion_small", 10); Player.add_item("iron_sword", 1)
	Player.add_item("magic_dust", 20)
	Player.equip("iron_sword")
	Player.enhance_equip("weapon"); Player.enhance_equip("weapon")
	Player.enchant_equip("weapon")
	print("  weapon enhance=+", Player.enhance.get("weapon", 0), " enchant=", Player.enchant.get("weapon", {}))
	# 장비 세트 효과 검증(강철 세트 3종 장착)
	var atk_before := Player.attack()
	Player.add_item("iron_shield", 1); Player.equip("iron_shield")
	Player.add_item("chain_mail", 1); Player.equip("chain_mail")
	print("  set check: ", Player.equipped_sets(), " atk %d→%d" % [atk_before, Player.attack()])
	Player.change_job("blacksmith"); _craft(Database.recipes.smithing[0]); _modal_open = false
	print("  forge ok, crafted=", Player.crafted.size())
	if not Player.crafted.is_empty(): Player.equip_crafted(int(Player.crafted[0].uid))
	print("  equip_crafted ok, weapon=", Player.equipment.get("weapon", ""), " uid=", Player.equip_uid.get("weapon", 0))
	Player.unequip("weapon"); print("  unequip→crafted back=", Player.crafted.size())
	Player.change_job("cook"); _craft(Database.recipes.cooking[0])
	Player.change_job("farmer"); _farm(Database.recipes.crops[0])
	Player.add_item("herb", 30); Player.add_item("magic_dust", 20)
	Player.change_job("alchemist"); _craft(Database.recipes.alchemy[0])
	Player.change_job("miner"); _mine()
	Player.add_item("coal", 10)
	Player.change_job("sculptor"); _craft(Database.recipes.sculpting[0])
	print("  sculptor craft ok, statues=", Player.item_count("statue_stone"))
	Player.add_item("herb", 5); Player.change_job("painter"); _craft(Database.recipes.painting[0])
	print("  painter craft ok, paintings=", Player.item_count("painting_landscape"))
	Player.add_item("statue_marble", 1); _auction_item("statue_marble"); _modal_open = false
	Player.add_item("painting_master", 1); var gm := Player.gift_masterpiece("mina", "painting_master")
	print("  auction+masterpiece gift ok, gift=", gm.get("ok", false))
	Player.change_job("knight")
	for sid in ["kn_slash", "kn_guard", "kn_crit", "kn_master", "kn_aura", "kn_force"]:
		Player.upgrade_skill(sid)
	print("  knight 검기/검강 levels: ", Player.skill_level("kn_aura"), Player.skill_level("kn_force"))
	var sp_before := Player.skill_points
	var refunded := Player.respec("knight")
	print("  respec ok: refunded %d SP (kn_aura now %d), sp %d→%d" % [refunded, Player.skill_level("kn_aura"), sp_before, Player.skill_points])
	for i in 5: Economy.advance_day()
	Economy.invest("iron_ore", 5); Economy.divest("iron_ore", 5)
	_deposit(1000); _withdraw(500)
	Player.promote()
	# 전투 자동 진행
	var battle := Combat.new(Database.random_monster("normal"))
	var skills := Combat.available_skills()
	print("  active skills in combat: ", skills.size())
	var guard := 0
	while not battle.finished and guard < 200:
		if guard % 3 == 0 and not skills.is_empty():
			battle.use_skill(skills[0])
		else:
			battle.player_action("attack")
		guard += 1
	print("  combat finished, won=", battle.player_won)
	print("  arena:"); _arena_fight(100); _modal_open = false
	for s in [3, 5, 10, 15]:
		print("    streak %d reward: " % s, _arena_streak_reward(s) != "")
	_modal_open = false; _auto_hunt(3); _modal_open = false
	print("  auto-hunt ok")
	_start_tower(); _modal_open = false
	print("  tower ok")
	PassManager.add_points(2000)
	var claims := 0
	while PassManager.can_claim() and claims < 30:
		PassManager.claim_next(); claims += 1
	print("  season pass ok, tier=", Player.pass_tier, " cycle=", Player.pass_cycle, " claims=", claims)
	Player.spin_last = ""; var sp := Player.claim_spin()
	print("  spin ok: ", sp.get("ok", false), " ", sp.get("label", ""))
	_ensure_bounties(); _ensure_shop()
	print("  bounties=", _bounties.size(), " shop offers=", _shop_offers.size())
	if not _bounties.is_empty(): _hunt_bounty(_bounties[0]); _modal_open = false
	if not _shop_offers.is_empty(): _buy_offer(_shop_offers[0])
	print("  bounty/shop buy ok")
	_visit_loc(WORLD[1]); _forage(WORLD[1]); _modal_open = false
	_explore(WORLD[0]); _modal_open = false
	_auto_equip()
	print("  world/forage/explore/auto-equip ok, visited=", Player.visited_locs.size())
	# 사업/운영권
	var vid0: String = Ventures.catalog()[0].id
	Ventures.buy(vid0); Ventures.hire(vid0, 1); Ventures.upgrade(vid0)
	Ventures.process_days(5)
	Ventures.toggle_auto_sell(vid0); Ventures.process_days(2); Ventures.collect(vid0)
	print("  ventures ok, owns=", Ventures.owns(vid0), " income~", Ventures.daily_income_estimate(vid0))
	for ev in Database.events:
		_apply_event_choice(ev.choices[0]); _modal_open = false
	print("  events ok: ", Database.events.size())
	# 퀘스트 진행/수령
	for i in 12:
		Events.monster_defeated.emit("slime", false)
		Events.crop_harvested.emit("wheat", 1)
		Events.item_crafted.emit("bread")
	var claimed := 0
	for i in QuestManager.active.size():
		if QuestManager.claim(i): claimed += 1
	print("  quests claimed: ", claimed)
	var dr := Player.claim_daily()
	print("  daily claimed gold=", int(dr.get("gold", 0)))
	_on_title_changed("knight"); _modal_open = false
	print("  fmt: ", UiKit.fmt_gold(49450), " ", UiKit.fmt_gold(123456789), " ", UiKit.fmt_gold(9500000000000))
	_update_badges()
	Player.reset_new_game(); QuestManager._fill_all()
	print("  new game reset ok, items=", Player.inventory.size())
	# 밸런스 점검: 새 캐릭터(나무검만)가 마을 근교에서 회복 없이 얼마나 이기나
	Player.reset_new_game()
	if Player.item_count("wooden_sword") > 0: Player.equip("wooden_sword")
	var bw := 0
	var pool := ["slime", "rat", "bat", "bee", "goblin", "wolf"]
	for i in 15:
		var bb := Combat.new(Database.monster(pool[i % pool.size()]))
		var g3 := 0
		while not bb.finished and g3 < 400:
			bb.player_action("attack"); g3 += 1
		if bb.player_won: bw += 1
		else: Player.hp = Player.max_hp()
	print("  balance fresh wins=%d/15 (cp=%.0f)" % [bw, Player.combat_power()])
	# 세이브 라운드트립 무결성 검증(필드 누락 회귀 방지)
	var before := {"gold": Player.gold, "crafted": Player.crafted.size(), "ventures": Player.ventures.size(),
		"tower": Player.tower_floor, "arena": Player.arena_best, "locs": Player.visited_locs.size(),
		"title": Player.title_rank, "skills": Player.skill_levels.size(),
		"pass_tier": Player.pass_tier, "pass_cycle": Player.pass_cycle}
	SaveManager.save_game("selftest"); SaveManager.load_game("selftest"); SaveManager.delete_save("selftest")
	var after := {"gold": Player.gold, "crafted": Player.crafted.size(), "ventures": Player.ventures.size(),
		"tower": Player.tower_floor, "arena": Player.arena_best, "locs": Player.visited_locs.size(),
		"title": Player.title_rank, "skills": Player.skill_levels.size(),
		"pass_tier": Player.pass_tier, "pass_cycle": Player.pass_cycle}
	var save_ok := true
	for k in before:
		if before[k] != after[k]:
			save_ok = false
			print("  ⚠️ SAVE MISMATCH %s: %s -> %s" % [k, before[k], after[k]])
	print("  save round-trip: ", "OK" if save_ok else "FAIL")
	# 손상 세이브 → 백업(.bak) 자동 복구 검증
	SaveManager.save_game("itest", true)
	SaveManager.save_game("itest", true)   # 두 번 저장 → .bak 생성
	var ipath := "user://saves/%s_itest.json" % SaveManager.account_id
	var cf := FileAccess.open(ipath, FileAccess.WRITE)
	if cf: cf.store_string("{ 손상된 JSON"); cf.close()
	var recovered := SaveManager.load_game("itest")
	print("  backup recovery: ", "OK" if recovered else "FAIL")
	SaveManager.delete_save("itest")
	# 변조/손상 값 방어 파싱 검증(음수·NaN·잘못된 타입·범위초과)
	var snap := Player.to_dict()
	Player.from_dict({"gold": -50, "fame": "xyz", "appearance": 99,
		"savings": INF, "inventory": [1, 2], "village_level": 0, "hp": 999999})
	var def_ok: bool = Player.gold >= 0 and Player.appearance <= 11 \
		and Player.inventory is Dictionary and Player.village_level >= 1 \
		and Player.hp <= Player.max_hp()
	print("  defensive parse: ", "OK" if def_ok else "FAIL")
	Player.from_dict(snap)   # 원상복구
	# 백그라운드 복귀 정산 경로 검증(크래시 회귀 방지)
	var g0 := Player.gold
	SaveManager.last_saved_unix = int(Time.get_unix_time_from_system()) - 600
	_grant_offline(true)
	print("  resume grant: ", "OK" if Player.gold >= g0 else "FAIL")
	if _town and _town.has_method("refresh_all"):
		_town.refresh_all(); print("  town refresh_all ok")
	print("=== SELFTEST OK ===")
	get_tree().quit()

# ====================================================================
#  레이아웃
# ====================================================================
var _top_gold: Label
var _top_fame: Label
var _top_title: Label
var _top_day: Label

func _build_layout() -> void:
	var root := UiKit.vbox(0)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# 상단바
	var bar := PanelContainer.new()
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = UiKit.PINK
	bar_sb.set_corner_radius_all(0)
	bar_sb.set_content_margin_all(12)
	bar.add_theme_stylebox_override("panel", bar_sb)
	var bar_v := UiKit.vbox(4)
	_top_title = UiKit.label("", 20, Color.WHITE, true)
	var row := UiKit.hbox(14)
	_top_gold = UiKit.label("", 22, Color.WHITE)
	_top_fame = UiKit.label("", 22, Color.WHITE)
	_top_day = UiKit.label("", 18, Color("#FFE6EE"))
	row.add_child(_top_gold)
	row.add_child(_top_fame)
	row.add_child(UiKit.spacer())
	row.add_child(_top_day)
	bar_v.add_child(_top_title)
	bar_v.add_child(row)
	bar.add_child(bar_v)
	root.add_child(bar)

	# 중앙 영역: 마을 맵(탭0)과 메뉴 스크롤(나머지)을 겹쳐 두고 토글
	var central := Control.new()
	central.size_flags_vertical = Control.SIZE_EXPAND_FILL
	central.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	central.clip_contents = true
	root.add_child(central)

	# 마을 맵 (SubViewport 안의 2D 월드)
	_town_vpc = SubViewportContainer.new()
	_town_vpc.stretch = true
	_town_vpc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.handle_input_locally = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_town = load("res://scripts/ui/TownMap.gd").new()
	_town.entered.connect(_on_town_entered)
	vp.add_child(_town)
	_town_vpc.add_child(vp)
	central.add_child(_town_vpc)

	# 콘텐츠(스크롤) — 폴더블 등 넓은 화면에선 컬럼 폭을 제한해 가독성 유지
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content_margin = MarginContainer.new()
	_content_margin.add_theme_constant_override("margin_top", 12)
	_content_margin.add_theme_constant_override("margin_bottom", 12)
	_content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content = UiKit.vbox(12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_margin.add_child(content)
	scroll.add_child(_content_margin)
	central.add_child(scroll)
	_scroll = scroll

	# 가상 조이스틱(마을 맵 전용)
	_joystick = load("res://scripts/ui/Joystick.gd").new()
	_joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.position = Vector2(24, -200)
	_joystick.dir_changed.connect(func(v): if _town: _town.set_move_dir(v))
	central.add_child(_joystick)
	# 입장 버튼
	_enter_btn = UiKit.button("🚪 들어가기", UiKit.PINK, func():
		if _near_action != "": _on_town_entered(_near_action))
	_enter_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_enter_btn.offset_left = 120; _enter_btn.offset_right = -120
	_enter_btn.offset_top = -150; _enter_btn.offset_bottom = -90
	_enter_btn.visible = false
	central.add_child(_enter_btn)
	_town.near_changed.connect(_on_town_near)
	get_viewport().size_changed.connect(_apply_responsive_margins)
	call_deferred("_apply_responsive_margins")

	# 하단 탭바
	var tabbar := PanelContainer.new()
	var tb_sb := StyleBoxFlat.new()
	tb_sb.bg_color = UiKit.PURPLE_SOFT
	tb_sb.set_corner_radius_all(0)
	tb_sb.set_content_margin_all(6)
	tabbar.add_theme_stylebox_override("panel", tb_sb)
	var tb_h := UiKit.hbox(4)
	for i in TABS.size():
		var t: Dictionary = TABS[i]
		var b := Button.new()
		b.text = "%s\n%s" % [t.icon, t.name]
		b.add_theme_font_size_override("font_size", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 60)
		b.flat = true
		var idx := i
		b.pressed.connect(func(): _switch_tab(idx))
		tab_buttons.append(b)
		# 알림 배지
		var badge := Label.new()
		badge.text = "!"
		badge.add_theme_font_size_override("font_size", 18)
		badge.add_theme_color_override("font_color", Color.WHITE)
		var bsb := StyleBoxFlat.new(); bsb.bg_color = UiKit.DANGER; bsb.set_corner_radius_all(10)
		bsb.set_content_margin_all(2)
		badge.add_theme_stylebox_override("normal", bsb)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -22; badge.offset_top = 4; badge.offset_right = -4
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.visible = false
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		_tab_badges.append(badge)
		tb_h.add_child(b)
	tabbar.add_child(tb_h)
	root.add_child(tabbar)

	# 토스트
	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.add_theme_color_override("font_color", Color.WHITE)
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(0.36, 0.3, 0.42, 0.95)
	ts.set_corner_radius_all(14)
	ts.set_content_margin_all(12)
	_toast.add_theme_stylebox_override("normal", ts)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y = 90
	_toast.custom_minimum_size = Vector2(420, 0)
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)

## 넓은 화면(폴더블 펼침)에서는 좌우 여백을 키워 컬럼 폭을 제한, 좁은 화면은 14px.
func _apply_responsive_margins() -> void:
	if _content_margin == null:
		return
	var w := get_viewport().get_visible_rect().size.x
	var side := int(max(14.0, (w - MAX_CONTENT_WIDTH) / 2.0))
	_content_margin.add_theme_constant_override("margin_left", side)
	_content_margin.add_theme_constant_override("margin_right", side)

var _prev_gold := -1
var _prev_fame := -1

func _on_gold_changed(v: int) -> void:
	if _prev_gold >= 0 and v > _prev_gold and _top_gold:
		_gain_popup("+%s" % UiKit.fmt_gold(v - _prev_gold), UiKit.GOLD.darkened(0.15), _top_gold)
	_prev_gold = v
	_refresh_topbar()

func _on_fame_changed(v: int) -> void:
	if _prev_fame >= 0 and v > _prev_fame and _top_fame:
		_gain_popup("+%s" % UiKit.fmt_gold(v - _prev_fame), UiKit.PURPLE, _top_fame)
	_prev_fame = v
	_refresh_topbar()

func _gain_popup(text: String, color: Color, anchor: Control) -> void:
	var lb := UiKit.label(text, 18, color, true)
	lb.add_theme_constant_override("outline_size", 4)
	lb.add_theme_color_override("font_outline_color", Color.WHITE)
	lb.position = anchor.global_position + Vector2(0, 28)
	lb.z_index = 100
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lb)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(lb, "position:y", lb.position.y + 26, 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_property(lb, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(lb.queue_free)

func _refresh_topbar() -> void:
	var flair := "✨" if Player.title_rank >= 15 else "👤"
	_top_title.text = "%s  ·  %s %s" % [SaveManager.account_name, Player.title_name(), flair]
	_top_gold.text = "💰 %s" % UiKit.fmt_gold(Player.gold)
	_top_fame.text = "⭐ %s" % UiKit.fmt_gold(Player.fame)
	var trend := Economy.current_trend_info()
	_top_day.text = "%s%s · %d일\n%s" % [Economy.season_icon(), Economy.season_name(), Economy.day, trend.get("name", "")]

func _switch_tab(i: int) -> void:
	current_tab = i
	for j in tab_buttons.size():
		tab_buttons[j].modulate = Color.WHITE if j == i else Color(1, 1, 1, 0.55)
	_rebuild()

var _back_exit_armed := false

## 안드로이드 뒤로가기: 즉시 종료 대신 단계적 네비게이션(멀티태스킹 친화).
## 모달 열림 → 무시(닫기 버튼 사용) / 다른 탭 → 마을로 / 마을 → 한 번 더 눌러 종료.
## 포커스 상실(분할화면/멀티윈도우 등 진짜 멀티태스킹) 시 프레임을 낮춰 배터리 절약.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_handle_back()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			Engine.max_fps = 20
		NOTIFICATION_APPLICATION_FOCUS_IN:
			Engine.max_fps = 60

func _handle_back() -> void:
	if _modal_open:
		return
	if current_tab != 0:
		_switch_tab(0)
		return
	if _back_exit_armed:
		SaveManager.save_game("main", true)
		get_tree().quit()
		return
	_back_exit_armed = true
	Events.toast.emit("한 번 더 누르면 종료합니다 👋")
	get_tree().create_timer(2.0).timeout.connect(func(): _back_exit_armed = false)

func _rebuild() -> void:
	if _modal_open or content == null or _top_title == null:
		return
	_refresh_topbar()
	# 탭0은 실제 마을 맵 — 메뉴 스크롤 대신 맵을 표시(재빌드 안 함)
	var is_town := current_tab == 0
	if _town_vpc: _town_vpc.visible = is_town
	if _scroll: _scroll.visible = not is_town
	if _joystick: _joystick.visible = is_town
	if _enter_btn: _enter_btn.visible = is_town and _near_action != ""
	if is_town:
		return
	_clear(content)
	call(TABS[current_tab].fn)
	# 부드러운 페이드인
	content.modulate.a = 0.0
	create_tween().tween_property(content, "modulate:a", 1.0, 0.15)

func _on_title_changed(title_id: String) -> void:
	SfxManager.play("fanfare")
	var story: String = TITLE_STORY.get(title_id, "")
	if story == "":
		return
	var t := Database.title_by_rank(Player.title_rank)
	_show_dialog("👑 %s" % t.get("name", ""), story, "영광입니다!")

func _update_badges(_a = null) -> void:
	if _tab_badges.is_empty():
		return
	# 의뢰: 완료&미수령
	var quest_ready := false
	for e in QuestManager.active:
		if QuestManager.is_done(e) and not e.get("claimed", false):
			quest_ready = true; break
	var flags := {
		2: quest_ready,
		3: Player.skill_points > 0,
		7: Player.daily_available() or Player.can_promote() or PassManager.can_claim() or Player.spin_available(),
	}
	for i in _tab_badges.size():
		_tab_badges[i].visible = flags.get(i, false)

func _daily_income() -> int:
	var inc := 10 * Player.village_level
	for pid in Player.properties:
		for p in PROPERTIES:
			if p.id == pid:
				inc += int(p.income)
	return int(inc * Player.title_perk("income"))

## 백그라운드 복귀 — 자리 비운 시간만큼 정산. 짧으면 조용히, 길면 안내.
func _on_app_resumed(elapsed: int) -> void:
	# 5분 미만(데스크톱 알트탭/짧은 전환)은 무시
	if elapsed < 300:
		return
	_grant_offline(true)

## 접속하지 않은 시간만큼 마을 수입을 정산.
## from_resume=true면 짧은 공백은 토스트로, 긴 공백만 모달로 안내(복귀 흐름 방해 최소화).
func _grant_offline(from_resume: bool = false) -> void:
	if SaveManager.last_saved_unix <= 0:
		return
	var elapsed := int(Time.get_unix_time_from_system()) - SaveManager.last_saved_unix
	if elapsed < 120:
		return
	var capped: float = min(float(elapsed), 8.0 * 3600.0)   # 최대 8시간
	var game_days := capped / Economy.DAY_SECONDS
	var gold := int(_daily_income() * game_days)
	# 사업(운영권) 자동 생산/판매도 그동안 정산
	var biz := Ventures.process_days(int(game_days))
	gold += biz
	# 정산했으니 기준 시각을 현재로 리셋(복귀 시 중복 지급 방지)
	SaveManager.last_saved_unix = int(Time.get_unix_time_from_system())
	if gold <= 0 and biz <= 0:
		return
	Player.add_gold(gold - biz)  # biz는 process_days에서 이미 지급됨
	var extra := "\n🏪 사업 수입 +%sG" % UiKit.fmt_gold(biz) if biz > 0 else ""
	# 자리 비운 사이 다 자란 텃밭 작물 안내(수확 잊지 않도록)
	var ready := Player.crops_ready_count()
	if ready > 0:
		extra += "\n🌾 수확 준비된 텃밭 %d칸" % ready
	# 복귀 + 30분 미만이면 모달 없이 토스트로만 알림
	if from_resume and elapsed < 1800:
		var crop_msg := " · 🌾%d칸 수확 가능" % ready if ready > 0 else ""
		Events.toast.emit("🌙 자리 비운 동안 +%sG%s" % [UiKit.fmt_gold(gold), crop_msg])
		return
	_show_dialog("🌙 오프라인 보상",
		"자리를 비운 %.1f시간 동안\n마을과 사업이 운영되어 수입이 쌓였어요!\n\n💰 +%sG%s" % [
			elapsed / 3600.0, UiKit.fmt_gold(gold), extra],
		"받기 ✨")

func _on_town_near(label: String, action: String) -> void:
	_near_action = action
	if _enter_btn:
		_enter_btn.visible = (current_tab == 0 and action != "")
		if action != "":
			_enter_btn.text = "🚪 %s 들어가기" % label

func _on_town_entered(action: String) -> void:
	if action == "rest":
		Player.hp = Player.max_hp(); Player.mp = Player.max_mp()
		Player._recompute_pools(); Events.player_changed.emit()
		Events.toast.emit("⛲ 분수에서 쉬었습니다. 체력·마나 회복!")
		SfxManager.play("heal")
	elif action == "fish":
		_go_fishing()
	elif action == "world":
		_open_world_map()
	elif action.begins_with("tab:"):
		_switch_tab(int(action.split(":")[1]))

## 낚시 — 한가로운 무료 활동(스트레스 없이 소소한 보상).
func _go_fishing() -> void:
	StatsManager.bump("fish_caught", 1)
	var r := randf()
	var msg := ""; SfxManager.play("ding")
	if r < 0.4:
		Player.add_item("fish", 1); msg = "🐟 생선을 낚았어요!"
	elif r < 0.6:
		Player.add_item("herb", 2); msg = "🌿 물가의 약초를 발견했어요!"
	elif r < 0.75:
		var g := randi_range(100, 500); Player.add_gold(g); msg = "💰 동전 지갑을 건졌어요! +%sG" % UiKit.fmt_gold(g)
	elif r < 0.85:
		Player.add_item("slime_jelly", 1); msg = "🫧 낡은 장화... 가 아니라 슬라임 젤리네요!"
	elif r < 0.95:
		Player.add_item("gemstone", 1); Player.add_fame(5); msg = "💠 반짝이는 보석을 낚았어요!"
	else:
		Player.add_item("magic_dust", 3); msg = "✨ 신비한 마력 가루가 떠올랐어요!"
	_show_choice("🎣 낚시", msg, [
		["한 번 더 🎣", func(): _go_fishing()],
		["그만하기", Callable()],
	])

## 여러 선택 버튼 다이얼로그(낚시 등).
func _show_choice(title_text: String, body: String, choices: Array) -> void:
	_modal_open = true
	var layer := CanvasLayer.new(); layer.layer = 18; add_child(layer)
	var dim := ColorRect.new(); dim.color = Color(0.3, 0.25, 0.36, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(dim)
	var center := CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(center)
	var panel := UiKit.panel(UiKit.CREAM); panel.custom_minimum_size = Vector2(440, 0)
	var v := UiKit.vbox(12); panel.add_child(v); center.add_child(panel)
	v.add_child(UiKit.label(title_text, 26, UiKit.PURPLE, true))
	v.add_child(UiKit.label(body, 17, UiKit.INK))
	for ch in choices:
		var cb: Callable = ch[1]
		v.add_child(UiKit.button(ch[0], UiKit.PINK, func():
			layer.queue_free(); _modal_open = false; _rebuild()
			if cb.is_valid(): cb.call()))

func _on_state_changed() -> void:
	if not _modal_open:
		_rebuild()

func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

# ====================================================================
#  공용 위젯
# ====================================================================
func _stat_bar(label_text: String, cur: int, mx: int, color: Color) -> Control:
	var v := UiKit.vbox(2)
	v.add_child(UiKit.label("%s  %d / %d" % [label_text, cur, mx], 16, UiKit.INK))
	var pb := ProgressBar.new()
	pb.max_value = max(1, mx)
	pb.value = cur
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 16)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color("#EADFF2"); bg.set_corner_radius_all(8)
	var fg := StyleBoxFlat.new(); fg.bg_color = color; fg.set_corner_radius_all(8)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	v.add_child(pb)
	return v

func _section(text: String) -> void:
	content.add_child(UiKit.title(text))

## 시설 내부 인테리어 배너(탭 상단). 들어온 듯한 분위기.
func _interior(name: String) -> void:
	var path := "res://assets/interiors/%s.png" % name
	if not ResourceLoader.exists(path):
		return
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 110)
	holder.clip_contents = true
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	holder.add_child(tr)
	content.add_child(UiKit.card(holder))

# ====================================================================
#  탭: 마을
# ====================================================================
## 탭0은 실제 마을 맵이 표시되므로 이 화면은 거의 쓰이지 않음(폴백/안내).
func build_town() -> void:
	_section("🏠 마을")
	content.add_child(UiKit.label("마을 지도에서 건물을 눌러 이동하세요!\n🏰모험가 길드 · 📜게시판 · 💼훈련소 · 🛒시장 · 📖도서관 · 🏠우리집 · 🏛️마을회관 · ⛲분수(휴식)", 16, UiKit.INK))

## 플레이어 상태 카드(스프라이트+능력치) — 가방 탭 상단에 표시.
func _player_status_card() -> Control:
	var card_h := UiKit.hbox(10)
	card_h.add_child(UiKit.sprite(Player.sprite_path(), 84))
	var v := UiKit.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_h.add_child(v)
	var job := Database.job(Player.current_job)
	v.add_child(UiKit.label("%s %s  ·  숙련도 %d" % [
		job.get("emoji", ""), job.get("name", ""), int(Player.job_proficiency.get(Player.current_job, 0))], 20, UiKit.PURPLE, true))
	v.add_child(_stat_bar("❤️ 체력", Player.hp, Player.max_hp(), UiKit.DANGER))
	v.add_child(_stat_bar("💧 마나", Player.mp, Player.max_mp(), UiKit.PURPLE))
	v.add_child(UiKit.label("⚔️공격 %d   🔮마법 %d   🛡️방어 %d   🎯치명 %.0f%%   💖회복 %d" % [
		Player.attack(), Player.magic(), Player.defense(), Player.crit_chance(), Player.heal_power()], 16, UiKit.INK))
	v.add_child(UiKit.label("💪 전투력 %s   ·   🪙 SP %d" % [
		UiKit.fmt_gold(int(Player.combat_power())), Player.skill_points], 16, UiKit.GOLD.darkened(0.2)))
	v.add_child(UiKit.label("%s%s 시즌 — %s" % [
		Economy.season_icon(), Economy.season_name(), Economy.season_bonus_text()], 14, UiKit.MINT.darkened(0.3)))
	if Player.buff_active():
		v.add_child(UiKit.label("🍲 음식 버프: 공+%d 방+%d (%d일 남음)" % [
			Player.buff_atk, Player.buff_def, Player.buff_until_day - Economy.day], 14, UiKit.MINT.darkened(0.3)))
	return UiKit.card(card_h)

func _restaurant_section() -> void:
	_section("🍽️ 레스토랑")
	var any := false
	var box := UiKit.vbox(6)
	for iid in Player.inventory.keys():
		var it := Database.item(iid)
		if it.get("type", "") in ["food", "consumable"]:
			any = true
			var row := UiKit.hbox(8)
			row.add_child(UiKit.label("%s %s x%d (HP+%d)" % [
				it.get("emoji", ""), it.get("name", ""), Player.item_count(iid), int(it.get("heal", 0))], 18))
			row.add_child(UiKit.spacer())
			var id = iid
			row.add_child(UiKit.button("먹기", UiKit.GOLD.darkened(0.1), func(): _eat(id)))
			box.add_child(row)
	if not any:
		box.add_child(UiKit.label("먹을 음식이 없습니다. 요리하거나 상점에서 구입하세요.", 16, UiKit.INK))
	content.add_child(UiKit.card(box))

func _eat(iid: String) -> void:
	var it := Database.item(iid)
	if Player.remove_item(iid, 1):
		var amt := int(it.get("heal", 0))
		var mp := int(it.get("mp", 0))
		Player.hp = min(Player.max_hp(), Player.hp + amt)
		Player.mp = min(Player.max_mp(), Player.mp + mp)
		Player._recompute_pools()
		Events.sfx.emit("heal")
		var ba := int(it.get("buff_atk", 0)); var bd := int(it.get("buff_def", 0))
		if ba > 0 or bd > 0:
			Player.apply_food_buff(ba, bd, 30)
		var msg := "%s 사용! " % it.get("name", "")
		if amt > 0: msg += "HP +%d " % amt
		if mp > 0: msg += "MP +%d " % mp
		if ba > 0 or bd > 0: msg += "(공%d/방%d 버프!)" % [ba, bd]
		Events.toast.emit(msg)
		Events.player_changed.emit()

func _village_section() -> void:
	_section("🏘️ 마을 경영")
	var v := UiKit.vbox(6)
	if Player.title_rank < 6:
		v.add_child(UiKit.label("남작(귀족) 이상이 되면 마을을 경영할 수 있습니다.\n현재 작위: %s" % Player.title_name(), 16, UiKit.INK))
	else:
		v.add_child(UiKit.label("마을 규모 Lv.%d  ·  기사 %d명  ·  동맹 마을 %d곳" % [
			Player.village_level, Player.knights, Player.allied_villages], 18, UiKit.PURPLE, true))
		var dev_cost := Player.village_level * 50000
		v.add_child(UiKit.button("🏗️ 마을 확장 (%sG)" % UiKit.fmt_gold(dev_cost), UiKit.MINT.darkened(0.1), func():
			if Player.spend_gold(dev_cost):
				Player.village_level += 1; Player.add_fame(50)
				Events.toast.emit("마을이 더 커졌습니다! 규모 Lv.%d" % Player.village_level)))
		var kn_cost := (Player.knights + 1) * 8000
		v.add_child(UiKit.button("🪖 기사 고용 (%sG)" % UiKit.fmt_gold(kn_cost), UiKit.PINK, func():
			if Player.spend_gold(kn_cost):
				Player.knights += 1
				Events.toast.emit("기사를 고용했습니다! (레이드에서 함께 싸웁니다)")))
		var ally_cost := (Player.allied_villages + 1) * 30000
		v.add_child(UiKit.button("🤝 주변 마을과 동맹 (%sG)" % UiKit.fmt_gold(ally_cost), UiKit.PURPLE, func():
			if Player.spend_gold(ally_cost):
				Player.allied_villages += 1; Player.add_fame(80)
				Events.toast.emit("새 마을과 동맹을 맺었습니다!")))
	# 마을 꾸미기(누구나, 작위 무관)
	var dcost := (Player.decor + 1) * 1500
	v.add_child(UiKit.label("🌷 마을 장식: %d개 (마을이 화사해져요)" % Player.decor, 14, UiKit.MINT.darkened(0.3)))
	v.add_child(UiKit.button("🌷 장식 추가 (%sG)" % UiKit.fmt_gold(dcost), UiKit.MINT.darkened(0.1), func():
		if Player.spend_gold(dcost):
			Player.decor += 1
			if _town and _town.has_method("add_decor"): _town.add_decor()
			Events.toast.emit("마을이 더 예뻐졌어요! 🌷")))
	content.add_child(UiKit.card(v))

# ====================================================================
#  탭: 모험
# ====================================================================
## 다음 목표(작위 승급) 가이드 — 부담 없이 방향 제시.
func _goal_card() -> Control:
	var v := UiKit.vbox(6)
	var next := Database.title_by_rank(Player.title_rank + 1)
	if next.is_empty():
		v.add_child(UiKit.label("🏆 최고의 경지 '신'에 도달했습니다! 자유롭게 즐겨보세요.", 16, UiKit.GOLD.darkened(0.2), true))
		return UiKit.card(v, Color("#FFF6E0"))
	v.add_child(UiKit.label("🎯 다음 목표: %s 작위" % next.get("name", ""), 18, UiKit.PURPLE, true))
	var need_f := int(next.fame); var need_g := int(next.cost)
	var pf := clampf(float(Player.fame) / max(1, need_f), 0, 1)
	v.add_child(_mini_bar("⭐ 명성", Player.fame, need_f, UiKit.GOLD.darkened(0.1)))
	v.add_child(_mini_bar("💰 골드", Player.gold, need_g, UiKit.MINT.darkened(0.1)))
	if Player.can_promote():
		v.add_child(UiKit.button("👑 지금 승급하기!", UiKit.PINK, func(): Player.promote()))
	else:
		v.add_child(UiKit.label("사냥·일·거래로 명성과 골드를 모아보세요!", 13, UiKit.INK))
	return UiKit.card(v)

func _mini_bar(label: String, cur: int, mx: int, col: Color) -> Control:
	var v := UiKit.vbox(2)
	v.add_child(UiKit.label("%s  %s / %s" % [label, UiKit.fmt_gold(cur), UiKit.fmt_gold(mx)], 13, UiKit.INK))
	var pb := ProgressBar.new()
	pb.max_value = max(1, mx); pb.value = min(cur, mx); pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 12)
	var fg := StyleBoxFlat.new(); fg.bg_color = col; fg.set_corner_radius_all(6)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color("#EADFF2"); bg.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("fill", fg); pb.add_theme_stylebox_override("background", bg)
	v.add_child(pb)
	return v

## 현재 작위에 해당하는 챕터(작위 구간별).
func _current_chapter() -> Dictionary:
	for c in CHAPTERS:
		if Player.title_rank <= int(c.max_rank):
			return c
	return CHAPTERS[CHAPTERS.size() - 1]

## 챕터 목표 metric의 현재값.
func _chapter_metric(metric: String) -> int:
	match metric:
		"codex": return StatsManager.discovered_monsters.size()
		"fame": return Player.fame
		"gold": return Player.gold
		"pet": return 1 if Player.pet != "" else 0
		"proficiency":
			var best := 0.0
			for j in Player.job_proficiency:
				best = max(best, float(Player.job_proficiency[j]))
			return int(best)
		"enhance":
			var best := 0
			for slot in Player.enhance:
				best = max(best, int(Player.enhance[slot]))
			return best
		_:
			return int(StatsManager.stats.get(metric, 0))

## 챕터 목표 카드 — 큰 줄거리 + 구체적 목표 체크리스트(안내용).
func _chapter_card() -> Control:
	var ch := _current_chapter()
	var idx := CHAPTERS.find(ch) + 1
	var v := UiKit.vbox(6)
	v.add_child(UiKit.label("📖 챕터 %d · %s" % [idx, ch.name], 18, UiKit.PURPLE, true))
	v.add_child(UiKit.label(ch.story, 13, UiKit.INK))
	v.add_child(UiKit.label("%s%s 시즌 보너스 — %s" % [
		Economy.season_icon(), Economy.season_name(), Economy.season_bonus_text()],
		13, UiKit.MINT.darkened(0.35), true))
	var done := 0
	for g in ch.goals:
		var cur: int = _chapter_metric(g.metric)
		var need: int = int(g.n)
		var ok: bool = cur >= need
		if ok: done += 1
		var mark := "✅" if ok else "⬜"
		var col: Color = UiKit.MINT.darkened(0.35) if ok else UiKit.INK
		var line := "%s %s  (%s/%s)" % [mark, g.t, UiKit.fmt_gold(min(cur, need)), UiKit.fmt_gold(need)]
		v.add_child(UiKit.label(line, 14, col, ok))
	if done >= ch.goals.size():
		v.add_child(UiKit.label("🎉 챕터 목표를 모두 달성했어요! 작위 승급에 도전하세요.", 13, UiKit.GOLD.darkened(0.2), true))
	return UiKit.card(v, Color("#F3EEFA"))

## 자동 반복 사냥(전투 사이 자동 회복으로 스트레스 없이).
func _auto_hunt(count: int) -> void:
	var g0 := Player.gold; var f0 := Player.fame
	var won := 0; var loot := {}
	var skills := Combat.available_skills()
	for i in count:
		Player.hp = Player.max_hp(); Player.mp = Player.max_mp()
		var b := Combat.new(Database.random_monster("normal"))
		var inv0 := Player.inventory.duplicate()
		var guard := 0
		while not b.finished and guard < 300:
			if not skills.is_empty() and guard % 2 == 0 and Player.mp >= 12:
				b.use_skill(skills[0])
			else:
				b.player_action("attack")
			guard += 1
		if b.player_won: won += 1
		# 새로 획득한 전리품 집계
		for iid in Player.inventory:
			var d: int = Player.item_count(iid) - int(inv0.get(iid, 0))
			if d > 0: loot[iid] = int(loot.get(iid, 0)) + d
	Player.hp = Player.max_hp(); Player.mp = Player.max_mp()
	var loot_txt := ""
	for iid in loot:
		loot_txt += "%s x%d  " % [Database.item(iid).get("name", iid), loot[iid]]
	if loot_txt == "": loot_txt = "(없음)"
	SfxManager.play("victory")
	_show_dialog("🔄 자동 사냥 결과",
		"%d회 사냥 — %d승 %d패\n\n💰 골드 +%s\n⭐ 명성 +%s\n📦 전리품: %s" % [
			count, won, count - won, UiKit.fmt_gold(Player.gold - g0),
			UiKit.fmt_gold(Player.fame - f0), loot_txt], "좋아!")

func build_adventure() -> void:
	_interior("guild")
	content.add_child(_chapter_card())
	content.add_child(_goal_card())
	content.add_child(UiKit.button("🗺️ 월드맵으로 여행 (자유 탐험·채집)", UiKit.MINT.darkened(0.1), func(): _open_world_map()))
	_section("🗺️ 사냥터")
	var v := UiKit.vbox(8)
	for r in REGIONS:
		var locked: bool = Player.title_rank < int(r.rank)
		var rr: Dictionary = r
		if locked:
			var lb := UiKit.button("🔒 %s  (%s 작위 필요)" % [r.name, Database.title_by_rank(int(r.rank)).get("name", "")],
				UiKit.PURPLE_SOFT.darkened(0.2), Callable())
			lb.disabled = true
			v.add_child(lb)
		else:
			v.add_child(UiKit.button("%s %s" % [r.icon, r.name], UiKit.MINT.darkened(0.1),
				func(): _region_hunt(rr.pool)))
	content.add_child(UiKit.card(v))

	_section("⚔️ 특별 토벌")
	var v2 := UiKit.vbox(8)
	v2.add_child(UiKit.button("👑 네임드 몬스터 토벌 (명성↑)", UiKit.PINK, func():
		_start_combat(Database.random_monster("named"))))
	if Player.title_rank >= 8:
		v2.add_child(UiKit.button("🐲 전설 레이드 (기사단과 함께!)", UiKit.DANGER, func():
			_start_raid()))
	content.add_child(UiKit.card(v2))

	# 현상수배 — 매일 바뀌는 고가치 토벌 대상
	_section("🎯 현상수배 (오늘의 수배범)")
	_ensure_bounties()
	var bw := UiKit.vbox(6)
	bw.add_child(UiKit.label("매일 새 수배범이 올라와요! 토벌하면 큰 현상금을 받아요.", 13, UiKit.INK))
	for b in _bounties:
		var bb: Dictionary = b
		var row := UiKit.hbox(8)
		var info := UiKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rwtxt := "💰 %sG · ⭐ %d" % [UiKit.fmt_gold(int(bb.gold)), int(bb.fame)]
		if bb.get("item", "") != "":
			rwtxt += " · 📦 %s" % Database.item(bb.item).get("name", bb.item)
		info.add_child(UiKit.label("%s %s" % [bb.mon.get("emoji", "👾"), bb.mon.get("name", "")], 16, UiKit.PURPLE, true))
		info.add_child(UiKit.label("현상금 " + rwtxt, 12, UiKit.MINT.darkened(0.3)))
		row.add_child(info)
		if bb.get("done", false):
			var db := UiKit.button("토벌 완료", UiKit.PURPLE_SOFT.darkened(0.2), Callable()); db.disabled = true
			row.add_child(db)
		else:
			row.add_child(UiKit.button("토벌", UiKit.DANGER, func(): _hunt_bounty(bb)))
		bw.add_child(UiKit.card(row))
	content.add_child(bw)

	# 도전의 탑 — 끝없이 올라가며 최고 기록에 도전(엔드게임)
	_section("🗼 도전의 탑")
	var tw := UiKit.vbox(6)
	tw.add_child(UiKit.label("한 층씩 점점 강해지는 수호자에 도전! 최고 기록: %d층" % Player.tower_floor, 15, UiKit.INK))
	tw.add_child(UiKit.button("🗼 %d층 도전하기" % (Player.tower_floor + 1), UiKit.PURPLE, func(): _start_tower()))
	content.add_child(UiKit.card(tw))

	# 자동(반복) 사냥 — 스트레스 없는 편의. 전투 사이 자동 회복.
	_section("🔄 자동 사냥")
	var av := UiKit.vbox(6)
	av.add_child(UiKit.label("버튼만 누르면 알아서 사냥하고 결과를 모아 보여줘요. (전투 사이 자동 회복)", 15, UiKit.INK))
	var arow := UiKit.hbox(6)
	arow.add_child(UiKit.button("×10", UiKit.PURPLE, func(): _auto_hunt(10)))
	arow.add_child(UiKit.button("×30", UiKit.PURPLE, func(): _auto_hunt(30)))
	arow.add_child(UiKit.button("×50", UiKit.PURPLE, func(): _auto_hunt(50)))
	av.add_child(arow)
	av.add_child(UiKit.button("🚶 마을 산책 (뜻밖의 사건?)", UiKit.GOLD.darkened(0.1), func(): _random_event()))
	content.add_child(UiKit.card(av))

	# 던전
	_section("🗺️ 던전")
	if _dungeons.is_empty():
		_dungeons = Dungeon.generate_set(4)
	var dv := UiKit.vbox(8)
	for d in _dungeons:
		var row := UiKit.hbox(8)
		var stars := "★".repeat(d.difficulty)
		var txt := "%s\n난이도 %s · %d층 · 명성 +%d" % [d.name, stars, d.floors, d.fame_reward]
		var lbl := UiKit.label(txt, 16, UiKit.INK if not d.cleared else UiKit.MINT.darkened(0.3))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var dd = d
		if d.cleared:
			row.add_child(UiKit.button("⚡ 소탕", UiKit.MINT.darkened(0.1), func(): _sweep_dungeon(dd)))
		else:
			row.add_child(UiKit.button("입장", UiKit.PURPLE, func(): _run_dungeon(dd)))
		dv.add_child(UiKit.card(row))
	dv.add_child(UiKit.button("🔄 던전 재생성", UiKit.PURPLE_SOFT.darkened(0.2), func():
		_dungeons = Dungeon.generate_set(4); _rebuild()))
	content.add_child(dv)

	# 아레나
	_arena_section()

func _arena_section() -> void:
	_section("🏟️ 아레나 (1:1)")
	var v := UiKit.vbox(6)
	v.add_child(UiKit.label("도전자와 1:1 대결! 베팅하고 이기면 2배 + 명성을 얻습니다.", 16, UiKit.INK))
	v.add_child(UiKit.label("🔥 현재 연승: %d (최고 %d) — 연승하면 보상 상자를 받아요!" % [
		Player.arena_streak, Player.arena_best], 15, UiKit.GOLD.darkened(0.2), true))
	v.add_child(UiKit.label("연승 보상: 3연승 물약 · 5연승 챔피언 장비 · 10연승 보석+거금 (이후 5연승마다)", 12, UiKit.INK))
	for bet in [100, 1000, 10000]:
		var b = bet
		v.add_child(UiKit.button("💸 %sG 베팅 대결" % UiKit.fmt_gold(b), UiKit.GOLD.darkened(0.15), func(): _arena_fight(b)))
	content.add_child(UiKit.card(v))

func _arena_fight(bet: int) -> void:
	if not Player.spend_gold(bet):
		return
	# 도전자는 약간 더 강하게(살짝 불리한 도박 — 무한 골드 방지). 연승 보상이 진짜 묘미.
	var foe := Player.combat_power() * randf_range(0.85, 1.4)
	var mine := Player.combat_power() * randf_range(0.85, 1.18)
	if mine >= foe:
		var prize := bet * 2
		Player.add_gold(prize)
		Player.add_fame(5 + int(bet / 100))
		Player.add_proficiency(Player.current_job, 1.0)
		Player.arena_streak += 1
		Player.arena_best = maxi(Player.arena_best, Player.arena_streak)
		StatsManager.record_max("arena_best", Player.arena_best)
		Events.arena_won.emit()
		var reward := _arena_streak_reward(Player.arena_streak)
		if reward != "":
			SfxManager.play("fanfare")
			_show_dialog("🏆 %d연승 달성!" % Player.arena_streak,
				"아레나 승리! +%sG, 명성 획득\n\n🎁 연승 보상: %s" % [UiKit.fmt_gold(prize), reward], "최고야!")
		else:
			_show_toast("🏆 아레나 승리! (%d연승) +%sG, 명성 획득" % [Player.arena_streak, UiKit.fmt_gold(prize)])
	else:
		var had := Player.arena_streak
		Player.arena_streak = 0
		Events.player_changed.emit()
		_show_toast("😢 아레나 패배... 베팅금을 잃고 %d연승이 끊겼어요." % had if had > 0 else "😢 아레나 패배... 베팅금을 잃었습니다.")

## 아레나 연승 마일스톤 보상(아이템 포함). 보상 설명 문자열을 반환(없으면 "").
func _arena_streak_reward(streak: int) -> String:
	if streak == 3:
		Player.add_item("potion_big", 2)
		return "🧪 큰 물약 x2"
	elif streak == 5:
		# 챔피언 장비: 랜덤 무기/방어구를 수제로 제작해 지급
		var bases := ["knight_blade", "plate_armor", "great_axe", "war_hammer"]
		var inst := Player.forge_item(bases[randi() % bases.size()])
		return "🔨 챔피언 장비 — %s\n%s" % [Player.crafted_name(inst), Player.crafted_bonus_text(inst)]
	elif streak == 10:
		Player.add_item("gemstone", 2); Player.add_gold(20000)
		return "💎 보석 x2 + 💰 20,000G"
	elif streak > 10 and streak % 5 == 0:
		var g := streak * 3000
		Player.add_gold(g); Player.add_item("mythril", 2)
		return "💰 %sG + 미스릴 x2" % UiKit.fmt_gold(g)
	return ""

func _start_raid() -> void:
	# 기사단/동맹 마을이 함께 싸워 보상이 증폭된다(연출). 패배해도 기절뿐.
	var raid := Database.random_monster("raid")
	_show_toast("기사 %d명, 동맹 마을 %d곳이 함께 출전합니다!" % [Player.knights, Player.allied_villages])
	_start_combat(raid, Callable(), Player.knights * 0.04 + Player.allied_villages * 0.06)

# 현상수배: 매일 바뀌는 고가치 토벌 대상(기존 몬스터를 강화한 수배범)
var _bounty_day: int = -1
var _bounties: Array = []
const BOUNTY_NAMES := ["붉은 송곳니", "그림자 발톱", "폭풍 칼날", "검은 송곳니", "잿빛 망령", "서리 어금니", "맹독 가시", "광란의 뿔"]

func _ensure_bounties() -> void:
	if _bounty_day == Economy.day and not _bounties.is_empty():
		return
	_bounty_day = Economy.day
	_bounties = []
	for i in 3:
		var base := Database.random_monster("normal")
		if base.is_empty():
			continue
		var m: Dictionary = base.duplicate(true)
		var nm: String = BOUNTY_NAMES[randi() % BOUNTY_NAMES.size()]
		m["name"] = "🎯 %s '%s'" % [m.get("name", "수배범"), nm]
		m["hp"] = int(m.get("hp", 30) * 1.8)
		m["atk"] = int(m.get("atk", 5) * 1.3)
		m["named"] = true   # 접두 수식 미적용 + 네임드 스케일
		var reward_gold := (300 + randi_range(0, 400)) * (1 + Player.title_rank)
		var reward_fame := 30 + 10 * Player.title_rank
		var item := ""
		if randf() < 0.5:
			item = ["gemstone", "mythril", "magic_dust", "potion_big"][randi() % 4]
		_bounties.append({"mon": m, "gold": reward_gold, "fame": reward_fame, "item": item, "done": false})

func _hunt_bounty(b: Dictionary) -> void:
	if b.get("done", false):
		return
	_start_combat(b.mon, func(won: bool):
		if won:
			b["done"] = true
			Player.add_gold(int(b.gold)); Player.add_fame(int(b.fame))
			if b.get("item", "") != "":
				Player.add_item(String(b.item), 1)
			SfxManager.play("fanfare")
			_show_dialog("🎯 현상금 획득!", "수배범을 토벌했어요!\n\n💰 +%sG · ⭐ +%d%s" % [
				UiKit.fmt_gold(int(b.gold)), int(b.fame),
				("\n📦 " + Database.item(b.item).get("name", "")) if b.get("item", "") != "" else ""], "통쾌해요!")
		else:
			_rebuild())

## 도전의 탑: 최고 돌파 층 다음 층에 도전. 이기면 기록 갱신 후 다음 층 도전 가능.
func _start_tower() -> void:
	var floor := Player.tower_floor + 1
	var base := Database.random_monster("normal").duplicate()
	var mult := 1.0 + 0.18 * floor
	base["hp"] = int(base.get("hp", 30) * mult * 1.6)
	base["atk"] = int(base.get("atk", 5) * mult)
	base["def"] = int(base.get("def", 0) * mult)
	base["name"] = "🗼 탑 %d층 수호자" % floor
	base["gold"] = [floor * 25, floor * 45]
	base["fame"] = 2 + int(floor / 2)
	base["boss"] = true   # 보스 취급(전용 BGM·수식 미적용)
	_start_combat(base, func(won: bool):
		if won:
			var newrec := floor > Player.tower_floor
			Player.tower_floor = maxi(Player.tower_floor, floor)
			StatsManager.record_max("tower_best", Player.tower_floor)
			var msg := "🗼 탑 %d층 돌파!%s\n계속 올라가 볼까요?" % [
				floor, "  🎉 최고 기록 경신!" if newrec else ""]
			_show_choice("도전의 탑", msg, [
				["⬆️ 다음 층 도전", func(): _start_tower()],
				["마을로 돌아가기", Callable()]])
		else:
			_show_toast("🗼 %d층에서 멈췄어요. 더 강해져서 다시 도전!" % floor)
			_rebuild())

# ====================================================================
#  전투 오버레이
# ====================================================================
## 클리어한 던전 즉시 소탕(자동 전투, 보상만 정산 — 편의).
func _sweep_dungeon(d) -> void:
	var g0 := Player.gold; var f0 := Player.fame
	var inv0 := Player.inventory.duplicate()
	var skills := Combat.available_skills()
	var fights: Array = d.monsters.duplicate()
	fights.append(d.boss)
	var ko := false
	for m in fights:
		Player.hp = Player.max_hp(); Player.mp = Player.max_mp()
		var b := Combat.new(m)
		var guard := 0
		while not b.finished and guard < 400:
			if not skills.is_empty() and guard % 2 == 0 and Player.mp >= 12:
				b.use_skill(skills[0])
			else:
				b.player_action("attack")
			guard += 1
		if not b.player_won:
			ko = true; break
	Player.hp = Player.max_hp(); Player.mp = Player.max_mp()
	var loot_txt := ""
	for iid in Player.inventory:
		var dq: int = Player.item_count(iid) - int(inv0.get(iid, 0))
		if dq > 0: loot_txt += "%s x%d  " % [Database.item(iid).get("name", iid), dq]
	if loot_txt == "": loot_txt = "(없음)"
	SfxManager.play("victory")
	var head := "🏰 소탕 완료!" if not ko else "😵 도중에 기절했어요"
	_show_dialog(head, "%s\n💰 +%s · ⭐ +%s\n📦 %s" % [
		d.name, UiKit.fmt_gold(Player.gold - g0), UiKit.fmt_gold(Player.fame - f0), loot_txt], "좋아!")

func _run_dungeon(d) -> void:
	var floor_idx := [0]
	var fight_next: Callable
	fight_next = func():
		if floor_idx[0] >= d.monsters.size():
			# 보스
			_start_combat(d.boss, func(won):
				if won:
					d.cleared = true
					Player.add_fame(d.fame_reward)
					Events.dungeon_cleared.emit()
					_show_toast("🏰 던전 클리어! 명성 +%d" % d.fame_reward)
				_rebuild())
			return
		var m = d.monsters[floor_idx[0]]
		floor_idx[0] += 1
		_start_combat(m, func(won):
			if won:
				fight_next.call()
			else:
				_rebuild())
	fight_next.call()

## 지역 풀에서 무작위 몬스터로 전투.
## 월드맵 여행 오버레이 — 자유롭게 지역을 골라 사냥/채집/탐험.
func _open_world_map() -> void:
	if _modal_open:
		return
	_modal_open = true
	var layer := CanvasLayer.new(); layer.layer = 17; add_child(layer)
	var dim := ColorRect.new(); dim.color = Color(0.22, 0.28, 0.36, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(dim)
	var center := CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(center)
	var panel := UiKit.panel(UiKit.CREAM); panel.custom_minimum_size = Vector2(480, 0)
	var outer := UiKit.vbox(10); panel.add_child(outer); center.add_child(panel)
	outer.add_child(UiKit.label("🗺️ 월드맵 — 어디로 떠날까요?", 24, UiKit.PURPLE, true))
	outer.add_child(UiKit.label("지역을 자유롭게 여행하며 사냥하거나 재료를 채집하세요. (발견 %d/%d)" % [
		Player.visited_locs.size(), WORLD.size()], 13, UiKit.INK))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(460, 460)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UiKit.vbox(8); list.custom_minimum_size = Vector2(452, 0)
	scroll.add_child(list); outer.add_child(scroll)
	for loc in WORLD:
		list.add_child(_world_card(loc, layer))
	outer.add_child(UiKit.button("닫기", UiKit.PURPLE_SOFT.darkened(0.25), func():
		layer.queue_free(); _modal_open = false; _rebuild()))

func _world_card(loc: Dictionary, layer: CanvasLayer) -> Control:
	var box := UiKit.vbox(6)
	var locked: bool = Player.title_rank < int(loc.rank)
	var visited: bool = loc.id in Player.visited_locs
	var title := "%s %s%s" % [loc.icon, loc.name, "  ✔" if visited else ""]
	box.add_child(UiKit.label(title, 19, UiKit.PURPLE if not locked else UiKit.INK, true))
	box.add_child(UiKit.label(loc.lore, 12, UiKit.INK))
	if locked:
		var lb := UiKit.button("🔒 %s 작위에 도달하면 갈 수 있어요" % Database.title_by_rank(int(loc.rank)).get("name", ""),
			UiKit.PURPLE_SOFT.darkened(0.2), Callable())
		lb.disabled = true
		box.add_child(lb)
		return UiKit.card(box)
	var gnames: Array = []
	for g in loc.gather:
		gnames.append(Database.item(g).get("name", g))
	box.add_child(UiKit.label("채집물: %s" % ", ".join(gnames), 12, UiKit.MINT.darkened(0.3)))
	var row := UiKit.hbox(6)
	var lc: Dictionary = loc
	row.add_child(UiKit.button("⚔️ 사냥", UiKit.PINK, func():
		_visit_loc(lc); layer.queue_free(); _modal_open = false; _region_hunt(lc.pool)))
	row.add_child(UiKit.button("🌿 채집", UiKit.MINT.darkened(0.1), func():
		_visit_loc(lc); _forage(lc)))
	row.add_child(UiKit.button("🔍 탐험", UiKit.GOLD.darkened(0.1), func():
		_visit_loc(lc); layer.queue_free(); _modal_open = false; _explore(lc)))
	box.add_child(row)
	return UiKit.card(box)

func _visit_loc(loc: Dictionary) -> void:
	if loc.id not in Player.visited_locs:
		Player.visited_locs.append(loc.id)
		Player.add_fame(15)
		StatsManager.record_max("locs_found", Player.visited_locs.size())
		Events.toast.emit("🧭 새로운 지역 '%s' 발견! 명성 +15" % loc.name)

## 채집 — 지역 재료를 무료로 수집하는 한가로운 활동(자유도·비전투).
func _forage(loc: Dictionary) -> void:
	var drops: Array = loc.gather
	if drops.is_empty():
		return
	if randf() < 0.12:
		SfxManager.play("button")
		_show_toast("🌿 이번엔 쓸만한 걸 찾지 못했어요...")
		return
	var got := {}
	var picks := randi_range(1, 2)
	for _i in picks:
		var iid: String = drops[randi() % drops.size()]
		var qty := randi_range(1, 3)
		Player.add_item(iid, qty)
		got[iid] = int(got.get(iid, 0)) + qty
	StatsManager.bump("forage", 1)
	SfxManager.play("harvest")
	var txt := ""
	for iid in got:
		txt += "%s x%d  " % [Database.item(iid).get("name", iid), got[iid]]
	_show_toast("🌿 채집 성공! %s" % txt)

## 탐험 — 자유 탐사. 보물/희귀 재료/사건/몬스터 조우 등 랜덤 결과(자유도).
func _explore(loc: Dictionary) -> void:
	var r := randf()
	if r < 0.34:
		var g := randi_range(50, 300) * (1 + int(Player.title_rank / 3))
		Player.add_gold(g)
		SfxManager.play("coin")
		_show_dialog("🔍 탐험", "%s을(를) 둘러보다 숨겨진 보물을 발견했어요!\n\n💰 +%sG" % [loc.name, UiKit.fmt_gold(g)], "좋았어!")
	elif r < 0.60:
		var gathers: Array = loc.gather
		var iid: String = gathers[randi() % gathers.size()]
		var q := randi_range(2, 4)
		Player.add_item(iid, q)
		SfxManager.play("harvest")
		_show_dialog("🔍 탐험", "희귀한 %s x%d 를 발견했어요!" % [Database.item(iid).get("name", iid), q], "득템!")
	elif r < 0.80:
		_random_event()
	elif r < 0.95:
		_show_toast("🔍 탐험 중 몬스터와 마주쳤어요!")
		_region_hunt(loc.pool)
	else:
		_show_toast("🔍 한참 둘러봤지만 별 소득이 없었어요...")

func _region_hunt(pool: Array) -> void:
	# 사냥 시작 전 체력·마나 회복(스트레스 없는 사냥 루프)
	Player.hp = Player.max_hp(); Player.mp = Player.max_mp()
	Player._recompute_pools()
	var ids: Array = []
	for id in pool:
		if not Database.monster(id).is_empty():
			ids.append(id)
	if ids.is_empty():
		_start_combat(Database.random_monster("normal")); return
	_start_combat(Database.monster(ids[randi() % ids.size()]))

## 몬스터 서식지에 맞는 전투 배경.
func _battle_bg(monster: Dictionary) -> String:
	if monster.get("boss", false) or monster.get("raid", false):
		return "bg_dungeon"
	var id: String = monster.get("id", "")
	for k in ["yeti", "ice_wolf", "frost"]:
		if k in id:
			return "bg_snow"
	for k in ["lava", "chimera", "demon"]:
		if k in id:
			return "bg_hell"
	for k in ["skeleton", "lich", "wraith", "ghoul", "imp", "bat", "golem", "scorpion", "crystal"]:
		if k in id:
			return "bg_cave"
	return "bg_meadow"

# on_finish(won: bool) 콜백. ally_bonus는 레이드 시 데미지 보정.
func _start_combat(monster: Dictionary, on_finish: Callable = Callable(), ally_bonus: float = 0.0) -> void:
	if monster.is_empty():
		_show_toast("상대를 찾지 못했습니다.")
		if on_finish.is_valid(): on_finish.call(false)
		return
	_modal_open = true
	var battle := Combat.new(monster)
	if ally_bonus > 0.0:
		battle.ehp_max = int(battle.ehp_max * (1.0 - min(0.5, ally_bonus)))
		battle.ehp = battle.ehp_max

	var boss_fight: bool = monster.get("boss", false) or monster.get("raid", false) or monster.get("named", false)
	SfxManager.play_bgm("boss" if boss_fight else "battle")
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.3, 0.25, 0.36, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := UiKit.panel(UiKit.CREAM)
	panel.custom_minimum_size = Vector2(460, 0)
	var box := UiKit.vbox(10)
	panel.add_child(box)
	center.add_child(panel)

	# ── 배틀 스테이지: 배경 + 플레이어 vs 몬스터 ──
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(440, 200)
	stage.clip_contents = true
	box.add_child(stage)
	# 배경(몬스터 서식지별)
	var bgrect := TextureRect.new()
	bgrect.texture = load("res://assets/sprites/%s.png" % _battle_bg(monster))
	bgrect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bgrect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bgrect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bgrect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	stage.add_child(bgrect)
	var st_round := StyleBoxFlat.new(); st_round.set_corner_radius_all(14)
	# 플레이어(좌)
	var psp := UiKit.sprite(Player.sprite_path(), 120)
	psp.anchor_left = 0; psp.anchor_right = 0; psp.anchor_top = 1; psp.anchor_bottom = 1
	psp.offset_left = 18; psp.offset_right = 138; psp.offset_top = -150; psp.offset_bottom = -6
	stage.add_child(psp)
	var pbob := create_tween().set_loops()
	pbob.tween_property(psp, "position:y", -5.0, 0.6).as_relative().set_trans(Tween.TRANS_SINE)
	pbob.tween_property(psp, "position:y", 5.0, 0.6).as_relative().set_trans(Tween.TRANS_SINE)
	# 펫(플레이어 곁)
	if Player.pet != "":
		var petsp := UiKit.sprite("res://assets/town/pet_%s.png" % Player.pet, 56)
		petsp.anchor_left = 0; petsp.anchor_right = 0; petsp.anchor_top = 1; petsp.anchor_bottom = 1
		petsp.offset_left = 120; petsp.offset_right = 176; petsp.offset_top = -78; petsp.offset_bottom = -10
		stage.add_child(petsp)
	# 몬스터(우)
	var msprite := UiKit.monster_sprite(monster.get("id", ""), 130)
	msprite.anchor_left = 1; msprite.anchor_right = 1; msprite.anchor_top = 1; msprite.anchor_bottom = 1
	msprite.offset_left = -160; msprite.offset_right = -24; msprite.offset_top = -168; msprite.offset_bottom = -6
	stage.add_child(msprite)
	var bob := create_tween().set_loops()
	bob.tween_property(msprite, "position:y", -6.0, 0.7).as_relative().set_trans(Tween.TRANS_SINE)
	bob.tween_property(msprite, "position:y", 6.0, 0.7).as_relative().set_trans(Tween.TRANS_SINE)

	# 몬스터 등급 배지(네임드/보스/레이드)
	var badge_text := ""
	var badge_col := UiKit.PURPLE
	if monster.get("raid", false): badge_text = "☠️ 레이드"; badge_col = UiKit.DANGER
	elif monster.get("boss", false): badge_text = "👑 보스"; badge_col = Color("#C77DFF")
	elif monster.get("named", false): badge_text = "⭐ 네임드"; badge_col = UiKit.GOLD.darkened(0.1)
	if badge_text != "":
		var bd := UiKit.label(badge_text, 16, Color.WHITE, true)
		bd.add_theme_constant_override("outline_size", 4)
		bd.add_theme_color_override("font_outline_color", badge_col)
		bd.position = Vector2(8, 6); bd.z_index = 10
		stage.add_child(bd)

	var ename_lbl := UiKit.label("%s %s" % [monster.get("emoji", "👾"), battle.ename], 24, UiKit.PURPLE, true)
	ename_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ename_lbl)
	var ehp_bar := ProgressBar.new()
	ehp_bar.max_value = battle.ehp_max; ehp_bar.value = battle.ehp; ehp_bar.show_percentage = false
	ehp_bar.custom_minimum_size = Vector2(0, 22)
	var efg := StyleBoxFlat.new(); efg.bg_color = UiKit.DANGER; efg.set_corner_radius_all(8)
	var ebg := StyleBoxFlat.new(); ebg.bg_color = Color("#EADFF2"); ebg.set_corner_radius_all(8)
	ehp_bar.add_theme_stylebox_override("fill", efg)
	ehp_bar.add_theme_stylebox_override("background", ebg)
	box.add_child(ehp_bar)
	var ehp_txt := UiKit.label("", 14, UiKit.INK)
	box.add_child(ehp_txt)

	var php_box := _stat_bar("❤️ 내 체력", Player.hp, Player.max_hp(), UiKit.DANGER)
	box.add_child(php_box)
	var pmp_box := _stat_bar("💧 마나", Player.mp, Player.max_mp(), UiKit.PURPLE)
	box.add_child(pmp_box)

	var log_scroll := ScrollContainer.new()
	log_scroll.custom_minimum_size = Vector2(420, 150)
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var log_v := UiKit.vbox(2)
	log_v.custom_minimum_size = Vector2(412, 0)
	log_scroll.add_child(log_v)
	box.add_child(UiKit.card(log_scroll, UiKit.PURPLE_SOFT.lightened(0.3)))

	# 전투 버튼 상태 추적(마나/물약에 따라 동적 비활성화)
	var _cbtn_skills: Array = []
	var _cbtn_pot: Array = [null]
	var refresh := func():
		ehp_bar.max_value = battle.ehp_max; ehp_bar.value = battle.ehp
		ehp_txt.text = "적 HP %d / %d" % [battle.ehp, battle.ehp_max]
		_clear(php_box); _clear(pmp_box)
		php_box.add_child(UiKit.label("❤️ 내 체력  %d / %d" % [Player.hp, Player.max_hp()], 16))
		pmp_box.add_child(UiKit.label("💧 마나  %d / %d" % [Player.mp, Player.max_mp()], 16))
		# 사용 가능 여부에 따라 버튼 상태 갱신(마나 부족 스킬·물약 소진은 비활성화)
		for d in _cbtn_skills:
			d.btn.disabled = battle.finished or Player.mp < int(d.cost)
		if _cbtn_pot[0] != null:
			var pc := Player.item_count("potion_small")
			_cbtn_pot[0].text = "🧪 물약(%d)" % pc
			_cbtn_pot[0].disabled = battle.finished or pc <= 0

	var log_cb := func(text: String):
		log_v.add_child(UiKit.label("· " + text, 15, UiKit.INK))
		await get_tree().process_frame
		log_scroll.scroll_vertical = int(log_scroll.get_v_scroll_bar().max_value)
	Events.combat_log.connect(log_cb)

	var btns := GridContainer.new()
	btns.columns = 2
	btns.add_theme_constant_override("h_separation", 6)
	btns.add_theme_constant_override("v_separation", 6)
	box.add_child(btns)
	var close_holder := UiKit.vbox(6)
	box.add_child(close_holder)

	var finish := func():
		for b in btns.get_children(): b.queue_free()
		var result := UiKit.label("🎉 승리!" if battle.player_won else "😵 기절...", 30,
			UiKit.MINT.darkened(0.2) if battle.player_won else UiKit.DANGER, true)
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		close_holder.add_child(result)
		if battle.player_won:
			# 통통 튀는 연출 + 반짝임
			result.pivot_offset = Vector2(120, 20)
			result.scale = Vector2(0.3, 0.3)
			var pop := create_tween()
			pop.tween_property(result, "scale", Vector2(1.15, 1.15), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(result, "scale", Vector2(1.0, 1.0), 0.12)
			var spin := create_tween().set_loops()
			spin.tween_property(msprite, "rotation", 0.12, 0.5).set_trans(Tween.TRANS_SINE)
			spin.tween_property(msprite, "rotation", -0.12, 0.5).set_trans(Tween.TRANS_SINE)
			Events.sfx.emit("sparkle")
		close_holder.add_child(UiKit.button("닫기", UiKit.PURPLE, func():
			Events.combat_log.disconnect(log_cb)
			layer.queue_free()
			_modal_open = false
			SfxManager.play_bgm("town")
			if on_finish.is_valid(): on_finish.call(battle.player_won)
			else: _rebuild()))

	var shake := func():
		var sh := create_tween()
		sh.tween_property(msprite, "position:x", 8.0, 0.04).as_relative()
		sh.tween_property(msprite, "position:x", -16.0, 0.06).as_relative()
		sh.tween_property(msprite, "position:x", 8.0, 0.04).as_relative()
		msprite.modulate = Color(1.6, 1.2, 1.2)
		create_tween().tween_property(msprite, "modulate", Color.WHITE, 0.25)
	var popup := func(text: String, color: Color, big: bool, at: Vector2):
		var lb := UiKit.label(text, 40 if big else 30, color, true)
		lb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lb.add_theme_constant_override("outline_size", 6)
		lb.add_theme_color_override("font_outline_color", Color.WHITE)
		lb.position = at
		layer.add_child(lb)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(lb, "position:y", at.y - 70, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(lb, "modulate:a", 0.0, 0.8).set_delay(0.3)
		tw.chain().tween_callback(lb.queue_free)
	var resolve := func(php_before: int, ehp_before: int):
		if battle.ehp < ehp_before:
			shake.call()
			popup.call(str(battle.last_damage) + ("!" if battle.last_crit else ""),
				UiKit.GOLD if battle.last_crit else UiKit.DANGER, battle.last_crit,
				msprite.global_position + Vector2(40, 10))
		if Player.hp > php_before:
			popup.call("+" + str(battle.last_heal), UiKit.MINT.darkened(0.2), false,
				Vector2(get_viewport().get_visible_rect().size.x * 0.5, 720))
		elif Player.hp < php_before:
			popup.call(str(battle.last_taken), Color("#FF9A3C"), false,
				Vector2(get_viewport().get_visible_rect().size.x * 0.5, 720))
	var lunge := func():
		var lt := create_tween()
		lt.tween_property(psp, "position:x", 40.0, 0.1).as_relative().set_trans(Tween.TRANS_QUAD)
		lt.tween_property(psp, "position:x", -40.0, 0.18).as_relative().set_trans(Tween.TRANS_BACK)
	var act := func(a: String):
		var eb := battle.ehp; var pb := Player.hp
		if a == "attack": lunge.call()
		battle.player_action(a)
		resolve.call(pb, eb)
		refresh.call()
		if battle.finished:
			finish.call()
	var act_skill := func(sid: String):
		var eb := battle.ehp; var pb := Player.hp
		lunge.call()
		battle.use_skill(sid)
		resolve.call(pb, eb)
		refresh.call()
		if battle.finished:
			finish.call()

	var atk_btn := UiKit.button("⚔️ 공격", UiKit.PINK, func(): act.call("attack"))
	atk_btn.add_theme_font_size_override("font_size", 18)
	btns.add_child(atk_btn)
	# 배운 액티브 스킬을 전투 기술로 표시
	for sid in Combat.available_skills():
		var meta: Dictionary = Combat.ACTIVE_SKILLS[sid]
		var nm: String = Database.skill(sid).get("name", "스킬")
		var icon: String = {"damage": "🗡️", "heal": "💚", "buff_atk": "🔥", "buff_def": "🛡️"}.get(meta.get("act", ""), "✨")
		var ssid: String = sid
		var sb := UiKit.button("%s %s\n(MP %d)" % [icon, nm, int(meta.get("mp", 0))], UiKit.PURPLE,
			func(): act_skill.call(ssid))
		sb.add_theme_font_size_override("font_size", 15)
		btns.add_child(sb)
		_cbtn_skills.append({"btn": sb, "cost": int(meta.get("mp", 0))})
	var pot_btn := UiKit.button("🧪 물약(%d)" % Player.item_count("potion_small"), UiKit.MINT.darkened(0.1),
		func(): act.call("potion"))
	pot_btn.add_theme_font_size_override("font_size", 16)
	btns.add_child(pot_btn)
	_cbtn_pot[0] = pot_btn
	# ⚡ 자동 전투: 남은 전투를 알아서 진행(편의)
	var auto_btn := UiKit.button("⚡ 자동", UiKit.GOLD.darkened(0.1), func():
		var sk := Combat.available_skills()
		var guard := 0
		while not battle.finished and guard < 300:
			if not sk.is_empty() and guard % 2 == 0 and Player.mp >= int(Combat.ACTIVE_SKILLS[sk[0]].get("mp", 0)):
				battle.use_skill(sk[0])
			else:
				battle.player_action("attack")
			guard += 1
		refresh.call()
		if battle.finished:
			finish.call())
	auto_btn.add_theme_font_size_override("font_size", 16)
	btns.add_child(auto_btn)
	refresh.call()   # 초기 버튼 상태 반영
	btns.add_child(UiKit.button("🏃 도망", UiKit.PURPLE_SOFT.darkened(0.25), func():
		Events.combat_log.disconnect(log_cb)
		layer.queue_free()
		_modal_open = false
		SfxManager.play_bgm("town")
		Events.toast.emit("도망쳤습니다.")
		if on_finish.is_valid(): on_finish.call(false)
		else: _rebuild()))
	refresh.call()
	Events.combat_log.emit("%s 등장!" % battle.ename)

# ====================================================================
#  탭: 의뢰(퀘스트)
# ====================================================================
func build_quests() -> void:
	_section("📜 의뢰 게시판")
	content.add_child(UiKit.label("의뢰는 사냥·제작·수확·돈벌기로 자동 진행됩니다. 완료하면 보상을 받으세요!", 15, UiKit.INK))
	for i in QuestManager.active.size():
		content.add_child(_quest_card(i))

func _quest_card(index: int) -> Control:
	var e: Dictionary = QuestManager.active[index]
	var t := QuestManager.template(e.tid)
	var goal := QuestManager.count_of(e.tid)
	var prog: int = min(int(e.progress), goal)
	var done := QuestManager.is_done(e)
	var v := UiKit.vbox(6)
	v.add_child(UiKit.label("%s" % t.get("name", ""), 20, UiKit.PURPLE, true))
	var desc: String = t.get("desc", "%d")
	v.add_child(UiKit.label(desc % goal, 14, UiKit.INK))
	# 진행 바
	var pb := ProgressBar.new()
	pb.max_value = goal; pb.value = prog; pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 18)
	var fg := StyleBoxFlat.new(); fg.bg_color = UiKit.MINT.darkened(0.1); fg.set_corner_radius_all(8)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color("#EADFF2"); bg.set_corner_radius_all(8)
	pb.add_theme_stylebox_override("fill", fg)
	pb.add_theme_stylebox_override("background", bg)
	v.add_child(pb)
	v.add_child(UiKit.label("%d / %d" % [prog, goal], 13, UiKit.INK))
	var reward := UiKit.label("보상: %dG · 명성 +%d · SP +%d" % [
		int(t.get("gold", 0)), int(t.get("fame", 0)), int(t.get("sp", 0))], 14, UiKit.GOLD.darkened(0.2))
	v.add_child(reward)
	var idx := index
	var b := UiKit.button("✅ 보상 받기" if done else "진행 중...", UiKit.PINK if done else UiKit.PURPLE_SOFT.darkened(0.2),
		func(): QuestManager.claim(idx))
	b.disabled = not done
	v.add_child(b)
	return UiKit.card(v)

# ====================================================================
#  탭: 도감
# ====================================================================
func build_codex() -> void:
	_interior("library")
	var dm := StatsManager.discovered_monsters
	_section("📖 몬스터 도감 (%d / %d)" % [dm.size(), Database.monsters.size()])
	if StatsManager.codex_claimed < StatsManager.CODEX_MILESTONES.size():
		var nm: Dictionary = StatsManager.CODEX_MILESTONES[StatsManager.codex_claimed]
		content.add_child(UiKit.label("🎁 %d종 발견 시 보상: SP +%d, +%sG (현재 %d종)" % [
			int(nm.count), int(nm.sp), UiKit.fmt_gold(int(nm.gold)), dm.size()], 14, UiKit.GOLD.darkened(0.2)))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for mid in Database.monsters:
		var m := Database.monster(mid)
		var found: bool = mid in dm
		var cell := UiKit.vbox(2)
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(0, 78)
		var spr := UiKit.monster_sprite(mid, 70)
		if not found:
			spr.modulate = Color(0, 0, 0, 0.85)   # 실루엣
		holder.add_child(spr)
		cell.add_child(holder)
		cell.add_child(UiKit.label(m.get("name", "???") if found else "???", 13,
			UiKit.PURPLE if found else UiKit.INK))
		grid.add_child(UiKit.card(cell))
	content.add_child(grid)

	var di := StatsManager.discovered_items
	_section("📦 아이템 도감 (%d / %d)" % [di.size(), Database.items.size()])
	var iv := UiKit.vbox(4)
	for iid in Database.items:
		var it := Database.item(iid)
		var found: bool = iid in di
		if found:
			iv.add_child(UiKit.label("%s %s" % [it.get("emoji", "📦"), it.get("name", "")], 15, UiKit.INK))
		else:
			iv.add_child(UiKit.label("❔ ???", 15, Color("#B6ADC2")))
	content.add_child(UiKit.card(iv))

# ====================================================================
#  탭: 직업
# ====================================================================
func build_jobs() -> void:
	_interior("forge")
	_section("💼 직업 & 스킬")
	var cur := Database.job(Player.current_job)
	var head := UiKit.vbox(6)
	head.add_child(UiKit.label("현재: %s %s" % [cur.get("emoji", ""), cur.get("name", "")], 22, UiKit.PURPLE, true))
	head.add_child(UiKit.label(cur.get("desc", ""), 15, UiKit.INK))
	head.add_child(UiKit.label("숙련도 %d  ·  보유 SP %d" % [
		int(Player.job_proficiency.get(Player.current_job, 0)), Player.skill_points], 16, UiKit.GOLD.darkened(0.2)))
	content.add_child(UiKit.card(head))

	# 직업 전환
	content.add_child(UiKit.label("직업 전환 (자유, 숙련도는 유지)", 16, UiKit.INK))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for jid in Database.jobs:
		var j := Database.job(jid)
		var on = jid == Player.current_job
		var jjid = jid
		var b := UiKit.button("%s %s" % [j.get("emoji", ""), j.get("name", "")],
			UiKit.MINT.darkened(0.1) if on else UiKit.PURPLE_SOFT.darkened(0.25),
			func(): Player.change_job(jjid))
		b.add_theme_font_size_override("font_size", 16)
		grid.add_child(b)
	content.add_child(grid)

	# 스킬 트리
	_section("🌳 %s 스킬 트리" % cur.get("name", ""))
	var sv := UiKit.vbox(6)
	for skill in cur.get("skills", []):
		sv.add_child(_skill_row(skill))
	# 스킬 초기화(무료 전액 환급) — 자유로운 빌드 실험
	var jid_r: String = Player.current_job
	sv.add_child(UiKit.button("🔄 스킬 초기화 (이 직업 SP 전액 환급)", UiKit.PURPLE_SOFT.darkened(0.2), func():
		_show_choice("스킬 초기화", "%s 직업의 스킬을 모두 되돌리고 쓴 SP를 전액 돌려받아요. (무료)" % Database.job(jid_r).get("name", ""), [
			["초기화하기", func():
				var r := Player.respec(jid_r)
				SfxManager.play("sparkle")
				_show_toast("스킬 초기화 완료! SP +%d 환급" % r)],
			["취소", Callable()]])))
	content.add_child(sv)

	# 훈련 / SP 상점
	_section("🏋️ 훈련 · SP 상점")
	var tv := UiKit.vbox(6)
	tv.add_child(UiKit.label("훈련하면 SP를 얻습니다(약간의 골드 소모). 작업·전투로도 확률적으로 획득.", 15, UiKit.INK))
	tv.add_child(UiKit.button("🏋️ 훈련하기 (200G → SP +2)", UiKit.MINT.darkened(0.1), func():
		if Player.spend_gold(200):
			Player.add_skill_points(2); Player.add_proficiency(Player.current_job, 1.0)
			Events.toast.emit("훈련 완료! SP +2")))
	tv.add_child(UiKit.button("💰 SP 구매 (1000G → SP +5)", UiKit.GOLD.darkened(0.15), func():
		if Player.spend_gold(1000):
			Player.add_skill_points(5)
			Events.toast.emit("SP +5 구매!")))
	content.add_child(UiKit.card(tv))

	# 생산 직업 작업
	_production_section()

func _skill_row(skill: Dictionary) -> Control:
	var sid: String = skill.id
	var lvl := Player.skill_level(sid)
	var cost := Player.skill_cost(sid)
	var unlocked := Player.skill_unlocked(sid)
	var row := UiKit.hbox(8)
	var info := UiKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UiKit.label("%s  Lv.%d" % [skill.name, lvl], 18, UiKit.PURPLE if unlocked else Color("#B6ADC2"), true))
	var eff := float(skill.get("per_level", 0)) * lvl
	info.add_child(UiKit.label("%s (현재 +%.1f)" % [skill.get("desc", ""), eff], 14, UiKit.INK))
	if not unlocked:
		info.add_child(UiKit.label("🔒 선행: %s 필요" % Database.skill(skill.get("req", "")).get("name", ""), 13, UiKit.DANGER))
	row.add_child(info)
	var ssid := sid
	var b := UiKit.button("+1\n(SP %d)" % cost, UiKit.PINK, func(): Player.upgrade_skill(ssid))
	b.custom_minimum_size = Vector2(90, 52)
	b.add_theme_font_size_override("font_size", 14)
	b.disabled = not unlocked or Player.skill_points < cost
	row.add_child(b)
	return UiKit.card(row)

func _production_section() -> void:
	var jid := Player.current_job
	if jid == "blacksmith":
		_recipe_section("⚒️ 대장간 제작", Database.recipes.get("smithing", []))
	elif jid == "cook":
		_recipe_section("🍳 요리", Database.recipes.get("cooking", []))
	elif jid == "alchemist":
		_recipe_section("⚗️ 연금술", Database.recipes.get("alchemy", []))
	elif jid == "sculptor":
		_recipe_section("🗿 조각", Database.recipes.get("sculpting", []))
	elif jid == "painter":
		_recipe_section("🎨 그림", Database.recipes.get("painting", []))
	elif jid == "farmer":
		_farm_section()
	elif jid == "miner":
		_mine_section()

func _mine_section() -> void:
	_section("⛏️ 채굴")
	var v := UiKit.vbox(8)
	v.add_child(UiKit.label("광맥을 캐 광물을 얻습니다. 광맥 탐지 스킬로 희귀 광물·보석 확률↑", 15, UiKit.INK))
	v.add_child(UiKit.button("⛏️ 채굴하기", UiKit.MINT.darkened(0.1), func(): _mine()))
	content.add_child(UiKit.card(v))

func _mine() -> void:
	var gather := 1.0 + Player._skill_sum("gather") / 100.0
	var n := int(round(randi_range(1, 3) * gather))
	var common := ["iron_ore", "coal", "silver_ore"]
	for i in max(1, n):
		Player.add_item(common[randi() % common.size()], 1)
	# 희귀 발견
	var rare_chance := 0.06 + Player._skill_sum("rare") / 100.0
	if randf() < rare_chance:
		var rare: String = ["mythril", "gemstone"][randi() % 2]
		Player.add_item(rare, 1)
		Player.add_fame(5)
		Events.toast.emit("💠 희귀 광물 발견: %s!" % Database.item(rare).get("name", ""))
	else:
		Events.toast.emit("광물을 캤습니다! (x%d)" % max(1, n))
	Player.add_proficiency("miner", 2.0)
	Player.add_skill_points(1)

func _recipe_section(title: String, recipes: Array) -> void:
	_section(title)
	var v := UiKit.vbox(8)
	for r in recipes:
		var row := UiKit.hbox(8)
		var info := UiKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UiKit.label(r.name, 18, UiKit.PURPLE, true))
		var req := ""
		for inp in r.inputs:
			if int(inp[1]) > 0:
				req += "%s x%d  " % [Database.item(inp[0]).get("name", inp[0]), int(inp[1])]
		info.add_child(UiKit.label("재료: %s" % req, 14, UiKit.INK))
		row.add_child(info)
		var rr = r
		row.add_child(UiKit.button("제작", UiKit.PINK, func(): _craft(rr)))
		v.add_child(UiKit.card(row))
	content.add_child(v)

func _craft(r: Dictionary) -> void:
	for inp in r.inputs:
		if Player.item_count(inp[0]) < int(inp[1]):
			Events.toast.emit("재료가 부족합니다.")
			return
	for inp in r.inputs:
		Player.remove_item(inp[0], int(inp[1]))
	# 대장장이가 만든 장비는 '수제 장비'로, 숙련도에 따라 랜덤 부가옵션이 붙는다.
	var forged: Dictionary = {}
	var is_forge: bool = r.get("job", "") == "blacksmith" and Database.item(r.output).get("slot", "") != ""
	if is_forge:
		forged = Player.forge_item(r.output)
	else:
		Player.add_item(r.output, 1)
	Events.item_crafted.emit(r.output)
	Player.add_proficiency(Player.current_job, 3.0)
	# 요리를 하면 '요리사의 영감'으로 일시적으로 능력이 오른다(요리 레시피 한정)
	if r.get("job", "") == "cook":
		var fb := int(r.get("fame", 1))
		var ba := 2 + int(fb / 2)
		var bd := 1 + int(fb / 3)
		var days := 3 + int(fb / 4)
		Player.apply_food_buff(ba, bd, days)
		Events.toast.emit("🍳 요리하며 감을 익혔다! 일시적으로 공격+%d·방어+%d (%d일)" % [ba, bd, days])
	# 명품/특이요리 성공 → 명성 보너스
	var fame := int(r.get("fame", 0))
	if r.has("named_chance") and randf() < float(r.named_chance):
		fame += int(r.get("named_fame", 0))
		Events.toast.emit("✨ 명품 탄생! %s (명성 대폭 상승!)" % Database.item(r.output).get("name", ""))
	elif is_forge and not forged.is_empty():
		Events.sfx.emit("levelup")
		_show_dialog("🔨 수제 장비 완성!",
			"%s\n%s\n\n대장장이의 솜씨로 특별한 옵션이 붙었어요!" % [
				Player.crafted_name(forged), Player.crafted_bonus_text(forged)], "멋지다!")
	else:
		Events.toast.emit("%s 제작 완료!" % Database.item(r.output).get("name", ""))
	if fame > 0:
		Player.add_fame(fame)
	Player.add_skill_points(1)

func _farm_section() -> void:
	_section("🌾 농사")
	var v := UiKit.vbox(8)
	v.add_child(UiKit.label("씨앗을 사서 재배합니다. 품종 개량 스킬로 희귀 작물 확률↑", 15, UiKit.INK))
	for crop in Database.recipes.get("crops", []):
		var row := UiKit.hbox(8)
		var out := Database.item(crop.output)
		var info := UiKit.label("%s %s (씨앗 %dG)" % [out.get("emoji", ""), out.get("name", ""), int(crop.seed_cost)], 18)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var cc = crop
		row.add_child(UiKit.button("즉시 재배", UiKit.MINT.darkened(0.1), func(): _farm(cc)))
		v.add_child(UiKit.card(row))
	content.add_child(v)
	# 텃밭(시간 재배, 방치형) — 자리를 비워도 자라요
	_section("🌱 텃밭")
	var gv := UiKit.vbox(6)
	gv.add_child(UiKit.label("씨앗을 심고 기다리면 자랍니다. 다 자라면 수확! (앱을 꺼도 시간은 흐릅니다)", 14, UiKit.INK))
	var grid := GridContainer.new(); grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6); grid.add_theme_constant_override("v_separation", 6)
	for i in Player.GARDEN_PLOTS:
		grid.add_child(_garden_plot(i))
	gv.add_child(grid)
	content.add_child(gv)

func _garden_plot(i: int) -> Control:
	var prog := Player.plot_progress(i)
	var cell := UiKit.vbox(4)
	if prog < 0.0:
		cell.add_child(UiKit.label("🟫 빈 밭", 15, UiKit.INK))
		var ii := i
		cell.add_child(UiKit.button("🌱 심기", UiKit.MINT.darkened(0.1), func(): _plant_choice(ii)))
	else:
		var crop := Player.plot_crop(i)
		var emoji: String = Database.item(crop).get("emoji", "🌱")
		if prog >= 1.0:
			cell.add_child(UiKit.label("%s 수확 가능!" % emoji, 15, UiKit.MINT.darkened(0.3), true))
			var ih := i
			cell.add_child(UiKit.button("🧺 수확", UiKit.GOLD.darkened(0.12), func(): _harvest_plot(ih)))
		else:
			cell.add_child(UiKit.label("%s 자라는 중" % emoji, 15, UiKit.PURPLE))
			var pb := ProgressBar.new(); pb.max_value = 1.0; pb.value = prog; pb.show_percentage = false
			pb.custom_minimum_size = Vector2(0, 12)
			var fg := StyleBoxFlat.new(); fg.bg_color = UiKit.MINT.darkened(0.1); fg.set_corner_radius_all(6)
			var bg := StyleBoxFlat.new(); bg.bg_color = Color("#EADFF2"); bg.set_corner_radius_all(6)
			pb.add_theme_stylebox_override("fill", fg); pb.add_theme_stylebox_override("background", bg)
			cell.add_child(pb)
			cell.add_child(UiKit.label("%d%%" % int(prog * 100), 12, UiKit.INK))
	return UiKit.card(cell)

func _plant_choice(plot: int) -> void:
	var choices: Array = []
	for crop in Database.recipes.get("crops", []):
		var cc: Dictionary = crop
		var out := Database.item(cc.output)
		choices.append(["%s %s (씨앗 %dG)" % [out.get("emoji", ""), out.get("name", ""), int(cc.seed_cost)],
			func(): _do_plant(plot, cc)])
	choices.append(["취소", Callable()])
	_show_choice("🌱 무엇을 심을까요?", "텃밭 %d칸" % (plot + 1), choices)

func _do_plant(plot: int, crop: Dictionary) -> void:
	if not Player.spend_gold(int(crop.seed_cost)):
		return
	Player.plant_seed(plot, crop.output, int(crop.get("grow_secs", 30)))
	SfxManager.play("ding")
	Events.toast.emit("씨앗을 심었어요! 🌱")

func _harvest_plot(i: int) -> void:
	var cid := Player.harvest_plot(i)
	if cid == "":
		return
	var gather := 1.0 + Player._skill_sum("gather") / 100.0
	var amt: int = max(1, int(round(randi_range(2, 4) * gather)))
	Player.add_item(cid, amt)
	Events.crop_harvested.emit(cid, amt)
	Player.add_proficiency("farmer", 2.0)
	SfxManager.coin()
	Events.toast.emit("%s x%d 수확! 🧺" % [Database.item(cid).get("name", ""), amt])

func _farm(crop: Dictionary) -> void:
	if not Player.spend_gold(int(crop.seed_cost)):
		return
	var yld: Array = crop.get("yield", [1, 2])
	var gather_bonus := 1.0 + Player._skill_sum("gather") / 100.0
	var amount := int(round(randi_range(int(yld[0]), int(yld[1])) * gather_bonus))
	amount = max(1, amount)
	Player.add_item(crop.output, amount)
	Events.crop_harvested.emit(crop.output, amount)
	Player.add_proficiency("farmer", 2.0)
	Player.add_skill_points(1)
	# 희귀/특이 작물 성공
	if crop.get("rare", false):
		var chance := float(crop.get("base_chance", 0.08)) + Player._skill_sum("rare") / 100.0
		if randf() < chance:
			Player.add_fame(int(crop.get("fame", 0)))
			Events.toast.emit("🌟 특이 작물 재배 성공! 명성 상승!")
			return
	Events.toast.emit("%s x%d 수확!" % [Database.item(crop.output).get("name", ""), amount])

# ====================================================================
#  탭: 시장
# ====================================================================
func build_market() -> void:
	_interior("shop")
	# 잡화점(직접 구매)
	_section("🛒 잡화점")
	var shopv := UiKit.vbox(6)
	for entry in SHOP_STOCK:
		var iid: String = entry.id
		if Player.title_rank < int(entry.rank):
			continue
		var it := Database.item(iid)
		var price := Economy.buy_price(iid)
		var row := UiKit.hbox(8)
		var info := UiKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var eff := ""
		for k in ["atk", "def", "magic", "hp", "heal", "mp"]:
			if it.has(k): eff += "%s+%s " % [k, it[k]]
		info.add_child(UiKit.label("%s %s" % [it.get("emoji", ""), it.get("name", "")], 17, UiKit.PURPLE, true))
		info.add_child(UiKit.label("%s· %sG" % [eff, UiKit.fmt_gold(price)], 13, UiKit.INK))
		row.add_child(info)
		var pid := iid
		row.add_child(UiKit.button("구매", UiKit.GOLD.darkened(0.12), func(): _buy_item(pid)))
		shopv.add_child(UiKit.card(row))
	content.add_child(shopv)

	# 떠돌이 상인 — 매일 바뀌는 특별 상품(희귀 재료 할인)
	_section("🛒 떠돌이 상인 (오늘의 특가)")
	_ensure_shop()
	var tv := UiKit.vbox(6)
	tv.add_child(UiKit.label("매일 새 상품이 들어와요! 할인된 희귀 재료를 놓치지 마세요. (다음 입고: 내일)", 13, UiKit.INK))
	for off in _shop_offers:
		var o: Dictionary = off
		var it := Database.item(o.id)
		var row := UiKit.hbox(8)
		var info := UiKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UiKit.label("%s %s x%d" % [it.get("emoji", ""), it.get("name", o.id), int(o.qty)], 16, UiKit.PURPLE, true))
		info.add_child(UiKit.label("%sG  (정가 %sG)" % [UiKit.fmt_gold(int(o.price)), UiKit.fmt_gold(int(o.base))], 12, UiKit.MINT.darkened(0.3)))
		row.add_child(info)
		if o.get("sold", false):
			var sb := UiKit.button("품절", UiKit.PURPLE_SOFT.darkened(0.2), Callable()); sb.disabled = true
			row.add_child(sb)
		else:
			var oo := o
			var bb := UiKit.button("구매", UiKit.GOLD.darkened(0.12), func(): _buy_offer(oo))
			bb.disabled = Player.gold < int(o.price)
			row.add_child(bb)
		tv.add_child(UiKit.card(row))
	content.add_child(tv)

	_section("📈 시장")
	var trend := Economy.current_trend_info()
	var tbanner := UiKit.vbox(2)
	tbanner.add_child(UiKit.label("📰 %d분기 트렌드: %s" % [Economy.quarter, trend.get("name", "평온")], 18, UiKit.PURPLE, true))
	tbanner.add_child(UiKit.label(trend.get("desc", ""), 14, UiKit.INK))
	content.add_child(UiKit.card(tbanner))

	# 저축
	_section("🏦 저축 (일이자 0.2%)")
	var sv := UiKit.vbox(6)
	sv.add_child(UiKit.label("예치금: %sG" % UiKit.fmt_gold(Player.savings), 18, UiKit.GOLD.darkened(0.2), true))
	var srow := UiKit.hbox(6)
	srow.add_child(UiKit.button("입금 1,000", UiKit.MINT.darkened(0.1), func(): _deposit(1000)))
	srow.add_child(UiKit.button("입금 전액", UiKit.MINT.darkened(0.1), func(): _deposit(Player.gold)))
	srow.add_child(UiKit.button("출금 1,000", UiKit.PINK, func(): _withdraw(1000)))
	srow.add_child(UiKit.button("출금 전액", UiKit.PINK, func(): _withdraw(Player.savings)))
	sv.add_child(srow)
	content.add_child(UiKit.card(sv))

	# 투자
	_section("💹 투자 (시세 변동)")
	var iv := UiKit.vbox(8)
	for iid in Economy.ratios.keys():
		iv.add_child(_commodity_row(iid))
	content.add_child(iv)

	# 부동산
	_section("🏡 부동산 (임대 수익)")
	var pv := UiKit.vbox(8)
	for p in PROPERTIES:
		var owned := Player.properties.count(p.id)
		var row := UiKit.hbox(8)
		var info := UiKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UiKit.label("%s  (보유 %d)" % [p.name, owned], 18, UiKit.PURPLE, true))
		info.add_child(UiKit.label("가격 %sG · 일수익 %sG" % [UiKit.fmt_gold(p.cost), UiKit.fmt_gold(p.income)], 14, UiKit.INK))
		row.add_child(info)
		var pp = p
		row.add_child(UiKit.button("구매", UiKit.GOLD.darkened(0.15), func():
			if Player.spend_gold(pp.cost):
				Player.properties.append(pp.id); Player.add_fame(10)
				Events.toast.emit("%s 구매! 매일 임대 수익이 들어옵니다." % pp.name)))
		pv.add_child(UiKit.card(row))
	content.add_child(pv)

	# 사업 / 운영권 (관리인 자동 운영 + 마트 자동판매)
	_section("🏪 사업 · 운영권")
	var total_est := 0
	for v in Ventures.catalog():
		if Ventures.owns(v.id):
			total_est += Ventures.daily_income_estimate(v.id)
	content.add_child(UiKit.card(UiKit.label(
		"운영권을 사고 관리인을 채용하면 매일 자동으로 생산해요. 마트 등록 시 NPC들이 사가서 골드가 들어옵니다.\n💰 현재 사업 예상 일수입: 약 %sG" % UiKit.fmt_gold(total_est),
		14, UiKit.INK), Color("#FFF6E0")))
	var total_stock := 0
	for v in Ventures.catalog():
		if Ventures.owns(v.id):
			total_stock += int(Ventures.state(v.id).get("stock", 0))
	if total_stock > 0:
		content.add_child(UiKit.button("📦 모든 사업 재고 일괄 수령 (%s개)" % UiKit.fmt_gold(total_stock),
			UiKit.MINT.darkened(0.1), func(): Ventures.collect_all(); _rebuild()))
	var bv := UiKit.vbox(8)
	for v in Ventures.catalog():
		bv.add_child(_venture_card(v))
	content.add_child(bv)

	# 경매장 — 그림·조각·무기 등 귀중품을 출품해 시초가보다 비싸게 판다
	_section("🔨 경매장")
	content.add_child(UiKit.card(UiKit.label(
		"그림·조각상·장비 같은 귀중품을 출품하면 NPC들이 입찰해 시초가보다 비싸게 팔려요. 가끔 입찰 경쟁이 붙어 대박이 나기도!",
		14, UiKit.INK), Color("#FFF6E0")))
	var av := UiKit.vbox(6)
	var any_auction := false
	for iid in Player.inventory.keys():
		var it := Database.item(iid)
		var base := int(it.get("base_price", 0))
		var auctionable: bool = base > 0 and (it.get("type", "") == "treasure" or it.has("slot"))
		if not auctionable:
			continue
		any_auction = true
		var row := UiKit.hbox(8)
		var info := UiKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UiKit.label("%s %s x%d" % [it.get("emoji", ""), it.get("name", ""), Player.item_count(iid)], 17, UiKit.PURPLE, true))
		info.add_child(UiKit.label("시초가 %sG" % UiKit.fmt_gold(base), 13, UiKit.INK))
		row.add_child(info)
		var aid: String = iid
		row.add_child(UiKit.button("🔨 경매 출품", UiKit.GOLD.darkened(0.12), func(): _auction_item(aid)))
		var acard := UiKit.vbox(4)
		acard.add_child(row)
		# 조각·그림은 마을에 전시해 명성을 쌓을 수도 있다(꾸미기 연계)
		if it.get("type", "") == "treasure":
			acard.add_child(UiKit.button("🏛️ 마을에 전시 (명성↑·마을 장식)", UiKit.MINT.darkened(0.1),
				func(): _display_treasure(aid)))
		av.add_child(UiKit.card(acard))
	if not any_auction:
		av.add_child(UiKit.label("출품할 귀중품이 없어요. 조각·그림을 만들거나 장비를 모아보세요.", 14, UiKit.INK))
	content.add_child(av)

## 귀중품 경매: 시초가에 랜덤 배수를 곱해 낙찰(가끔 입찰 경쟁으로 대박).
func _auction_item(iid: String) -> void:
	var it := Database.item(iid)
	var base := int(it.get("base_price", 0))
	if base <= 0 or Player.item_count(iid) <= 0:
		return
	Player.remove_item(iid, 1)
	var war: bool = randf() < 0.18
	var mult := randf_range(2.0, 3.6) if war else randf_range(1.0, 1.9)
	mult *= 1.0 + Player.trade_discount() * 0.004
	var price := int(base * mult)
	Player.add_gold(price)
	Player.add_fame(2 + int(base / 2000))
	SfxManager.play("coin")
	var head := "🔥 입찰 경쟁 발생! 대박 낙찰!" if war else "🔨 낙찰 완료!"
	_show_dialog(head, "%s %s\n\n낙찰가 💰 %sG  (시초가의 %.1f배)" % [
		it.get("emoji", ""), it.get("name", ""), UiKit.fmt_gold(price), mult], "좋았어!")

## 걸작을 마을에 전시 — 명성 상승 + 마을 장식 추가(파는 대신 명예를 택한다).
func _display_treasure(iid: String) -> void:
	var it := Database.item(iid)
	if Player.item_count(iid) <= 0:
		return
	Player.remove_item(iid, 1)
	Player.decor += 1
	if _town and _town.has_method("add_decor"):
		_town.add_decor()
	var fame := 5 + int(int(it.get("base_price", 0)) / 500)
	Player.add_fame(fame)
	SfxManager.play("sparkle")
	_show_toast("🏛️ %s을(를) 마을에 전시했어요! 명성 +%d, 마을이 화사해졌어요." % [it.get("name", ""), fame])
	_rebuild()

func _venture_card(v: Dictionary) -> Control:
	var vid: String = v.id
	var produce_name: String = Database.item(v.produce).get("name", v.produce)
	var box := UiKit.vbox(6)
	var head := UiKit.hbox(8)
	head.add_child(UiKit.label("%s %s" % [v.icon, v.name], 18, UiKit.PURPLE, true))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.label("생산: %s" % produce_name, 13, UiKit.INK))
	box.add_child(head)
	if not Ventures.owns(vid):
		var locked: bool = Player.title_rank < int(v.get("rank", 0))
		if locked:
			var lb := UiKit.button("🔒 %s 작위 필요" % Database.title_by_rank(int(v.rank)).get("name", ""), UiKit.PURPLE_SOFT.darkened(0.2), Callable())
			lb.disabled = true
			box.add_child(lb)
		else:
			box.add_child(UiKit.label("운영권 가격 %sG" % UiKit.fmt_gold(int(v.cost)), 14, UiKit.INK))
			var buyb := UiKit.button("📜 운영권 인수", UiKit.GOLD.darkened(0.15), func(): if Ventures.buy(vid): _rebuild())
			buyb.disabled = Player.gold < int(v.cost)
			box.add_child(buyb)
		return UiKit.card(box)
	# 보유 중
	var st := Ventures.state(vid)
	var m: Dictionary = Ventures.manager_of(vid)
	var stock := int(st.get("stock", 0))
	if m.is_empty():
		box.add_child(UiKit.label("⚠️ 관리인이 없어 운영이 멈춰 있어요. 채용해 주세요!", 14, UiKit.DANGER))
	else:
		var auto_on: bool = bool(st.get("auto_sell", true))
		var mname: String = m.get("name", "")
		box.add_child(UiKit.label("%s 관리인 %s (%s) · 규모 Lv.%d" % [
			m.get("icon", "🧑"), mname, m.get("trait", m.get("tier", "")), Ventures.level_of(vid)], 13, UiKit.PURPLE))
		box.add_child(UiKit.label("%s · 하루 생산 %d개 · %s" % [
			m.get("tier", ""), Ventures.daily_output(vid),
			("🏪 마트 자동판매 ON (일수입 ~%sG)" % UiKit.fmt_gold(Ventures.daily_income_estimate(vid))) if auto_on else "📦 재고 적치 중"],
			14, UiKit.MINT.darkened(0.3)))
		box.add_child(UiKit.label("창고 재고: %s개 %s" % [UiKit.fmt_gold(stock), produce_name], 13, UiKit.INK))
		var brow := UiKit.hbox(6)
		brow.add_child(UiKit.button("🏪 마트판매 %s" % ("끄기" if auto_on else "켜기"), UiKit.PURPLE,
			func(): Ventures.toggle_auto_sell(vid); _rebuild()))
		var cb := UiKit.button("📦 재고 수령", UiKit.MINT.darkened(0.1), func(): Ventures.collect(vid); _rebuild())
		cb.disabled = stock <= 0
		brow.add_child(cb)
		box.add_child(brow)
		# 사업 확장(규모 레벨업 → 생산량 증가)
		var up_cost := Ventures.upgrade_cost(vid)
		var ub := UiKit.button("🏗️ 사업 확장 Lv.%d→%d (%sG)" % [
			Ventures.level_of(vid), Ventures.level_of(vid) + 1, UiKit.fmt_gold(up_cost)],
			UiKit.GOLD.darkened(0.1), func(): if Ventures.upgrade(vid): _rebuild())
		ub.disabled = Player.gold < up_cost
		box.add_child(ub)
	# 관리인 채용/교체
	var hrow := UiKit.hbox(6)
	var mlist := Ventures.managers()
	for ti in mlist.size():
		var mm: Dictionary = mlist[ti]
		var idx := ti
		var hb := UiKit.button("%s x%.1f\n%sG" % [mm.icon, float(mm.eff), UiKit.fmt_gold(int(mm.cost))],
			UiKit.PINK, func(): if Ventures.hire(vid, idx): _rebuild())
		hb.disabled = Player.gold < int(mm.cost)
		hrow.add_child(hb)
	box.add_child(UiKit.label("관리인 채용/승급:", 12, UiKit.INK))
	box.add_child(hrow)
	return UiKit.card(box)

func _deposit(amt: int) -> void:
	amt = min(amt, Player.gold)
	if amt <= 0: return
	Player.spend_gold(amt); Player.savings += amt
	Events.toast.emit("%sG 입금" % UiKit.fmt_gold(amt)); Events.player_changed.emit()

func _withdraw(amt: int) -> void:
	amt = min(amt, Player.savings)
	if amt <= 0: return
	Player.savings -= amt; Player.add_gold(amt)
	Events.toast.emit("%sG 출금" % UiKit.fmt_gold(amt))

func _commodity_row(iid: String) -> Control:
	var it := Database.item(iid)
	var price := Economy.price(iid)
	var pct := Economy.trend_pct(iid)
	var held := int(Player.market_holdings.get(iid, 0))
	var row := UiKit.vbox(4)
	var top := UiKit.hbox(8)
	top.add_child(UiKit.label("%s %s" % [it.get("emoji", ""), it.get("name", "")], 18, UiKit.PURPLE, true))
	top.add_child(UiKit.spacer())
	var arrow := "▲" if pct > 0.5 else ("▼" if pct < -0.5 else "▬")
	var col := UiKit.MINT.darkened(0.3) if pct > 0.5 else (UiKit.DANGER if pct < -0.5 else UiKit.INK)
	top.add_child(UiKit.label("%sG  %s%.1f%%" % [UiKit.fmt_gold(price), arrow, pct], 16, col))
	row.add_child(top)
	row.add_child(UiKit.label("보유 %d개" % held, 13, UiKit.INK))
	var btns := UiKit.hbox(6)
	var id = iid
	btns.add_child(UiKit.button("매수 x1", UiKit.MINT.darkened(0.1), func(): Economy.invest(id, 1)))
	btns.add_child(UiKit.button("매수 x10", UiKit.MINT.darkened(0.1), func(): Economy.invest(id, 10)))
	btns.add_child(UiKit.button("매도 x1", UiKit.PINK, func(): Economy.divest(id, 1)))
	btns.add_child(UiKit.button("매도 전량", UiKit.PINK, func(): Economy.divest(id, held)))
	row.add_child(btns)
	return UiKit.card(row)

# ====================================================================
#  탭: 가방
# ====================================================================
func build_inventory() -> void:
	_interior("home")
	_section("🧸 캐릭터")
	content.add_child(_player_status_card())
	_pet_section()
	_restaurant_section()
	content.add_child(UiKit.button("✨ 자동 장착 (가진 최고 장비)", UiKit.MINT.darkened(0.1), func(): _auto_equip()))
	_section("🎒 장비 · 강화")
	for slot in ["weapon", "shield", "armor"]:
		content.add_child(_equip_card(slot))
	content.add_child(_set_bonus_card())
	# 수제 장비(대장장이 제작) — 인스턴스별 부가옵션
	if not Player.crafted.is_empty():
		_section("🔨 수제 장비 (%d개)" % Player.crafted.size())
		var cv := UiKit.vbox(6)
		for inst in Player.crafted:
			var ci: Dictionary = inst
			var row := UiKit.hbox(8)
			var info := UiKit.vbox(2)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_child(UiKit.label(Player.crafted_name(ci), 17, UiKit.PURPLE, true))
			info.add_child(UiKit.label(Player.crafted_bonus_text(ci), 13, UiKit.MINT.darkened(0.3)))
			row.add_child(info)
			var uid: int = int(ci.uid)
			row.add_child(UiKit.button("장착", UiKit.GOLD.darkened(0.1), func(): Player.equip_crafted(uid); _rebuild()))
			cv.add_child(UiKit.card(row))
		content.add_child(cv)
	_section("🎒 소지품 (%d종)" % Player.inventory.size())
	if Player.inventory.is_empty():
		content.add_child(UiKit.label("가방이 비어 있습니다.", 16, UiKit.INK))
		return
	var loot_val := 0
	for iid in Player.inventory:
		if Database.item(iid).get("type", "") == "loot":
			loot_val += Economy.sell_price(iid) * Player.item_count(iid)
	if loot_val > 0:
		content.add_child(UiKit.button("💰 전리품 일괄 판매 (+%sG)" % UiKit.fmt_gold(loot_val),
			UiKit.GOLD.darkened(0.12), func(): _sell_all_loot()))
	# 보기 좋게 분류 정렬(장비→귀중품→음식→재료→전리품→기타, 그 안에서 가치순)
	var keys: Array = Player.inventory.keys()
	keys.sort_custom(func(a, b):
		var pa := _inv_sort_key(a); var pb := _inv_sort_key(b)
		if pa[0] != pb[0]: return pa[0] < pb[0]
		return pa[1] > pb[1])
	var iv := UiKit.vbox(6)
	for iid in keys:
		iv.add_child(_inv_row(iid))
	content.add_child(iv)

## 인벤토리 정렬 키: [분류 우선순위, 가치]
func _inv_sort_key(iid: String) -> Array:
	var it := Database.item(iid)
	var t: String = it.get("type", "")
	var order := {"weapon": 0, "shield": 0, "armor": 0, "treasure": 1, "food": 2, "consumable": 2, "material": 3, "commodity": 3, "loot": 4}
	var pri: int = order.get(t, 5)
	if it.has("slot"): pri = 0
	return [pri, int(it.get("base_price", 0))]

func _gear_score(it: Dictionary) -> float:
	return float(it.get("atk", 0)) + it.get("magic", 0) + it.get("def", 0) \
		+ it.get("hp", 0) * 0.3 + it.get("crit", 0) * 2.0

func _bonus_score(b: Dictionary) -> float:
	return float(b.get("atk", 0)) + b.get("magic", 0) + b.get("def", 0) \
		+ b.get("hp", 0) * 0.3 + b.get("crit", 0) * 2.0 + b.get("heal", 0) * 0.5 + b.get("mp", 0) * 0.1

func _auto_equip() -> void:
	var changed := 0
	for slot in ["weapon", "shield", "armor"]:
		# 현재 장착 점수(수제면 부가옵션·강화 포함)
		var cur: String = Player.equipment.get(slot, "")
		var cur_score := -1.0
		if cur != "":
			cur_score = _gear_score(Database.item(cur)) + _bonus_score(Player.enchant.get(slot, {}))
			cur_score += _gear_score(Database.item(cur)) * 0.1 * int(Player.enhance.get(slot, 0))
		# 가방의 일반 장비 후보
		var best_base := ""
		var best_base_score := cur_score
		for iid in Player.inventory.keys():
			var it := Database.item(iid)
			if it.get("slot", "") == slot:
				var sc := _gear_score(it)
				if sc > best_base_score:
					best_base_score = sc; best_base = iid
		# 수제 장비 후보(부가옵션·강화 포함)
		var best_uid := -1
		var best_craft_score := cur_score
		for inst in Player.crafted:
			var ci: Dictionary = inst
			var bit := Database.item(ci.id)
			if bit.get("slot", "") == slot:
				var sc := _gear_score(bit) + _bonus_score(ci.get("bonus", {}))
				sc += _gear_score(bit) * 0.1 * int(ci.get("enh", 0))
				if sc > best_craft_score:
					best_craft_score = sc; best_uid = int(ci.uid)
		# 더 좋은 쪽으로 교체
		if best_uid >= 0 and best_craft_score >= best_base_score and best_craft_score > cur_score:
			Player.equip_crafted(best_uid); changed += 1
		elif best_base != "" and best_base_score > cur_score:
			Player.equip(best_base); changed += 1
	if changed > 0:
		Events.toast.emit("최고 장비로 교체했어요! (%d칸)" % changed)
	else:
		Events.toast.emit("이미 최고의 장비를 착용 중이에요!")

func _set_appearance(i: int) -> void:
	Player.appearance = i
	SfxManager.play("sparkle")
	if _town and _town.has_method("refresh_player_look"):
		_town.refresh_player_look()
	Events.player_changed.emit()

func _pet_section() -> void:
	_section("🎀 외형 & 펫")
	var v := UiKit.vbox(6)
	# 외형 커스터마이즈
	v.add_child(UiKit.label("🎀 외형 (머리스타일·색·의상·액세서리)", 15, UiKit.PURPLE, true))
	var ag := GridContainer.new(); ag.columns = 6
	ag.add_theme_constant_override("h_separation", 4); ag.add_theme_constant_override("v_separation", 4)
	for i in 12:
		var path := "res://assets/sprites/player_%d.png" % i
		if not ResourceLoader.exists(path):
			continue
		var ai := i
		var cell := UiKit.vbox(2)
		var holder := CenterContainer.new(); holder.add_child(UiKit.sprite(path, 48))
		cell.add_child(holder)
		var b := UiKit.button("✓" if Player.appearance == i else "선택",
			UiKit.GOLD.darkened(0.1) if Player.appearance == i else UiKit.PURPLE_SOFT.darkened(0.2),
			func(): _set_appearance(ai))
		b.add_theme_font_size_override("font_size", 12)
		cell.add_child(b)
		ag.add_child(cell)
	v.add_child(ag)
	var names := {"cat": "🐱 고양이", "dog": "🐶 강아지", "slime": "🟢 슬라임", "bird": "🐦 작은새",
		"fox": "🦊 여우", "rabbit": "🐰 토끼", "dragon": "🐲 아기용"}
	var cur: String = Player.pet
	v.add_child(UiKit.label("현재 펫: %s" % (names.get(cur, "없음")), 16, UiKit.PURPLE, true))
	if cur != "":
		v.add_child(UiKit.label("💞 친밀도 Lv.%d — 사냥 골드 +%d%% (함께할수록 ↑)" % [
			Player.pet_level(), int((Player.pet_gold_mult() - 1.0) * 100)], 14, UiKit.MINT.darkened(0.3)))
	var grid := GridContainer.new(); grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6); grid.add_theme_constant_override("v_separation", 6)
	for pid in ["cat", "dog", "slime", "bird", "fox", "rabbit", "dragon"]:
		var ppid: String = pid
		var cell := UiKit.vbox(2)
		var spr := UiKit.sprite("res://assets/town/pet_%s.png" % pid, 56)
		var holder := CenterContainer.new(); holder.add_child(spr)
		cell.add_child(holder)
		var b := UiKit.button("함께!" if cur != pid else "✓", UiKit.MINT.darkened(0.1) if cur != pid else UiKit.GOLD.darkened(0.1),
			func(): _adopt_pet(ppid))
		b.add_theme_font_size_override("font_size", 14)
		cell.add_child(b)
		grid.add_child(UiKit.card(cell))
	v.add_child(grid)
	if cur != "":
		v.add_child(UiKit.button("펫과 잠시 떨어지기", UiKit.PURPLE_SOFT.darkened(0.2), func(): _adopt_pet("")))
	content.add_child(UiKit.card(v))

func _adopt_pet(pid: String) -> void:
	Player.pet = pid
	SfxManager.play("sparkle" if pid != "" else "button")
	if pid != "":
		Events.toast.emit("새 친구가 함께합니다! 🐾")
	Events.player_changed.emit()

## 장비 세트 효과 안내 카드(활성 세트 + 진행 상황).
func _set_bonus_card() -> Control:
	var counts := Player.equipped_sets()
	var v := UiKit.vbox(4)
	v.add_child(UiKit.label("🧩 장비 세트 효과", 16, UiKit.PURPLE, true))
	var stat_kr := {"atk": "공격", "def": "방어", "hp": "체력", "magic": "마법", "crit": "치명"}
	for sid in Player.SET_DEFS:
		var d: Dictionary = Player.SET_DEFS[sid]
		var c: int = int(counts.get(sid, 0))
		var line := "%s  (%d/3)" % [d.name, c]
		var col: Color = UiKit.MINT.darkened(0.3) if c >= 2 else UiKit.INK
		# 활성 보너스 요약
		var parts: Array = []
		if c >= 2:
			for k in d.b2: parts.append("%s+%d" % [stat_kr.get(k, k), int(d.b2[k])])
		if c >= 3:
			for k in d.b3: parts.append("%s+%d" % [stat_kr.get(k, k), int(d.b3[k])])
		if not parts.is_empty():
			line += " — " + ", ".join(parts)
		v.add_child(UiKit.label(line, 13, col))
	return UiKit.card(v)

func _equip_card(slot: String) -> Control:
	var name_map := {"weapon": "무기", "shield": "방패", "armor": "갑옷"}
	var iid: String = Player.equipment.get(slot, "")
	var v := UiKit.vbox(6)
	if iid == "":
		v.add_child(UiKit.label("%s: (없음)" % name_map[slot], 18, UiKit.INK))
		return UiKit.card(v)
	var it := Database.item(iid)
	var lvl := int(Player.enhance.get(slot, 0))
	var forged_tag := "🔨" if int(Player.equip_uid.get(slot, 0)) > 0 else ""
	var top := UiKit.hbox(8)
	top.add_child(UiKit.label("%s: %s%s %s %s" % [
		name_map[slot], forged_tag, it.get("emoji", ""), it.get("name", ""),
		("+%d" % lvl) if lvl > 0 else ""], 18, UiKit.PURPLE, true))
	top.add_child(UiKit.spacer())
	var s := slot
	top.add_child(UiKit.button("해제", UiKit.PURPLE_SOFT.darkened(0.25), func(): Player.unequip(s)))
	v.add_child(top)
	# 부여된 인챈트 표시
	var ench: Dictionary = Player.enchant.get(slot, {})
	if not ench.is_empty():
		var et := ""
		for k in ench: et += "🔮 %s +%s  " % [k, ench[k]]
		v.add_child(UiKit.label(et, 14, UiKit.MINT.darkened(0.3)))
	# 강화 버튼
	var c := Player.enhance_cost(slot)
	var mat_txt := "철광석 %d" % int(c.iron_ore)
	if int(c.mythril) > 0: mat_txt += ", 미스릴 %d" % int(c.mythril)
	v.add_child(UiKit.button("⚒️ 강화 +%d→+%d  (%sG, %s)" % [lvl, lvl + 1, UiKit.fmt_gold(int(c.gold)), mat_txt],
		UiKit.GOLD.darkened(0.15), func(): Player.enhance_equip(s)))
	v.add_child(UiKit.button("🔮 인챈트  (500G, 마력가루 3 · 랜덤 부여)",
		UiKit.PURPLE, func(): Player.enchant_equip(s)))
	return UiKit.card(v)

func _inv_row(iid: String) -> Control:
	var it := Database.item(iid)
	var qty := Player.item_count(iid)
	var row := UiKit.hbox(8)
	var info := UiKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UiKit.label("%s %s x%d" % [it.get("emoji", ""), it.get("name", ""), qty], 18, UiKit.PURPLE, true))
	var desc := ""
	for k in ["atk", "magic", "def", "hp", "crit", "heal"]:
		if it.has(k): desc += "%s+%s " % [k, it[k]]
	info.add_child(UiKit.label("%s · 판매가 %sG" % [desc, UiKit.fmt_gold(Economy.sell_price(iid))], 13, UiKit.INK))
	row.add_child(info)
	var id = iid
	var typ: String = it.get("type", "")
	if typ in ["weapon", "shield", "armor"]:
		row.add_child(UiKit.button("장착", UiKit.MINT.darkened(0.1), func(): Player.equip(id)))
	elif typ in ["food", "consumable"]:
		row.add_child(UiKit.button("사용", UiKit.MINT.darkened(0.1), func(): _eat(id)))
	row.add_child(UiKit.button("판매", UiKit.GOLD.darkened(0.15), func(): _sell(id, 1)))
	return UiKit.card(row)

func _buy_item(iid: String) -> void:
	var price := Economy.buy_price(iid)
	if Player.spend_gold(price):
		Player.add_item(iid, 1)
		SfxManager.coin()
		Events.toast.emit("%s 구매!" % Database.item(iid).get("name", iid))

# 떠돌이 상인: 매일 새로 입고되는 특가 상품
const SHOP_POOL := ["mythril", "gemstone", "silver_ore", "ancient_rune", "dragon_scale",
	"magic_dust", "potion_big", "potion_mega", "mana_potion", "golden_crop", "coal", "herb"]
var _shop_day: int = -1
var _shop_offers: Array = []

## 세이브 로드/새 게임 시 회전형 임시 상태 초기화(이전 플레이 잔여 데이터 방지).
func _reset_transients() -> void:
	_shop_day = -1; _shop_offers = []
	_bounty_day = -1; _bounties = []
	_dungeons = []

func _ensure_shop() -> void:
	if _shop_day == Economy.day and not _shop_offers.is_empty():
		return
	_shop_day = Economy.day
	_shop_offers = []
	var pool := SHOP_POOL.duplicate()
	pool.shuffle()
	for i in min(4, pool.size()):
		var iid: String = pool[i]
		var qty := randi_range(1, 3)
		var base := Economy.price(iid) * qty
		var price := int(max(1, base * randf_range(0.75, 0.92)))   # 15~25% 할인
		_shop_offers.append({"id": iid, "qty": qty, "base": base, "price": price, "sold": false})

func _buy_offer(o: Dictionary) -> void:
	if o.get("sold", false):
		return
	if Player.spend_gold(int(o.price)):
		Player.add_item(String(o.id), int(o.qty))
		o["sold"] = true
		SfxManager.coin()
		Events.toast.emit("%s x%d 구매!" % [Database.item(o.id).get("name", o.id), int(o.qty)])
		_rebuild()

func _sell_all_loot() -> void:
	var total := 0
	for iid in Player.inventory.keys():
		if Database.item(iid).get("type", "") == "loot":
			var q := Player.item_count(iid)
			total += Economy.sell_price(iid) * q
			Player.remove_item(iid, q)
	if total > 0:
		Player.add_gold(total)
		SfxManager.coin()
		Events.toast.emit("전리품 일괄 판매 +%sG" % UiKit.fmt_gold(total))

func _sell(iid: String, qty: int) -> void:
	if Player.remove_item(iid, qty):
		var g := Economy.sell_price(iid) * qty
		Player.add_gold(g)
		SfxManager.coin()
		Events.toast.emit("%s 판매 +%dG" % [Database.item(iid).get("name", ""), g])

# ====================================================================
#  탭: 시스템
# ====================================================================
## 행운의 룰렛 1회 — 결과를 연출과 함께 보여준다.
func _do_spin() -> void:
	var res := Player.claim_spin()
	if not res.get("ok", false):
		_show_toast("오늘은 이미 룰렛을 돌렸어요!")
		return
	SfxManager.play("coin")
	SaveManager.save_game("main", true)   # 결과 즉시 저장(되돌리기 방지)
	_show_dialog("🎰 행운의 룰렛!", "두구두구... 🎉\n\n%s\n에 당첨됐어요!" % res.get("label", ""), "야호!")

## 시즌 패스 — 플레이로 포인트를 모아 무료 보상을 단계별로 받는다(과금 없음).
func _pass_section() -> void:
	_section("🎟️ 시즌 패스 (무료)")
	var v := UiKit.vbox(8)
	v.add_child(UiKit.label("모험·일·거래 등 무엇을 하든 포인트가 쌓여요. %d회차 진행 중 (보상 ↑)" % Player.pass_cycle, 14, UiKit.INK))
	var cur_tier := Player.pass_tier
	var need := PassManager.threshold(cur_tier) if cur_tier < PassManager.TIERS else PassManager.threshold(PassManager.TIERS - 1)
	var prev := PassManager.threshold(cur_tier - 1) if cur_tier > 0 else 0
	v.add_child(_mini_bar("🎟️ 패스 포인트", Player.pass_points, need, UiKit.PURPLE))
	v.add_child(UiKit.label("단계 %d / %d · 누적 %s p" % [cur_tier, PassManager.TIERS, UiKit.fmt_gold(Player.pass_points)], 13, UiKit.INK))
	if PassManager.can_claim():
		v.add_child(UiKit.button("🎁 %d단계 보상 받기 — %s" % [cur_tier + 1, PassManager.reward_label(cur_tier)],
			UiKit.GOLD.darkened(0.12), func():
				var d := PassManager.claim_next()
				if d != "":
					SfxManager.play("coin")
					_show_toast("🎟️ 패스 보상 획득: %s" % d)
				_rebuild()))
	else:
		v.add_child(UiKit.label("다음 보상: %s  (%d p 필요)" % [
			PassManager.reward_label(cur_tier), need - Player.pass_points], 14, UiKit.MINT.darkened(0.3)))
	# 다음 3단계 미리보기
	var preview := ""
	for i in range(cur_tier, min(cur_tier + 3, PassManager.TIERS)):
		preview += "· %d단계: %s\n" % [i + 1, PassManager.reward_label(i)]
	if preview != "":
		v.add_child(UiKit.label(preview.strip_edges(), 12, UiKit.INK))
	content.add_child(UiKit.card(v, Color("#F3EEFA")))

func build_system() -> void:
	_section("👤 계정")
	var av := UiKit.vbox(6)
	av.add_child(UiKit.label("상태: %s" % ("로그인됨" if SaveManager.signed_in else "게스트"), 18, UiKit.PURPLE, true))
	av.add_child(UiKit.label("%s · %s" % [SaveManager.account_name, SaveManager.provider_label()], 15, UiKit.INK))
	if SaveManager.signed_in:
		av.add_child(UiKit.button("☁️ 클라우드 동기화", UiKit.MINT.darkened(0.1), func(): SaveManager.sync_now()))
		av.add_child(UiKit.button("로그아웃", UiKit.PURPLE_SOFT.darkened(0.25), func(): SaveManager.sign_out()))
	else:
		av.add_child(UiKit.button("🔑 구글 로그인", UiKit.PINK, func(): SaveManager.sign_in_google()))
	content.add_child(UiKit.card(av))

	# 출석 보상
	_section("🎁 출석 보상")
	var dv := UiKit.vbox(6)
	dv.add_child(UiKit.label("연속 출석 %d일차 — 매일 접속하면 보너스가 커집니다!" % max(1, Player.daily_streak), 15, UiKit.INK))
	if Player.daily_available():
		var nb := UiKit.button("🎁 오늘의 보상 받기", UiKit.GOLD.darkened(0.12), func():
			var r := Player.claim_daily()
			if not r.is_empty():
				var msg := "연속 %d일차!\n💰 +%sG · SP +%d · 명성 +%d" % [Player.daily_streak, UiKit.fmt_gold(int(r.gold)), int(r.sp), int(r.fame)]
				if r.item != "": msg += "\n📦 %s x3" % Database.item(r.item).get("name", "")
				SfxManager.play("coin")
				_show_dialog("🎁 출석 완료!", msg, "고마워요!"))
		dv.add_child(nb)
	else:
		dv.add_child(UiKit.label("✅ 오늘 보상을 받았습니다. 내일 또 만나요!", 15, UiKit.MINT.darkened(0.3)))
	# 행운의 룰렛(하루 1회 무료)
	dv.add_child(UiKit.label("🎰 행운의 룰렛 — 하루 한 번 무료로 돌려요!", 14, UiKit.PURPLE, true))
	if Player.spin_available():
		dv.add_child(UiKit.button("🎰 룰렛 돌리기!", UiKit.PINK, func(): _do_spin()))
	else:
		dv.add_child(UiKit.label("✅ 오늘 룰렛 완료. 내일 또 도전!", 14, UiKit.MINT.darkened(0.3)))
	content.add_child(UiKit.card(dv))

	# 시즌 패스(무료 보상 트랙)
	_pass_section()

	# 마을 친구(주민 친밀도)
	_section("💗 마을 친구")
	var fv := UiKit.vbox(6)
	fv.add_child(UiKit.label("주민을 탭해 대화하거나 선물하면 친해져요. 좋아하는 음식이나 걸작을 주면 더 좋아해요! (각 하루 1회)", 14, UiKit.INK))
	# 인벤토리에서 가장 값진 걸작(조각·그림 등)을 골라 선물 후보로
	var best_mp := ""
	var best_mp_price := 0
	for iid in Player.inventory.keys():
		var mit := Database.item(iid)
		if mit.get("type", "") == "treasure":
			var pp := int(mit.get("base_price", 0))
			if pp > best_mp_price:
				best_mp_price = pp; best_mp = iid
	for info in TownMap.NPC_INFO:
		var nid: String = info.id
		var lvl: int = int(Player.npc_bond.get(nid, 0))
		var hearts := "💗".repeat(clampi(int((lvl + 4) / 5), 0, 4))
		if hearts == "": hearts = "🤍"
		var fav: String = info.get("fav", "bread")
		var fav_name: String = Database.item(fav).get("name", fav)
		var v := UiKit.vbox(2)
		var row := UiKit.hbox(8)
		var lab := UiKit.label("%s  %s  (친밀도 %d)" % [info.name, hearts, lvl], 16, UiKit.PURPLE)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lab)
		# 좋아하는 음식이 있으면 그것으로(+3), 없으면 빵으로(+2) 선물
		var gifted_today: bool = int(Player.npc_gift_day.get(nid, -1)) == Economy.day
		var has_fav: bool = Player.item_count(fav) > 0
		var has_bread: bool = Player.item_count("bread") > 0
		var gitem: String = fav if has_fav else "bread"
		var ggain: int = 3 if has_fav else 2
		var glabel: String = ("🎁 %s 선물 💕" % fav_name) if has_fav else "🎁 빵 선물"
		var gb := UiKit.button(glabel, UiKit.PINK, func(): _gift_npc(nid, gitem, ggain))
		gb.disabled = gifted_today or (not has_fav and not has_bread)
		row.add_child(gb)
		v.add_child(row)
		v.add_child(UiKit.label("%s · 최애: %s" % [info.get("trait", ""), fav_name], 12, UiKit.INK))
		# 걸작 선물(있을 때만) — 친밀도 대폭 + 답례
		if best_mp != "":
			var mpb := UiKit.button("🎁 걸작 선물: %s (친밀도 대폭 + 답례!)" % Database.item(best_mp).get("name", ""),
				UiKit.GOLD.darkened(0.12), func(): _gift_masterpiece(nid))
			mpb.disabled = gifted_today
			v.add_child(mpb)
		fv.add_child(v)
	content.add_child(UiKit.card(fv))

	_section("💾 세이브")
	var sv := UiKit.vbox(6)
	sv.add_child(UiKit.label("마지막 저장: %s" % SaveManager.last_saved_label(), 13, UiKit.INK))
	sv.add_child(UiKit.label("백그라운드 전환·90초 주기 자동 저장 · 손상 시 백업 자동 복구", 12, UiKit.PURPLE))
	sv.add_child(UiKit.button("저장하기", UiKit.MINT.darkened(0.1), func(): SaveManager.save_game("main")))
	sv.add_child(UiKit.button("불러오기", UiKit.PURPLE, func(): SaveManager.load_game("main")))
	sv.add_child(UiKit.button("저장 삭제", UiKit.DANGER, func(): SaveManager.delete_save("main")))
	content.add_child(UiKit.card(sv))

	# 마을 경영(마을회관)
	_village_section()

	_section("👑 작위 승급")
	var tv := UiKit.vbox(6)
	tv.add_child(UiKit.label("현재 작위: %s" % Player.title_name(), 20, UiKit.PURPLE, true))
	tv.add_child(UiKit.label("현재 효과: 💰수입 ×%.2f · ⚔️전투 ×%.2f" % [
		Player.title_perk("income"), Player.title_perk("combat")], 14, UiKit.MINT.darkened(0.3)))
	var next := Database.title_by_rank(Player.title_rank + 1)
	if next.is_empty():
		tv.add_child(UiKit.label("✨ 신의 경지에 도달했습니다! 최고 작위입니다.", 16, UiKit.GOLD.darkened(0.2)))
	else:
		tv.add_child(UiKit.label("다음: %s — 필요 명성 %s, 비용 %sG\n→ 수입 ×%.2f · 전투 ×%.2f 로 상승" % [
			next.name, UiKit.fmt_gold(int(next.fame)), UiKit.fmt_gold(int(next.cost)),
			float(next.get("perk_income", 1.0)), float(next.get("perk_combat", 1.0))], 15, UiKit.INK))
		tv.add_child(UiKit.label("보유 명성 %s / 골드 %s" % [
			UiKit.fmt_gold(Player.fame), UiKit.fmt_gold(Player.gold)], 14, UiKit.INK))
		var b := UiKit.button("👑 승급하기", UiKit.GOLD.darkened(0.15), func(): Player.promote())
		b.disabled = not Player.can_promote()
		tv.add_child(b)
	content.add_child(UiKit.card(tv))

	# 통계
	_section("📊 통계")
	var st := StatsManager.stats
	var labels := {
		"monsters_killed": "처치한 몬스터", "named_killed": "네임드 처치",
		"gold_earned_total": "누적 골드 획득", "crafts": "제작 횟수",
		"harvests": "수확량", "quests_done": "완료한 의뢰",
		"max_fame": "최고 명성", "arena_wins": "아레나 승리", "dungeons_cleared": "던전 클리어",
	}
	var stv := UiKit.vbox(4)
	for k in labels:
		stv.add_child(UiKit.label("%s: %s" % [labels[k], UiKit.fmt_gold(int(st.get(k, 0)))], 15, UiKit.INK))
	content.add_child(UiKit.card(stv))

	# 업적
	var done := StatsManager.unlocked.size()
	_section("🏅 업적 (%d / %d)" % [done, Database.achievements.size()])
	var av2 := UiKit.vbox(6)
	for a in Database.achievements:
		av2.add_child(_achievement_row(a))
	content.add_child(av2)

	_section("⚙️ 설정")
	var snd := UiKit.vbox(6)
	snd.add_child(UiKit.button("효과음: %s" % ("켜짐 🔊" if SfxManager.sfx_on else "꺼짐 🔇"),
		UiKit.MINT.darkened(0.1), func(): SfxManager.toggle_sfx()))
	snd.add_child(UiKit.button("배경음악: %s" % ("켜짐 🎵" if SfxManager.bgm_on else "꺼짐 🔇"),
		UiKit.PURPLE, func(): SfxManager.toggle_bgm()))
	snd.add_child(UiKit.label("🔠 글자 크기 (현재 %d%%)" % int(UiKit.text_scale * 100), 15, UiKit.PURPLE, true))
	var tr := UiKit.hbox(6)
	tr.add_child(UiKit.button("작게", UiKit.PURPLE_SOFT.darkened(0.2), func(): SfxManager.set_text_scale(0.9)))
	tr.add_child(UiKit.button("보통", UiKit.PURPLE_SOFT.darkened(0.2), func(): SfxManager.set_text_scale(1.0)))
	tr.add_child(UiKit.button("크게", UiKit.PURPLE_SOFT.darkened(0.2), func(): SfxManager.set_text_scale(1.2)))
	snd.add_child(tr)
	snd.add_child(UiKit.button("✨ 모션 줄이기: %s" % ("켜짐" if UiKit.reduce_motion else "꺼짐"),
		UiKit.PURPLE_SOFT.darkened(0.2), func(): SfxManager.set_reduce_motion(not UiKit.reduce_motion)))
	content.add_child(UiKit.card(snd))

	# 이야기 일지(지나온 서사)
	_section("📖 이야기 일지")
	var sl := UiKit.vbox(6)
	sl.add_child(UiKit.label("평민에서 신으로 나아가는 여정의 기록.", 14, UiKit.INK))
	var any_story := false
	for t in Database.titles:
		if int(t.rank) <= Player.title_rank and int(t.rank) > 0:
			var story: String = TITLE_STORY.get(t.id, "")
			if story != "":
				any_story = true
				var e := UiKit.vbox(2)
				e.add_child(UiKit.label("👑 %s" % t.name, 16, UiKit.PURPLE, true))
				e.add_child(UiKit.label(story, 14, UiKit.INK))
				sl.add_child(UiKit.card(e, Color("#FFF6E0")))
	if not any_story:
		sl.add_child(UiKit.label("아직 시작에 불과합니다. 작위를 올려 이야기를 만들어가세요!", 14, UiKit.INK))
	content.add_child(UiKit.card(sl))

	_section("❓ 도움말")
	var hv := UiKit.vbox(6)
	hv.add_child(UiKit.button("📖 게임 가이드 보기", UiKit.PURPLE, func(): _show_help()))
	content.add_child(UiKit.card(hv))

	_section("ℹ️ 정보")
	var iv := UiKit.vbox(4)
	iv.add_child(UiKit.label("LifeGame — 귀여운 라이프 RPG\n자동 저장(백그라운드 전환·90초 주기). 실시간 12초 = 게임 1일.\n과금 요소 없음 · 죽지 않아요(기절 후 회복).", 14, UiKit.INK))
	content.add_child(UiKit.card(iv))

func _show_help() -> void:
	_show_dialog("📖 게임 가이드",
		"🏠 마을 맵에서 건물을 눌러 이동·입장해요. 조이스틱으로도 걸어다녀요.\n" +
		"🗺️ 여행 안내판(또는 모험 탭)에서 월드맵을 열어 여러 지역을 자유롭게 다니며 사냥·채집해요.\n" +
		"⚡ 전투 중 '자동' 버튼으로 알아서 싸우고, 마나 부족 스킬은 자동으로 비활성화돼요.\n" +
		"⚔️ 사냥터에서 전투! 지면 기절할 뿐, 마을에서 회복돼요(스트레스 없이).\n" +
		"🔄 자동 사냥/⚡던전 소탕으로 편하게 모을 수 있어요.\n" +
		"💼 직업을 바꿔 스킬을 키우고, 대장장이·요리·농사·연금·채굴·조각으로 돈을 벌어요.\n" +
		"🏪 [시장]에서 운영권을 사고 관리인을 채용하면 농장·가게가 자동으로 굴러가요. 마트판매를 켜면 NPC가 사가서 골드가 쌓여요!\n" +
		"🍳 요리를 만들면 일시적으로 능력이 오르고, ⚔️ 기사는 검기·검강을 익힐 수 있어요.\n" +
		"🎨 조각사·화가로 걸작을 만들어 🔨경매장에 팔거나, 주민에게 선물(친밀도 대폭+답례), 마을에 전시(명성↑)해요.\n" +
		"⚒️ 대장장이가 만든 장비엔 숙련도에 따라 랜덤 옵션이 붙어요. 🏟️아레나 연승하면 챔피언 장비 등 보상 상자!\n" +
		"📈 시장에서 시세를 읽고 투자·저축·부동산으로 부를 불려요.\n" +
		"🎟️ 시즌 패스로 플레이만 해도 무료 보상! 🎰하루 1회 룰렛, 🛒떠돌이 상인 특가, 🎯현상수배 토벌도 챙기세요.\n" +
		"🧩 같은 세트 장비를 맞추면 세트 효과로 더 강해져요.\n" +
		"📜 의뢰·업적·도감·이벤트로 보상을, 🐾 펫과 함께 모험해요.\n" +
		"🌸 계절(봄·여름·가을·겨울)마다 분위기·보너스가 바뀌고 축제가 열려요!\n" +
		"💗 마을 주민을 탭해 대화하면 친구가 되어 선물을 받아요.\n" +
		"✨ 가끔 황금·거대·사나운 몬스터가 등장 — 쓰러뜨리면 큰 보상!\n" +
		"👑 명성과 골드를 모아 작위를 올리면 마을이 영주성→황궁으로 성장!\n" +
		"💾 자동 저장되니 앱을 닫아도 안심하세요.", "알겠어요!")

## 친구 패널에서 주민에게 음식을 선물한다(좋아하는 음식이면 보너스).
func _gift_npc(nid: String, item_id: String, gain: int) -> void:
	var res := Player.gift_npc(nid, item_id, gain)
	if not res.get("ok", false):
		_show_toast("오늘은 이미 선물했어요. 내일 또 만나요!" if res.get("reason", "") == "done" else "선물할 음식이 없어요.")
		return
	SfxManager.play("sparkle")
	var rw: String = res.get("reward", "")
	var extra := " 정말 좋아해요! 💕" if gain >= 3 else ""
	_show_toast("🎁 선물 전달!%s 친밀도가 올랐어요.%s" % [extra, (" " + rw) if rw != "" else ""])
	_rebuild()

## 가장 값진 걸작을 주민에게 선물 — 친밀도 대폭 + 상응하는 답례.
func _gift_masterpiece(nid: String) -> void:
	var best := ""
	var bestp := 0
	for iid in Player.inventory.keys():
		var it := Database.item(iid)
		if it.get("type", "") == "treasure":
			var p := int(it.get("base_price", 0))
			if p > bestp:
				bestp = p; best = iid
	if best == "":
		_show_toast("선물할 걸작이 없어요.")
		return
	var res := Player.gift_masterpiece(nid, best)
	if not res.get("ok", false):
		_show_toast("오늘은 이미 선물했어요. 내일 또 만나요!" if res.get("reason", "") == "done" else "선물할 걸작이 없어요.")
		return
	SfxManager.play("fanfare")
	var bi: String = res.get("back_item", "")
	var biname: String = Database.item(bi).get("name", "") if bi != "" else ""
	var rw: String = res.get("reward", "")
	_show_dialog("🎁 걸작 선물!",
		"%s을(를) 선물했어요!\n친밀도 +%d 💗%s\n\n감격한 주민이 답례로\n💰 %sG%s 를 주었어요!" % [
			Database.item(best).get("name", ""), int(res.get("gain", 0)),
			("\n" + rw) if rw != "" else "",
			UiKit.fmt_gold(int(res.get("back_gold", 0))),
			("\n📦 " + biname) if bi != "" else ""], "흐뭇해요!")
	_rebuild()

func _achievement_row(a: Dictionary) -> Control:
	var got := StatsManager.is_unlocked(a.id)
	var v := UiKit.vbox(4)
	var head := UiKit.hbox(8)
	head.add_child(UiKit.label(("🏅 " if got else "🔒 ") + a.name, 18,
		UiKit.GOLD.darkened(0.2) if got else UiKit.INK, true))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.label("달성!" if got else "%d%%" % int(StatsManager.progress(a) * 100), 14,
		UiKit.MINT.darkened(0.3) if got else UiKit.INK))
	v.add_child(head)
	v.add_child(UiKit.label("%s · 보상 SP+%d, %dG, 명성+%d" % [
		a.desc, int(a.get("sp", 0)), int(a.get("gold", 0)), int(a.get("fame", 0))], 13, UiKit.INK))
	if not got:
		var pb := ProgressBar.new()
		pb.max_value = 1.0; pb.value = StatsManager.progress(a); pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 12)
		var fg := StyleBoxFlat.new(); fg.bg_color = UiKit.PURPLE; fg.set_corner_radius_all(6)
		var bg := StyleBoxFlat.new(); bg.bg_color = Color("#EADFF2"); bg.set_corner_radius_all(6)
		pb.add_theme_stylebox_override("fill", fg); pb.add_theme_stylebox_override("background", bg)
		v.add_child(pb)
	return UiKit.card(v, UiKit.CREAM if not got else Color("#FFF6E0"))

# ====================================================================
#  매일 처리: 부동산 임대 수익 등
# ====================================================================
func _on_day(day: int) -> void:
	var income := _daily_income()
	if income > 0:
		Player.add_gold(income)
	_maybe_event(day)

# ====================================================================
#  토스트
# ====================================================================
func _show_toast(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)

# ====================================================================
#  시작 화면 / 다이얼로그 / 튜토리얼
# ====================================================================
func _show_start_screen() -> void:
	_modal_open = true
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = UiKit.PINK_SOFT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var box := UiKit.vbox(16)
	box.custom_minimum_size = Vector2(420, 0)
	center.add_child(box)
	var t := UiKit.label("🌸 LifeGame", 48, UiKit.PURPLE, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var sub := UiKit.label("귀여운 라이프 RPG", 20, UiKit.INK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var pc := CenterContainer.new()
	var psp := UiKit.sprite(Player.sprite_path(), 140)
	pc.add_child(psp)
	box.add_child(pc)
	var pbob := create_tween().set_loops()
	pbob.tween_property(psp, "position:y", -8.0, 0.8).as_relative().set_trans(Tween.TRANS_SINE)
	pbob.tween_property(psp, "position:y", 8.0, 0.8).as_relative().set_trans(Tween.TRANS_SINE)
	if SaveManager.has_save("main"):
		box.add_child(UiKit.button("▶ 이어하기", UiKit.MINT.darkened(0.1), func():
			SaveManager.load_game("main")
			_reset_transients()
			if _town: _town.refresh_all()   # 마을 비주얼을 불러온 진행도에 맞춤
			layer.queue_free(); _modal_open = false; _switch_tab(0)
			_update_badges()
			_grant_offline()))
	box.add_child(UiKit.button("✨ 새 게임", UiKit.PINK, func():
		Player.reset_new_game()
		QuestManager._fill_all()
		StatsManager.from_dict({})
		Economy.day = 0; Economy.quarter = 0
		_reset_transients()
		if _town: _town.refresh_all()   # 이전 플레이의 장식/성 비주얼 초기화
		layer.queue_free(); _modal_open = false; _switch_tab(0)
		_start_tutorial()))
	if SaveManager.has_save("main"):
		box.add_child(UiKit.button("🗑 저장 삭제", UiKit.DANGER.lightened(0.1), func():
			SaveManager.delete_save("main")
			layer.queue_free(); _modal_open = false; _show_start_screen()))
	# 인트로 페이드인
	center.modulate.a = 0.0
	create_tween().tween_property(center, "modulate:a", 1.0, 0.5)

## 단순 안내 다이얼로그. on_close는 닫을 때 호출.
func _show_dialog(title_text: String, body_text: String, btn: String = "확인", on_close: Callable = Callable()) -> void:
	_modal_open = true
	var layer := CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.3, 0.25, 0.36, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := UiKit.panel(UiKit.CREAM)
	panel.custom_minimum_size = Vector2(440, 0)
	var v := UiKit.vbox(12)
	panel.add_child(v)
	center.add_child(panel)
	v.add_child(UiKit.label(title_text, 26, UiKit.PURPLE, true))
	v.add_child(UiKit.label(body_text, 17, UiKit.INK))
	v.add_child(UiKit.button(btn, UiKit.PINK, func():
		layer.queue_free()
		_modal_open = false
		_rebuild()
		if on_close.is_valid(): on_close.call()))

# ---- 마을 랜덤 이벤트 ----
var _last_event_day := -999

func _maybe_event(day: int) -> void:
	if _modal_open or Database.events.is_empty():
		return
	if day - _last_event_day >= 18 and randf() < 0.28:
		_last_event_day = day
		_random_event()

func _random_event() -> void:
	if _modal_open or Database.events.is_empty():
		return
	_show_event(Database.events[randi() % Database.events.size()])

## 계절이 바뀌면 해당 계절의 축제를 연다(전투/모달 중이 아닐 때).
func _on_season_changed(s: int) -> void:
	if s < 0 or s >= FESTIVALS.size():
		return
	if _modal_open:
		return
	StatsManager.bump("festivals")
	call_deferred("_show_event", FESTIVALS[s])

func _show_event(ev: Dictionary) -> void:
	_modal_open = true
	var layer := CanvasLayer.new(); layer.layer = 19
	add_child(layer)
	var dim := ColorRect.new(); dim.color = Color(0.3, 0.25, 0.36, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(center)
	var panel := UiKit.panel(UiKit.CREAM); panel.custom_minimum_size = Vector2(460, 0)
	var v := UiKit.vbox(12); panel.add_child(v); center.add_child(panel)
	v.add_child(UiKit.label(ev.get("title", "이벤트"), 26, UiKit.PURPLE, true))
	v.add_child(UiKit.label(ev.get("desc", ""), 17, UiKit.INK))
	# 통통 등장
	panel.scale = Vector2(0.7, 0.7); panel.pivot_offset = Vector2(230, 120)
	create_tween().tween_property(panel, "scale", Vector2(1, 1), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	SfxManager.play("ding")
	for ch in ev.get("choices", []):
		var c: Dictionary = ch
		v.add_child(UiKit.button(c.get("text", "..."), UiKit.MINT.darkened(0.1), func():
			layer.queue_free(); _modal_open = false
			_apply_event_choice(c)))

func _apply_event_choice(c: Dictionary) -> void:
	if int(c.get("gold", 0)) != 0: Player.add_gold(int(c.gold))
	if int(c.get("fame", 0)) != 0: Player.add_fame(int(c.fame))
	if int(c.get("sp", 0)) != 0: Player.add_skill_points(int(c.sp))
	var iid: String = c.get("item", "")
	if iid != "":
		Player.add_item(iid, max(1, int(c.get("qty", 1))))
	SfxManager.play("coin")
	_show_dialog("✨", c.get("msg", "좋은 일이 생겼어요!"), "와아!")

func _start_tutorial() -> void:
	if Player.tutorial_done:
		return
	var steps := [
		["🌅 오래 전 이야기", "평화로운 노르하임 대륙. 검과 마법, 땀과 거래가 사람의 운명을 바꾸던 시절이었습니다."],
		["🚶 새로운 시작", "이름 없는 한 젊은이가 작은 마을에 도착합니다. 가진 것은 낡은 나무검 한 자루와 작은 용기뿐. ...바로 당신입니다."],
		["✨ 당신의 전설", "누구든 평민에서 시작해 기사, 영주, 왕, 그리고 신의 자리까지 오를 수 있다고 합니다. 당신의 이야기는 지금부터 시작됩니다."],
		["환영합니다! 🌸", "모험과 일을 통해 부와 명성을 쌓아 언젠가 '신'의 경지까지 올라보세요! 천천히, 스트레스 없이 즐기시면 됩니다."],
		["⚔️ 모험 & 📜 의뢰", "[모험] 탭에서 몬스터를 사냥하고 던전·아레나에 도전하세요. [의뢰] 탭의 목표를 달성하면 보상을 받습니다. (죽지 않아요 — 지면 기절 후 마을에서 회복!)"],
		["💼 직업 & 성장", "[직업] 탭에서 직업을 자유롭게 바꾸고 스킬을 올리세요. 대장장이·요리사·농부로 물건을 만들어 팔 수도 있습니다."],
		["📈 시장 & 👑 작위", "[시장]에서 시세를 읽고 투자·저축·부동산으로 부를 불리세요. 명성과 골드가 쌓이면 [시스템] 탭에서 작위를 올릴 수 있습니다!"],
	]
	_tutorial_step(steps, 0)

func _tutorial_step(steps: Array, i: int) -> void:
	if i >= steps.size():
		Player.tutorial_done = true
		SaveManager.save_game("main")
		Events.toast.emit("튜토리얼 완료! 즐거운 모험 되세요 🌸")
		return
	_show_dialog(steps[i][0], steps[i][1], "다음 ▶" if i < steps.size() - 1 else "시작하기!",
		func(): _tutorial_step(steps, i + 1))
