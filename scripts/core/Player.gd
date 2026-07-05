extends Node
## 플레이어의 모든 영속 상태와 파생 스탯 계산. 세이브 직렬화의 단일 진실원천(SSOT).

# ---- 자원 ----
var gold: int = 100
var fame: int = 0
var skill_points: int = 5
var savings: int = 0            # 저축(이자 발생)

# ---- 신분 ----
var title_rank: int = 0
var current_job: String = "knight"
var job_proficiency: Dictionary = {}   # job_id -> float (숙련도)

# ---- 성장 ----
var skill_levels: Dictionary = {}      # skill_id -> int

# ---- 소지품 (대용량 인벤토리) ----
const INVENTORY_CAP := 9999
var inventory: Dictionary = {}         # item_id -> qty
var equipment: Dictionary = {          # slot -> item_id ("" = 없음)
	"weapon": "", "shield": "", "armor": ""
}
var enhance: Dictionary = {            # slot -> 강화 수치(+N). 장착 장비에 적용
	"weapon": 0, "shield": 0, "armor": 0
}
var enchant: Dictionary = {}           # slot -> { stat: value } 인챈트 부가 효과
# 수제 장비(대장장이 제작): 인스턴스마다 랜덤 부가옵션. inventory와 별도로 보관.
var crafted: Array = []                # [{uid, id, bonus:{stat:val}, enh, grade}]
var crafted_seq: int = 0               # 수제 장비 고유번호 카운터
var equip_uid: Dictionary = {"weapon": 0, "shield": 0, "armor": 0}  # 슬롯에 장착된 수제 uid(0=일반)

# ---- 진행 플래그 ----
var tutorial_done: bool = false
var daily_last: String = ""        # 마지막 출석 보상 날짜(YYYY-MM-DD)
var daily_streak: int = 0          # 연속 출석
var pet: String = ""               # 동반 펫(cat/dog/slime/bird), "" = 없음
var pet_bond: int = 0              # 펫 친밀도(함께 사냥할수록 증가)
var appearance: int = 0           # 캐릭터 외형(머리/옷 색 프리셋)
var pass_points: int = 0           # 시즌 패스 누적 포인트(현재 시즌)
var pass_tier: int = 0             # 수령 완료한 패스 단계 수
var pass_cycle: int = 1            # 시즌 패스 회차(완주 시 +1, 보상 증가)
var spin_last: String = ""         # 마지막 행운의 룰렛 날짜(YYYY-MM-DD)
var npc_bond: Dictionary = {}      # 주민 친밀도 npc_id -> 횟수
var npc_last_day: Dictionary = {}  # 주민별 마지막 대화한 게임 일자
var npc_gift_day: Dictionary = {}  # 주민별 마지막 선물한 게임 일자

## 친밀도 단계 보상(달성 단계 lvl에 해당하는 보상 지급, 문구 반환).
func _npc_milestone(lvl: int) -> String:
	match lvl:
		5:
			add_gold(500); StatsManager.bump("friends_made")
			return "💗 친구가 되었어요! 선물 +500G"
		10:
			add_skill_points(2); return "💞 단짝 친구! SP +2"
		20:
			add_fame(150); return "💖 둘도 없는 벗! 명성 +150"
	return ""

## 마을 주민과 대화. 하루(게임 일자)에 한 번 친밀도가 오르고, 단계마다 선물을 준다.
func meet_npc(id: String) -> Dictionary:
	var today := Economy.day
	if int(npc_last_day.get(id, -1)) == today:
		return {"gained": false, "level": int(npc_bond.get(id, 0))}
	npc_last_day[id] = today
	var lvl := int(npc_bond.get(id, 0)) + 1
	npc_bond[id] = lvl
	Events.player_changed.emit()
	return {"gained": true, "level": lvl, "reward": _npc_milestone(lvl)}

## 주민에게 음식 선물(하루 1회). 친밀도 +gain, 단계 보상도 함께 처리한다.
func gift_npc(id: String, item_id: String, gain: int = 2) -> Dictionary:
	if item_count(item_id) <= 0:
		return {"ok": false, "reason": "no_item"}
	var today := Economy.day
	if int(npc_gift_day.get(id, -1)) == today:
		return {"ok": false, "reason": "done"}
	remove_item(item_id, 1)
	npc_gift_day[id] = today
	var prev := int(npc_bond.get(id, 0))
	var lvl: int = prev + maxi(1, gain)
	npc_bond[id] = lvl
	var reward := ""
	for m in [5, 10, 20]:
		if lvl >= m and prev < m:
			reward = _npc_milestone(m)
	Events.player_changed.emit()
	return {"ok": true, "level": lvl, "reward": reward}

