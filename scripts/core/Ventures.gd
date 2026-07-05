extends Node
## 사업/운영권 시스템. 운영권을 사고 관리인을 채용하면 매일 자동으로 생산하고,
## 마트에 등록(auto_sell)하면 NPC들이 랜덤하게 사가서 골드가 들어온다.
## 상태는 Player.ventures에 저장되고, 여기서는 일 단위 처리/구매/채용 로직만 담당한다.

const MANAGER_NAMES := ["미르", "하루", "보리", "단오", "솔잎", "가람", "노을", "여울",
	"두리", "마루", "이든", "라온", "초롱", "한별", "다온", "재이"]
const MANAGER_TRAITS := ["성실해요", "손이 빨라요", "꼼꼼해요", "장사 수완이 좋아요",
	"인심이 후해요", "눈썰미가 좋아요", "부지런해요"]

func _ready() -> void:
	Events.day_passed.connect(_on_day)

# ---- 정의 조회 ----
func catalog() -> Array:
	return Database.businesses.get("ventures", [])

func managers() -> Array:
	return Database.businesses.get("managers", [])

func info(vid: String) -> Dictionary:
	for v in catalog():
		if v.get("id", "") == vid:
			return v
	return {}

func state(vid: String) -> Dictionary:
	return Player.ventures.get(vid, {})

func owns(vid: String) -> bool:
	return Player.ventures.has(vid)

func manager_of(vid: String) -> Dictionary:
	return state(vid).get("manager", {})

## 사업 규모(레벨). 확장할수록 생산량이 늘어난다. 기본 1.
func level_of(vid: String) -> int:
	return int(state(vid).get("level", 1))

## 다음 확장 비용(레벨·운영권 가격에 비례).
func upgrade_cost(vid: String) -> int:
	var v := info(vid)
	return int(int(v.get("cost", 0)) * 0.6 * level_of(vid))

## 사업 확장(레벨 +1). 생산량이 늘어난다.
func upgrade(vid: String) -> bool:
	if not owns(vid):
		return false
	var cost := upgrade_cost(vid)
	if Player.gold < cost:
		Events.toast.emit("골드가 부족합니다.")
		return false
	Player.add_gold(-cost)
	Player.ventures[vid]["level"] = level_of(vid) + 1
	Events.toast.emit("🏗️ %s을(를) 확장했어요! (규모 Lv.%d)" % [info(vid).get("name", ""), level_of(vid)])
	Events.player_changed.emit()
	return true

# ---- 구매 / 채용 ----
func buy(vid: String) -> bool:
	var v := info(vid)
	if v.is_empty() or owns(vid):
		return false
	var cost := int(v.get("cost", 0))
	if Player.gold < cost:
		Events.toast.emit("골드가 부족합니다.")
		return false
	Player.add_gold(-cost)
	Player.ventures[vid] = {"manager": {}, "stock": 0, "auto_sell": true}
	Player.add_fame(20)
	StatsManager.record_max("ventures_owned", Player.ventures.size())
	Events.toast.emit("📜 %s 운영권을 인수했어요!" % v.get("name", ""))
	Events.player_changed.emit()
	return true

## 관리인 채용(tier 인덱스). 능력(eff)이 높을수록 생산량이 늘어난다.
func hire(vid: String, tier_index: int) -> bool:
	if not owns(vid):
		return false
	var mlist := managers()
	if tier_index < 0 or tier_index >= mlist.size():
		return false
	var m: Dictionary = mlist[tier_index]
	var cost := int(m.get("cost", 0))
	if Player.gold < cost:
		Events.toast.emit("골드가 부족합니다.")
		return false
	Player.add_gold(-cost)
	var nm: String = MANAGER_NAMES[randi() % MANAGER_NAMES.size()]
	var tr: String = MANAGER_TRAITS[randi() % MANAGER_TRAITS.size()]
	Player.ventures[vid]["manager"] = {
		"tier": m.get("tier", ""), "eff": float(m.get("eff", 1.0)), "icon": m.get("icon", "🧑"),
		"name": nm, "trait": tr}
	Events.toast.emit("%s %s '%s'을(를) 채용했어요! (%s)" % [m.get("icon", "🧑"), m.get("tier", "관리인"), nm, tr])
	Events.player_changed.emit()
	return true

func toggle_auto_sell(vid: String) -> void:
	if not owns(vid):
		return
	Player.ventures[vid]["auto_sell"] = not bool(state(vid).get("auto_sell", true))
	Events.player_changed.emit()

## 쌓인 재고를 인벤토리로 수령.
func collect(vid: String) -> int:
	var st := state(vid)
	var n := int(st.get("stock", 0))
	if n <= 0:
		return 0
	var v := info(vid)
	Player.add_item(v.get("produce", ""), n)
	Player.ventures[vid]["stock"] = 0
	Events.toast.emit("📦 %s에서 %s %d개를 수령했어요." % [
		v.get("name", ""), Database.item(v.get("produce", "")).get("name", ""), n])
	Events.player_changed.emit()
	return n

## 모든 사업의 적치 재고를 한 번에 수령(편의).
func collect_all() -> int:
	var total := 0
	for vid in Player.ventures.keys():
		var st: Dictionary = Player.ventures[vid]
		var n := int(st.get("stock", 0))
		if n <= 0:
			continue
		Player.add_item(info(vid).get("produce", ""), n)
		st["stock"] = 0
		total += n
	if total > 0:
		Events.toast.emit("📦 모든 사업에서 재고 %d개를 수령했어요." % total)
		Events.player_changed.emit()
	return total

# ---- 일일 생산/판매 ----
## 관리인이 있는 사업의 하루 생산량(관리인 능력 + 작위 수입보정 반영).
func daily_output(vid: String) -> int:
	var st := state(vid)
	var m: Dictionary = st.get("manager", {})
	if m.is_empty():
		return 0
	var v := info(vid)
	var base := float(v.get("base_out", 1))
	var eff := float(m.get("eff", 1.0))
	var lvl := float(level_of(vid))
	return int(max(1, round(base * eff * lvl)))

## 자동판매 시 하루 예상 수입(랜덤 수요 평균 가정).
func daily_income_estimate(vid: String) -> int:
	if not bool(state(vid).get("auto_sell", true)):
		return 0
	var v := info(vid)
	var sp := Economy.sell_price(v.get("produce", ""))
	return int(daily_output(vid) * sp * 0.85)

func _on_day(_d: int) -> void:
	process_days(1)

## n 게임일치 생산/판매를 처리(오프라인 정산에도 사용).
func process_days(n: int) -> int:
	var total_gold := 0
	for vid in Player.ventures.keys():
		var st: Dictionary = Player.ventures[vid]
		var m: Dictionary = st.get("manager", {})
		if m.is_empty():
			continue
		var v := info(vid)
		var produce: String = v.get("produce", "")
		var sp := Economy.sell_price(produce)
		for _i in n:
			var out := daily_output(vid)
			var stock := int(st.get("stock", 0)) + out
			if bool(st.get("auto_sell", true)):
				# 마트의 NPC 수요: 재고의 60~100%를 랜덤하게 사간다.
				var sold := int(round(stock * randf_range(0.6, 1.0)))
				sold = clampi(sold, 0, stock)
				total_gold += sold * sp
				stock -= sold
			st["stock"] = stock
	if total_gold > 0:
		Player.add_gold(total_gold)
	return total_gold
