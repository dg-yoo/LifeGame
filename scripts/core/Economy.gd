extends Node
## 경제 시뮬레이션.
## 각 commodity 가격은 base_price * ratio. ratio는 center를 향한 평균회귀 + 일일 변동(랜덤워크).
## 분기마다 트렌드가 선택되어 영향 카테고리의 center를 이동시킨다(중심치 이동).

const DAY_SECONDS := 12.0       # 실시간 12초 = 게임 내 1일
const SAVINGS_DAILY_RATE := 0.002  # 저축 일이자 0.2%

var day: int = 0
var quarter: int = 0
var current_trend: String = "stable"

var ratios: Dictionary = {}     # commodity_id -> 현재 가격비
var centers: Dictionary = {}    # commodity_id -> 중심 가격비
var price_history: Dictionary = {}  # commodity_id -> Array[float] (최근 추이)

var _cfg: Dictionary
var _timer: Timer

func _ready() -> void:
	_cfg = Database.economy.get("config", {})
	for iid in Database.items:
		if Database.item(iid).get("commodity", false):
			ratios[iid] = 1.0
			centers[iid] = 1.0
			price_history[iid] = [1.0]
	_timer = Timer.new()
	_timer.wait_time = DAY_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(advance_day)
	add_child(_timer)

var _last_season: int = 0

func advance_day() -> void:
	day += 1
	var s := season()
	if s != _last_season:
		_last_season = s
		Events.season_changed.emit(s)
		Events.toast.emit("%s %s이 찾아왔어요!" % [season_icon(), season_name()])
	var vol := float(_cfg.get("day_volatility", 0.05))
	var rev := float(_cfg.get("mean_reversion", 0.08))
	var lo := float(_cfg.get("min_price_ratio", 0.3))
	var hi := float(_cfg.get("max_price_ratio", 4.0))
	for iid in ratios:
		var r: float = ratios[iid]
		var c: float = centers[iid]
		# 평균회귀 + 가우시안 노이즈
		r += (c - r) * rev + randfn(0.0, vol)
		ratios[iid] = clampf(r, lo, hi)
		var hist: Array = price_history[iid]
		hist.append(ratios[iid])
		if hist.size() > 60:
			hist.pop_front()
	# 저축 이자 (겨울엔 2배)
	if Player.savings > 0:
		var rate := SAVINGS_DAILY_RATE * (2.0 if season() == 3 else 1.0)
		var interest := int(Player.savings * rate)
		if interest > 0:
			Player.savings += interest

	var dpq := int(_cfg.get("days_per_quarter", 90))
	if day % dpq == 0:
		_advance_quarter()
	Events.day_passed.emit(day)
	Events.market_updated.emit()

func _advance_quarter() -> void:
	quarter += 1
	var trends: Array = Database.economy.get("trends", [])
	if trends.is_empty():
		return
	var t: Dictionary = trends[randi() % trends.size()]
	current_trend = t.get("id", "stable")
	var drift := float(_cfg.get("center_drift_per_quarter", 0.35))
	var strength := float(t.get("strength", 0.0))
	# 모든 center를 1.0 쪽으로 살짝 복귀시킨 뒤 트렌드 적용
	for iid in centers:
		centers[iid] = lerpf(centers[iid], 1.0, 0.25)
	for iid in t.get("up", []):
		if centers.has(iid):
			centers[iid] = clampf(centers[iid] + drift * strength, 0.3, 4.0)
	for iid in t.get("down", []):
		if centers.has(iid):
			centers[iid] = clampf(centers[iid] - drift * strength, 0.3, 4.0)
	Events.quarter_passed.emit(quarter, current_trend)
	if strength > 0.0:
		Events.toast.emit("📰 [%d분기] %s — %s" % [quarter, t.get("name", ""), t.get("desc", "")])

const SEASON_LEN := 16   # 한 계절 길이(일)
const SEASON_NAMES := ["봄", "여름", "가을", "겨울"]
const SEASON_ICONS := ["🌸", "🌻", "🍂", "❄️"]

## 현재 계절 인덱스(0봄·1여름·2가을·3겨울).
func season() -> int:
	return int(day / SEASON_LEN) % 4