## 걸작(조각·그림 등 귀중품)을 선물 — 친밀도 대폭 상승 + 가치에 상응하는 답례.
func gift_masterpiece(id: String, item_id: String) -> Dictionary:
	if item_count(item_id) <= 0:
		return {"ok": false, "reason": "no_item"}
	var today := Economy.day
	if int(npc_gift_day.get(id, -1)) == today:
		return {"ok": false, "reason": "done"}
	var base := int(Database.item(item_id).get("base_price", 0))
	remove_item(item_id, 1)
	npc_gift_day[id] = today
	var prev := int(npc_bond.get(id, 0))
	var gain: int = clampi(4 + int(base / 1500), 4, 15)
	var lvl := prev + gain
	npc_bond[id] = lvl
	var reward := ""
	for m in [5, 10, 20]:
		if lvl >= m and prev < m:
			reward = _npc_milestone(m)
	# 상응하는 답례(가치에 비례한 골드 + 가끔 귀한 아이템)
	var back_gold := int(base * randf_range(0.5, 1.0))
	add_gold(back_gold)
	var back_item := ""
	if randf() < 0.5:
		back_item = ["potion_big", "magic_dust", "gemstone"][randi() % 3]
		add_item(back_item, 1)
	Events.player_changed.emit()
	return {"ok": true, "level": lvl, "reward": reward, "gain": gain,
		"back_gold": back_gold, "back_item": back_item}

func sprite_path() -> String:
	var p := "res://assets/sprites/player_%d.png" % appearance
	return p if ResourceLoader.exists(p) else "res://assets/sprites/player.png"

func pet_level() -> int:
	return clampi(int(pet_bond / 50), 0, 5)

# ---- 음식 버프(일정 게임일 동안 공격/방어 상승) ----
var buff_atk: int = 0
var buff_def: int = 0
var buff_until_day: int = 0

func buff_active() -> bool:
	return Economy.day < buff_until_day and (buff_atk > 0 or buff_def > 0)

func apply_food_buff(atk: int, deff: int, days: int = 30) -> void:
	buff_atk = atk; buff_def = deff
	buff_until_day = Economy.day + days
	Events.player_changed.emit()

## 펫 보너스: 기본 +10%, 친밀도 레벨당 +4%, 최대 +30%(과금 무관).
func pet_gold_mult() -> float:
	if pet == "":
		return 1.0
	return 1.1 + pet_level() * 0.04

# ---- 자산 ----
var properties: Array = []             # 보유 부동산 id 목록
var market_holdings: Dictionary = {}   # commodity_id -> qty (투자 보유)

# ---- 마을 경영(영주 이상) ----
var village_level: int = 1             # 마을 규모
var knights: int = 0                   # 보유 기사 수
var allied_villages: int = 0           # 네트워킹한 주변 마을 수
var decor: int = 0                     # 마을 장식 개수(꾸미기)
var garden: Array = []                 # 텃밭 6칸: {} 또는 {crop, at(unix), secs}
var tower_floor: int = 0               # 도전의 탑 최고 돌파 층
var arena_streak: int = 0              # 아레나 현재 연승
var arena_best: int = 0               # 아레나 최고 연승 기록
var ventures: Dictionary = {}          # 사업: id -> {manager:{tier,eff,icon}|{}, stock:int, auto_sell:bool}
var visited_locs: Array = []           # 방문(발견)한 월드맵 지역 id

const GARDEN_PLOTS := 6

func _ensure_garden() -> void:
	while garden.size() < GARDEN_PLOTS:
		garden.append({})

func plant_seed(i: int, crop_id: String, secs: int) -> void:
	_ensure_garden()
	# 봄엔 작물이 20% 빨리 자란다(계절 보너스).
	if Economy.season() == 0:
		secs = int(secs * 0.8)
	garden[i] = {"crop": crop_id, "at": int(Time.get_unix_time_from_system()), "secs": secs}
	Events.player_changed.emit()

func plot_progress(i: int) -> float:
	_ensure_garden()
	var p: Dictionary = garden[i]
	if not p.has("crop"):
		return -1.0
	var elapsed := int(Time.get_unix_time_from_system()) - int(p.at)
	return clampf(float(elapsed) / max(1, int(p.secs)), 0.0, 1.0)

func plot_crop(i: int) -> String:
	_ensure_garden()
	return String(garden[i].get("crop", ""))

## 수확 준비된 텃밭 칸 수(오프라인 복귀 안내용).
func crops_ready_count() -> int:
	_ensure_garden()
	var n := 0
	for i in garden.size():
		if plot_progress(i) >= 1.0:
			n += 1
	return n

