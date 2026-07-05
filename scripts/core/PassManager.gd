extends Node
## 시즌 패스(무료 보상 트랙). 플레이만으로 포인트가 쌓이고, 단계마다 보상을 받는다.
## 과금 없음 — 모든 보상은 무료. 전 단계 완주 시 다음 회차(보상 증가)로 자동 갱신.

const TIERS := 12
const STEP := 60          # 단계당 필요 포인트(누적은 STEP*tier)

# 단계별 보상 정의(회차가 오를수록 _scaled로 증가). type별로 지급.
const REWARDS := [
	{"t": "gold", "v": 800,  "label": "💰 800G"},
	{"t": "item", "v": "potion_small", "q": 5, "label": "🧪 작은 물약 x5"},
	{"t": "sp",   "v": 2,    "label": "🪙 SP +2"},
	{"t": "gold", "v": 2000, "label": "💰 2,000G"},
	{"t": "item", "v": "magic_dust", "q": 5, "label": "✨ 마력가루 x5"},
	{"t": "fame", "v": 80,   "label": "⭐ 명성 +80"},
	{"t": "item", "v": "potion_big", "q": 3, "label": "🧪 큰 물약 x3"},
	{"t": "gold", "v": 6000, "label": "💰 6,000G"},
	{"t": "sp",   "v": 4,    "label": "🪙 SP +4"},
	{"t": "item", "v": "gemstone", "q": 2, "label": "💎 보석 x2"},
	{"t": "fame", "v": 300,  "label": "⭐ 명성 +300"},
	{"t": "item", "v": "mythril", "q": 3, "label": "⚒️ 미스릴 x3 + 보너스"},
]

func _ready() -> void:
	Events.monster_defeated.connect(func(_id, named): add_points(5 if named else 2))
	Events.quest_completed.connect(func(): add_points(8))
	Events.dungeon_cleared.connect(func(): add_points(6))
	Events.arena_won.connect(func(): add_points(2))
	Events.item_crafted.connect(func(_id): add_points(1))
	Events.day_passed.connect(func(_d): add_points(1))

func add_points(n: int) -> void:
	if n <= 0:
		return
	Player.pass_points += n
	Events.pass_changed.emit()

## tier(0-based)를 받기 위한 누적 포인트 임계값.
func threshold(tier: int) -> int:
	return STEP * (tier + 1)

## 다음(미수령) 단계가 수령 가능한가.
func can_claim() -> bool:
	return Player.pass_tier < TIERS and Player.pass_points >= threshold(Player.pass_tier)

## 회차 배수(회차가 오를수록 보상 증가).
func _mult() -> float:
	return 1.0 + 0.6 * (Player.pass_cycle - 1)

func reward_label(tier: int) -> String:
	if tier < 0 or tier >= REWARDS.size():
		return ""
	var r: Dictionary = REWARDS[tier]
	if Player.pass_cycle > 1 and r.t in ["gold", "fame"]:
		return "%s (x%.1f)" % [r.label, _mult()]
	return r.label

## 수령 가능한 다음 단계를 받는다. 보상 설명 반환(없으면 "").
func claim_next() -> String:
	if not can_claim():
		return ""
	var tier := Player.pass_tier
	var r: Dictionary = REWARDS[tier]
	var desc: String = r.get("label", "")
	match r.t:
		"gold":
			Player.add_gold(int(int(r.v) * _mult()))
		"fame":
			Player.add_fame(int(int(r.v) * _mult()))
		"sp":
			Player.add_skill_points(int(r.v))
		"item":
			var q: int = int(r.get("q", 1))
			Player.add_item(String(r.v), q)
			# 마지막 단계 보너스: 추가 골드
			if tier == TIERS - 1:
				Player.add_gold(int(10000 * _mult()))
	Player.pass_tier += 1
	# 전 단계 완주 → 다음 회차로(포인트 이월, 더 큰 보상)
	if Player.pass_tier >= TIERS:
		Player.pass_tier = 0
		Player.pass_points = max(0, Player.pass_points - threshold(TIERS - 1))
		Player.pass_cycle += 1
		Events.toast.emit("🎟️ 시즌 패스 %d회차 완주! 다음 시즌(보상 증가)이 열렸어요!" % (Player.pass_cycle - 1))
	Events.pass_changed.emit()
	Events.player_changed.emit()
	return desc