func season_name() -> String:
	return SEASON_NAMES[season()]

func season_icon() -> String:
	return SEASON_ICONS[season()]

## 현재 계절의 게임 보너스 안내 문구.
func season_bonus_text() -> String:
	match season():
		0: return "🌱 텃밭 성장 +20%"
		1: return "💰 전투 골드 +10%"
		2: return "⭐ 명성 획득 +10%"
		_: return "🏦 저축 이자 2배"

func current_trend_info() -> Dictionary:
	for t in Database.economy.get("trends", []):
		if t.get("id", "") == current_trend:
			return t
	return {}

# ---- 가격 ----
func price(item_id: String) -> int:
	var base := int(Database.item(item_id).get("base_price", 0))
	var r: float = ratios.get(item_id, 1.0)
	return max(1, int(round(base * r)))

func buy_price(item_id: String) -> int:
	# 거래 우대(%)는 매입가를 낮춰준다
	var disc := clampf(Player.trade_discount(), 0.0, 50.0) / 100.0
	return max(1, int(round(price(item_id) * (1.0 - disc * 0.5))))

func sell_price(item_id: String) -> int:
	# 판매가는 시세의 일부(상점 마진) + 거래 우대로 보정
	var disc := clampf(Player.trade_discount(), 0.0, 50.0) / 100.0
	return max(1, int(round(price(item_id) * (0.7 + disc * 0.4))))

func trend_pct(item_id: String) -> float:
	# 최근 추이 대비 변동률(%) — 투자 판단용
	var hist: Array = price_history.get(item_id, [1.0])
	if hist.size() < 2:
		return 0.0
	var prev: float = hist[max(0, hist.size() - 6)]
	if prev == 0.0:
		return 0.0
	return (hist[-1] - prev) / prev * 100.0

# ---- 투자(시장 보유) ----
func invest(item_id: String, qty: int) -> bool:
	var cost := price(item_id) * qty
	if not Player.spend_gold(cost):
		return false
	Player.market_holdings[item_id] = int(Player.market_holdings.get(item_id, 0)) + qty
	Events.toast.emit("%s %d 매수 (%dG)" % [Database.item(item_id).get("name", item_id), qty, cost])
	Events.player_changed.emit()
	return true

func divest(item_id: String, qty: int) -> bool:
	var held := int(Player.market_holdings.get(item_id, 0))
	if held < qty:
		Events.toast.emit("보유 수량이 부족합니다.")
		return false
	var bonus := 1.0 + clampf(Player.invest_bonus(), 0.0, 30.0) / 100.0
	var revenue := int(price(item_id) * qty * bonus)
	Player.market_holdings[item_id] = held - qty
	if Player.market_holdings[item_id] <= 0:
		Player.market_holdings.erase(item_id)
	Player.add_gold(revenue)
	Events.toast.emit("%s %d 매도 (+%dG)" % [Database.item(item_id).get("name", item_id), qty, revenue])
	return true

# ---- 세이브 ----
func to_dict() -> Dictionary:
	return {"day": day, "quarter": quarter, "current_trend": current_trend,
		"ratios": ratios, "centers": centers}

func from_dict(d: Dictionary) -> void:
	day = int(d.get("day", 0))
	_last_season = season()
	quarter = int(d.get("quarter", 0))
	current_trend = String(d.get("current_trend", "stable"))
	# 손상/변조 세이브 방어: 가격비를 정상 범위로 클램프(inf/NaN/극단값 차단)
	var lo := float(_cfg.get("min_price_ratio", 0.3))
	var hi := float(_cfg.get("max_price_ratio", 4.0))
	var lr: Dictionary = d.get("ratios", {})
	var lc: Dictionary = d.get("centers", {})
	for iid in ratios:
		if lr.has(iid):
			var v := float(lr[iid])
			ratios[iid] = clampf(v, lo, hi) if is_finite(v) else 1.0
		if lc.has(iid):
			var c := float(lc[iid])
			centers[iid] = clampf(c, lo, hi) if is_finite(c) else 1.0
	Events.market_updated.emit()