func harvest_plot(i: int) -> String:
	if plot_progress(i) >= 1.0:
		var cid := plot_crop(i)
		garden[i] = {}
		Events.player_changed.emit()
		return cid
	return ""

# ---- 전투 상태(현재 체력/마나) ----
var hp: int = 100
var mp: int = 30

# 기본 스탯(장비/스킬 없이도 최소한의 능력치)
const BASE := {
	"atk": 8, "def": 5, "magic": 5, "hp": 100, "mp": 30,
	"crit": 5.0, "heal": 10
}

func _ready() -> void:
	_recompute_pools(true)

## 새 게임: 모든 상태를 초기값으로 되돌린다.
func reset_new_game() -> void:
	gold = 100
	fame = 0
	skill_points = 5
	savings = 0
	title_rank = 0
	current_job = "knight"
	job_proficiency = {}
	skill_levels = {}
	inventory = {}
	equipment = {"weapon": "", "shield": "", "armor": ""}
	enhance = {"weapon": 0, "shield": 0, "armor": 0}
	enchant = {}
	crafted = []
	crafted_seq = 0
	equip_uid = {"weapon": 0, "shield": 0, "armor": 0}
	properties = []
	market_holdings = {}
	village_level = 1
	knights = 0
	allied_villages = 0
	decor = 0
	garden = []
	tower_floor = 0
	arena_streak = 0
	arena_best = 0
	ventures = {}
	visited_locs = []
	tutorial_done = false
	daily_last = ""
	daily_streak = 0
	pet = ""; pet_bond = 0; appearance = 0
	pass_points = 0; pass_tier = 0; pass_cycle = 1; spin_last = ""
	npc_bond = {}; npc_last_day = {}; npc_gift_day = {}
	buff_atk = 0; buff_def = 0; buff_until_day = 0
	# 시작 지급 아이템
	add_item("wooden_sword", 1)
	add_item("potion_small", 3)
	_recompute_pools(true)
	Events.player_changed.emit()

# ====================================================================
#  파생 스탯
# ====================================================================
func proficiency_bonus(job_id: String) -> float:
	var p: float = job_proficiency.get(job_id, 0.0)
	return 1.0 + 0.15 * log(1.0 + p / 50.0)   # 완만한 숙련도 보너스

func title_perk(kind: String) -> float:
	var t := Database.title_by_rank(title_rank)
	if t.is_empty():
		return 1.0
	return float(t.get("perk_combat" if kind == "combat" else "perk_income", 1.0))

func _skill_sum(effect: String) -> float:
	var total := 0.0
	for sid in skill_levels:
		var s := Database.skill(sid)
		if s.get("effect", "") == effect:
			total += float(s.get("per_level", 0)) * int(skill_levels[sid])
	return total

# 장비 세트 효과: 같은 세트 2종/3종 장착 시 보너스(빌드 깊이).
const SET_DEFS := {
	"steel":  {"name": "강철 세트",   "b2": {"def": 6, "hp": 30},   "b3": {"def": 10, "hp": 60, "atk": 8}},
	"knight": {"name": "기사단 세트", "b2": {"atk": 10, "def": 8},  "b3": {"atk": 20, "def": 15, "hp": 80}},
	"dragon": {"name": "용의 세트",   "b2": {"atk": 25, "hp": 80},  "b3": {"atk": 50, "hp": 200, "crit": 8}},
}

## 장착된 장비의 세트별 개수.
func equipped_sets() -> Dictionary:
	var counts: Dictionary = {}
	for slot in equipment:
		var iid: String = equipment[slot]
		if iid != "":
			var s: String = Database.item(iid).get("set", "")
			if s != "":
				counts[s] = int(counts.get(s, 0)) + 1
	return counts

func _set_sum(stat: String) -> float:
	var total := 0.0
	var counts := equipped_sets()
	for sid in counts:
		var d: Dictionary = SET_DEFS.get(sid, {})
		var c: int = counts[sid]
		if c >= 2:
			total += float((d.get("b2", {}) as Dictionary).get(stat, 0))
		if c >= 3:
			total += float((d.get("b3", {}) as Dictionary).get(stat, 0))
	return total

func _equip_sum(stat: String) -> int:
	var total := 0.0
	for slot in equipment:
		var iid: String = equipment[slot]
		if iid != "":
			var base := float(Database.item(iid).get(stat, 0))
			var mult := 1.0 + 0.1 * int(enhance.get(slot, 0))   # 강화 +10%/레벨
			total += base * mult
			var ench: Dictionary = enchant.get(slot, {})
			total += float(ench.get(stat, 0))                    # 인챈트 부가
	return int(round(total))

func stat(name: String) -> float:
	# 전투 스탯: (기본 + 장비 + 스킬) * 현재직업 숙련 * 작위전투보정
	var base := float(BASE.get(name, 0))
	var val := base + float(_equip_sum(name)) + _skill_sum(name) + _set_sum(name)
	if name in ["atk", "def", "magic", "hp", "crit", "heal"]:
		val *= proficiency_bonus(current_job)
	if name in ["atk", "def", "magic"]:
		val *= title_perk("combat")
	# 음식 버프(가산)
	if buff_active():
		if name == "atk": val += buff_atk
		elif name == "def": val += buff_def
	return val

func max_hp() -> int: return int(stat("hp"))
func max_mp() -> int: return int(stat("mp"))
func attack() -> int: return int(stat("atk"))
func magic() -> int: return int(stat("magic"))
func defense() -> int: return int(stat("def"))
func crit_chance() -> float: return clampf(stat("crit"), 0.0, 75.0)
func heal_power() -> int: return int(stat("heal"))

## 종합 전투력 — 러버밴딩 몬스터 스케일과 매칭에 사용.
func combat_power() -> float:
	return attack() * 1.0 + magic() * 1.0 + defense() * 1.5 + max_hp() * 0.3

## 거래 우대(%) — charm/price/income 스킬 + 작위 수입보정 반영.
func trade_discount() -> float:
	return _skill_sum("charm") + _skill_sum("price") + _skill_sum("income")

func invest_bonus() -> float:
	return _skill_sum("invest")

func _recompute_pools(full: bool = false) -> void:
	if full:
		hp = max_hp()
		mp = max_mp()
	hp = min(hp, max_hp())
	mp = min(mp, max_mp())

# ====================================================================
#  자원 변경
# ====================================================================
func add_gold(amount: int) -> void:
	gold = max(0, gold + amount)
	if amount > 0:
		Events.gold_earned.emit(amount)
	Events.gold_changed.emit(gold)
	Events.player_changed.emit()

func spend_gold(amount: int) -> bool:
	if gold < amount:
		Events.toast.emit("골드가 부족합니다.")
		return false
	gold -= amount
	Events.gold_changed.emit(gold)
	Events.player_changed.emit()
	return true

func add_fame(amount: int) -> void:
	fame += amount
	Events.fame_changed.emit(fame)
	Events.player_changed.emit()

func add_skill_points(n: int) -> void:
	skill_points += n
	Events.player_changed.emit()

func add_proficiency(job_id: String, amount: float) -> void:
	job_proficiency[job_id] = float(job_proficiency.get(job_id, 0.0)) + amount
	Events.player_changed.emit()

# ====================================================================
#  인벤토리
# ====================================================================
func add_item(item_id: String, qty: int = 1) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + qty
	if inventory[item_id] <= 0:
		inventory.erase(item_id)
	elif qty > 0:
		Events.item_obtained.emit(item_id)
	Events.inventory_changed.emit()
	Events.player_changed.emit()

func item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))

func remove_item(item_id: String, qty: int = 1) -> bool:
	if item_count(item_id) < qty:
		return false
	add_item(item_id, -qty)
	return true

func equip(item_id: String) -> bool:
	var it := Database.item(item_id)
	var slot: String = it.get("slot", "")
	if slot == "" or not equipment.has(slot):
		Events.toast.emit("장착할 수 없는 아이템입니다.")
		return false
	if item_count(item_id) <= 0:
		return false
	# 기존 장비(일반/수제) 반환
	_return_equipped(slot)
	if not remove_item(item_id, 1):
		return false
	equipment[slot] = item_id
	enhance[slot] = 0           # 새 장비는 강화/인챈트 초기화
	enchant[slot] = {}
	equip_uid[slot] = 0
	_recompute_pools()
	Events.player_changed.emit()
	Events.sfx.emit("equip")
	Events.toast.emit("%s 장착!" % it.get("name", item_id))
	return true

func unequip(slot: String) -> void:
	if equipment.get(slot, "") != "":
		_return_equipped(slot)
		_recompute_pools()
		Events.player_changed.emit()

## 슬롯에 장착된 장비를 보관처로 되돌린다(수제면 crafted 리스트, 일반이면 인벤토리).
func _return_equipped(slot: String) -> void:
	var cur: String = equipment.get(slot, "")
	if cur == "":
		return
	if int(equip_uid.get(slot, 0)) > 0:
		var bonus: Dictionary = (enchant.get(slot, {}) as Dictionary).duplicate()
		crafted.append({
			"uid": int(equip_uid[slot]), "id": cur, "bonus": bonus,
			"enh": int(enhance.get(slot, 0)), "grade": _grade_for(bonus)})
	else:
		add_item(cur, 1)
	equipment[slot] = ""
	enhance[slot] = 0
	enchant[slot] = {}
	equip_uid[slot] = 0

# ---- 수제 장비(대장장이 제작) ----
const FORGE_MAG := {"atk": 2.0, "def": 2.0, "magic": 2.0, "crit": 1.0, "hp": 10.0, "heal": 3.0, "mp": 5.0}
const GRADE_NAMES := ["보통", "우수", "희귀", "명품"]
const GRADE_ICONS := ["⚪", "🟢", "🔵", "🟠"]

## 부가옵션 총합으로 등급 인덱스(0~3) 산정.
func _grade_score(bonus: Dictionary) -> float:
	var s := 0.0
	for k in bonus:
		var w: float = 3.0 if k == "crit" else (0.2 if k == "hp" else 1.0)
		s += float(bonus[k]) * w
	return s

func _grade_for(bonus: Dictionary) -> int:
	var s := _grade_score(bonus)
	if s >= 26.0: return 3
	elif s >= 14.0: return 2
	elif s >= 6.0: return 1
	return 0

## 대장장이가 장비를 제작 — 숙련도(craft 스킬)에 따라 랜덤 부가옵션이 붙는다.
func forge_item(base_id: String) -> Dictionary:
	var it := Database.item(base_id)
	var slot: String = it.get("slot", "")
	var craftskill := _skill_sum("craft")   # 대장장이 제작 품질(%)
	var pool: Array
	match slot:
		"weapon": pool = ["atk", "magic", "crit"]
		"shield": pool = ["def", "hp"]
		"armor": pool = ["def", "hp", "atk"]
		_: pool = ["atk", "def", "hp"]
	var n: int = clampi(1 + int(craftskill / 35.0), 1, 3)   # 부가옵션 개수
	var bonus: Dictionary = {}
	for _i in n:
		var st: String = pool[randi() % pool.size()]
		var mag: float = float(FORGE_MAG.get(st, 2.0))
		var val: int = int(max(1, round(mag * (1.0 + craftskill / 50.0) * randf_range(0.5, 1.5))))
		bonus[st] = int(bonus.get(st, 0)) + val
	crafted_seq += 1
	var inst := {"uid": crafted_seq, "id": base_id, "bonus": bonus, "enh": 0, "grade": _grade_for(bonus)}
	crafted.append(inst)
	return inst

func _crafted_index(uid: int) -> int:
	for i in crafted.size():
		if int(crafted[i].get("uid", -1)) == uid:
			return i
	return -1

## 수제 장비 표시 이름(등급 아이콘 + 기본명 + 부가옵션 요약).
func crafted_name(inst: Dictionary) -> String:
	var g: int = int(inst.get("grade", 0))
	var base: String = Database.item(inst.get("id", "")).get("name", "")
	return "%s %s" % [GRADE_ICONS[g], base]

func crafted_bonus_text(inst: Dictionary) -> String:
	var parts: Array = []
	var labels := {"atk": "공격", "def": "방어", "magic": "마법", "crit": "치명", "hp": "체력", "heal": "회복", "mp": "마나"}
	for k in inst.get("bonus", {}):
		parts.append("%s+%d" % [labels.get(k, k), int(inst.bonus[k])])
	var enh: int = int(inst.get("enh", 0))
	var suf := "  +%d강" % enh if enh > 0 else ""
	return ("[%s] " % GRADE_NAMES[int(inst.get("grade", 0))]) + ", ".join(parts) + suf

## 수제 장비 장착.
func equip_crafted(uid: int) -> bool:
	var idx := _crafted_index(uid)
	if idx < 0:
		return false
	var inst: Dictionary = crafted[idx]
	var it := Database.item(inst.get("id", ""))
	var slot: String = it.get("slot", "")
	if slot == "" or not equipment.has(slot):
		return false
	_return_equipped(slot)
	crafted.remove_at(idx)
	equipment[slot] = inst.id
	enhance[slot] = int(inst.get("enh", 0))
	enchant[slot] = (inst.get("bonus", {}) as Dictionary).duplicate()
	equip_uid[slot] = int(inst.uid)
	_recompute_pools()
	Events.player_changed.emit()
	Events.sfx.emit("equip")
	Events.toast.emit("%s 장착!" % crafted_name(inst))
	return true

# ---- 강화 / 인챈트 ----
const ENCHANT_STATS := ["atk", "def", "hp", "magic", "crit"]

func enhance_cost(slot: String) -> Dictionary:
	var lvl := int(enhance.get(slot, 0))
	return {
		"gold": 150 * (lvl + 1) * (lvl + 1),
		"iron_ore": lvl + 1,
		"mythril": int(lvl / 5),   # 5강마다 미스릴 1개
	}

func can_enhance(slot: String) -> bool:
	return equipment.get(slot, "") != ""

func enhance_equip(slot: String) -> bool:
	if not can_enhance(slot):
		Events.toast.emit("강화할 장비가 없습니다.")
		return false
	var c := enhance_cost(slot)
	if item_count("iron_ore") < int(c.iron_ore) or item_count("mythril") < int(c.mythril):
		Events.toast.emit("재료가 부족합니다. (철광석 %d, 미스릴 %d)" % [int(c.iron_ore), int(c.mythril)])
		return false
	if not spend_gold(int(c.gold)):
		return false
	remove_item("iron_ore", int(c.iron_ore))
	if int(c.mythril) > 0:
		remove_item("mythril", int(c.mythril))
	enhance[slot] = int(enhance.get(slot, 0)) + 1
	_recompute_pools()
	Events.player_changed.emit()
	Events.toast.emit("✨ 강화 성공! %s +%d" % [Database.item(equipment[slot]).get("name", ""), enhance[slot]])
	return true

func enchant_equip(slot: String) -> bool:
	if not can_enhance(slot):
		Events.toast.emit("인챈트할 장비가 없습니다.")
		return false
	if item_count("magic_dust") < 3:
		Events.toast.emit("마력 가루가 부족합니다. (필요 3)")
		return false
	if not spend_gold(500):
		return false
	remove_item("magic_dust", 3)
	var stat: String = ENCHANT_STATS[randi() % ENCHANT_STATS.size()]
	var value := 0
	match stat:
		"hp": value = randi_range(20, 60)
		"crit": value = randi_range(2, 6)
		_: value = randi_range(5, 15)
	enchant[slot] = {stat: value}
	_recompute_pools()
	Events.player_changed.emit()
	Events.toast.emit("🔮 인챈트! %s +%d 부여" % [stat, value])
	return true

# ====================================================================
#  직업 / 스킬
# ====================================================================
func change_job(job_id: String) -> void:
	if not Database.jobs.has(job_id):
		return
	current_job = job_id
	if not job_proficiency.has(job_id):
		job_proficiency[job_id] = 0.0
	_recompute_pools()
	Events.job_changed.emit(job_id)
	Events.player_changed.emit()
	Events.toast.emit("직업 변경: %s" % Database.job(job_id).get("name", job_id))

func skill_level(skill_id: String) -> int:
	return int(skill_levels.get(skill_id, 0))

## 다음 레벨 SP 비용 — 기하급수 증가로 무한 레벨이지만 자연스러운 소프트캡.
func skill_cost(skill_id: String) -> int:
	var s := Database.skill(skill_id)
	if s.is_empty():
		return 999999
	var lvl := skill_level(skill_id)
	return int(round(float(s.get("sp_base", 2)) * pow(float(s.get("sp_growth", 1.2)), lvl)))

## 스킬 초기화(respec): 해당 직업 스킬 레벨을 모두 0으로 되돌리고 쓴 SP를 전액 환급(무료).
func respec(job_id: String) -> int:
	var refund := 0
	for s in Database.job(job_id).get("skills", []):
		var sid: String = s.id
		var lvl := skill_level(sid)
		if lvl <= 0:
			continue
		var base := float(s.get("sp_base", 2))
		var gr := float(s.get("sp_growth", 1.2))
		for k in lvl:
			refund += int(round(base * pow(gr, k)))
		skill_levels.erase(sid)
	if refund > 0:
		skill_points += refund
		_recompute_pools()
		Events.player_changed.emit()
	return refund

## 선행 스킬 충족 여부.
func skill_unlocked(skill_id: String) -> bool:
	var s := Database.skill(skill_id)
	var req: String = s.get("req", "")
	return req == "" or skill_level(req) > 0

func upgrade_skill(skill_id: String) -> bool:
	if not skill_unlocked(skill_id):
		Events.toast.emit("선행 스킬을 먼저 배워야 합니다.")
		return false
	var cost := skill_cost(skill_id)
	if skill_points < cost:
		Events.toast.emit("스킬 포인트가 부족합니다. (필요 %d)" % cost)
		return false
	skill_points -= cost
	skill_levels[skill_id] = skill_level(skill_id) + 1
	_recompute_pools()
	Events.skill_changed.emit(skill_id, skill_levels[skill_id])
	Events.sfx.emit("levelup")
	Events.player_changed.emit()
	return true

# ====================================================================
#  작위
# ====================================================================
func can_promote() -> bool:
	var next := Database.title_by_rank(title_rank + 1)
	if next.is_empty():
		return false
	return fame >= int(next.fame) and gold >= int(next.cost)

func promote() -> bool:
	var next := Database.title_by_rank(title_rank + 1)
	if next.is_empty():
		Events.toast.emit("이미 최고 작위(신)입니다.")
		return false
	if fame < int(next.fame):
		Events.toast.emit("명성이 부족합니다.")
		return false
	if not spend_gold(int(next.cost)):
		return false
	title_rank += 1
	_recompute_pools()
	Events.title_changed.emit(next.id)
	Events.player_changed.emit()
	Events.toast.emit("작위 승급! → %s 👑" % next.name)
	return true

func title_name() -> String:
	return Database.title_by_rank(title_rank).get("name", "평민")

# ====================================================================
#  출석 보상
# ====================================================================
func daily_available() -> bool:
	return Time.get_date_string_from_system() != daily_last

## 출석 보상 수령. 성공 시 보상 dict 반환, 이미 받았으면 빈 dict.
func claim_daily() -> Dictionary:
	var today := Time.get_date_string_from_system()
	if today == daily_last:
		return {}
	# 연속 여부 판정(어제면 streak+1, 아니면 1로 리셋)
	var yesterday := Time.get_date_string_from_system(Time.get_unix_time_from_system() - 86400)
	daily_streak = (daily_streak + 1) if daily_last == yesterday else 1
	daily_last = today
	var s := daily_streak
	var reward := {
		"gold": 500 * s + 500,
		"sp": 1 + int(s / 3),
		"fame": 5 * s,
		"item": "potion_big" if s % 7 == 0 else "",
	}
	add_gold(int(reward.gold))
	add_skill_points(int(reward.sp))
	add_fame(int(reward.fame))
	if reward.item != "":
		add_item(reward.item, 3)
	Events.player_changed.emit()
	return reward

# ---- 행운의 룰렛(하루 1회 무료) ----
func spin_available() -> bool:
	return Time.get_date_string_from_system() != spin_last

## 룰렛 가중 보상 테이블. [가중치, type, 값, 설명]
const SPIN_TABLE := [
	[24, "gold", 500,  "💰 500G"],
	[20, "gold", 1500, "💰 1,500G"],
	[14, "item", "potion_small", "🧪 작은 물약 x3"],
	[12, "item", "magic_dust", "✨ 마력가루 x3"],
	[10, "sp", 1, "🪙 SP +1"],
	[8,  "fame", 50, "⭐ 명성 +50"],
	[6,  "item", "gemstone", "💎 보석 x1"],
	[4,  "gold", 8000, "💰 8,000G 대박!"],
	[2,  "item", "mythril", "⚒️ 미스릴 x2"],
]

## 룰렛 1회. 성공 시 {ok, label, idx} 반환, 이미 돌렸으면 {ok:false}.
func claim_spin() -> Dictionary:
	var today := Time.get_date_string_from_system()
	if today == spin_last:
		return {"ok": false}
	spin_last = today
	var total := 0
	for e in SPIN_TABLE:
		total += int(e[0])
	var r := randi() % total
	var idx := 0
	for i in SPIN_TABLE.size():
		r -= int(SPIN_TABLE[i][0])
		if r < 0:
			idx = i
			break
	var e: Array = SPIN_TABLE[idx]
	match e[1]:
		"gold": add_gold(int(e[2]))
		"sp": add_skill_points(int(e[2]))
		"fame": add_fame(int(e[2]))
		"item":
			var q := 3
			if e[2] in ["gemstone"]:
				q = 1
			elif e[2] in ["mythril"]:
				q = 2
			add_item(String(e[2]), q)
	Events.player_changed.emit()
	return {"ok": true, "label": String(e[3]), "idx": idx}

# ====================================================================
#  세이브 직렬화
# ====================================================================
func to_dict() -> Dictionary:
	return {
		"gold": gold, "fame": fame, "skill_points": skill_points, "savings": savings,
		"title_rank": title_rank, "current_job": current_job,
		"job_proficiency": job_proficiency, "skill_levels": skill_levels,
		"inventory": inventory, "equipment": equipment,
		"enhance": enhance, "enchant": enchant, "tutorial_done": tutorial_done,
		"crafted": crafted, "crafted_seq": crafted_seq, "equip_uid": equip_uid,
		"daily_last": daily_last, "daily_streak": daily_streak, "pet": pet, "pet_bond": pet_bond, "appearance": appearance,
		"pass_points": pass_points, "pass_tier": pass_tier, "pass_cycle": pass_cycle, "spin_last": spin_last,
		"npc_bond": npc_bond, "npc_last_day": npc_last_day, "npc_gift_day": npc_gift_day,
		"buff_atk": buff_atk, "buff_def": buff_def, "buff_until_day": buff_until_day,
		"properties": properties, "market_holdings": market_holdings,
		"village_level": village_level, "knights": knights, "allied_villages": allied_villages, "decor": decor, "garden": garden, "tower_floor": tower_floor,
		"arena_streak": arena_streak, "arena_best": arena_best,
		"ventures": ventures, "visited_locs": visited_locs,
		"hp": hp, "mp": mp,
	}

## 손상/변조 세이브 방어 헬퍼 — 정수는 범위 클램프, 컨테이너는 타입 보장.
func _si(v, def: int, lo: int = 0, hi: int = 2000000000) -> int:
	if v == null or (v is float and not is_finite(v)):
		return def
	if not (v is int or v is float or v is String or v is bool):
		return def
	return clampi(int(v), lo, hi)
func _sd(v, def: Dictionary) -> Dictionary:
	return v if v is Dictionary else def.duplicate(true)
func _sa(v, def: Array) -> Array:
	return v if v is Array else def.duplicate(true)

func from_dict(d: Dictionary) -> void:
	gold = _si(d.get("gold", 100), 100)
	fame = _si(d.get("fame", 0), 0)
	skill_points = _si(d.get("skill_points", 5), 5)
	savings = _si(d.get("savings", 0), 0)
	title_rank = _si(d.get("title_rank", 0), 0, 0, 99)
	current_job = String(d.get("current_job", "knight"))
	job_proficiency = _sd(d.get("job_proficiency", {}), {})
	skill_levels = _sd(d.get("skill_levels", {}), {})
	inventory = _sd(d.get("inventory", {}), {})
	equipment = _sd(d.get("equipment", {}), {"weapon": "", "shield": "", "armor": ""})
	enhance = _sd(d.get("enhance", {}), {"weapon": 0, "shield": 0, "armor": 0})
	enchant = _sd(d.get("enchant", {}), {})
	crafted = _sa(d.get("crafted", []), [])
	crafted_seq = _si(d.get("crafted_seq", 0), 0)
	equip_uid = _sd(d.get("equip_uid", {}), {"weapon": 0, "shield": 0, "armor": 0})
	tutorial_done = bool(d.get("tutorial_done", true))
	daily_last = String(d.get("daily_last", ""))
	daily_streak = _si(d.get("daily_streak", 0), 0)
	pet = String(d.get("pet", ""))
	pet_bond = _si(d.get("pet_bond", 0), 0)
	appearance = _si(d.get("appearance", 0), 0, 0, 11)
	pass_points = _si(d.get("pass_points", 0), 0)
	pass_tier = _si(d.get("pass_tier", 0), 0)
	pass_cycle = _si(d.get("pass_cycle", 1), 1, 1)
	spin_last = String(d.get("spin_last", ""))
	npc_bond = _sd(d.get("npc_bond", {}), {})
	npc_last_day = _sd(d.get("npc_last_day", {}), {})
	npc_gift_day = _sd(d.get("npc_gift_day", {}), {})
	buff_atk = _si(d.get("buff_atk", 0), 0)
	buff_def = _si(d.get("buff_def", 0), 0)
	buff_until_day = _si(d.get("buff_until_day", 0), 0)
	properties = _sa(d.get("properties", []), [])
	market_holdings = _sd(d.get("market_holdings", {}), {})
	village_level = _si(d.get("village_level", 1), 1, 1)
	knights = _si(d.get("knights", 0), 0)
	allied_villages = _si(d.get("allied_villages", 0), 0)
	decor = _si(d.get("decor", 0), 0)
	garden = _sa(d.get("garden", []), [])
	tower_floor = _si(d.get("tower_floor", 0), 0)
	arena_streak = _si(d.get("arena_streak", 0), 0)
	arena_best = _si(d.get("arena_best", 0), 0)
	ventures = _sd(d.get("ventures", {}), {})
	visited_locs = _sa(d.get("visited_locs", []), [])
	_recompute_pools(true)
	hp = _si(d.get("hp", max_hp()), max_hp(), 0, max_hp())
	mp = _si(d.get("mp", max_mp()), max_mp(), 0, max_mp())
	Events.player_changed.emit()
