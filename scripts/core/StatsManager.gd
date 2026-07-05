extends Node
## 통계 누적 + 업적 달성 추적. 행동 이벤트를 받아 카운터를 올리고, 기준 도달 시 업적 보상을 지급한다.

var stats: Dictionary = {
	"monsters_killed": 0, "named_killed": 0, "gold_earned_total": 0,
	"crafts": 0, "harvests": 0, "quests_done": 0, "max_fame": 0,
	"arena_wins": 0, "dungeons_cleared": 0, "fish_caught": 0,
	"golden_kills": 0, "friends_made": 0, "festivals": 0, "tower_best": 0,
	"ventures_owned": 0, "arena_best": 0, "forage": 0, "locs_found": 0,
}

## 임의 통계 누적 + 업적 체크(외부에서 호출).
func bump(key: String, n: int = 1) -> void:
	_inc(key, n)
var unlocked: Array = []   # 달성한 업적 id
var discovered_monsters: Array = []   # 도감: 조우한 몬스터 id
var discovered_items: Array = []      # 도감: 획득한 아이템 id
var codex_claimed: int = 0            # 받은 도감 보상 마일스톤 수

# 도감 수집 보상(누적 발견 몬스터 수)
const CODEX_MILESTONES := [
	{"count": 5,  "sp": 2, "gold": 1000},
	{"count": 10, "sp": 3, "gold": 3000},
	{"count": 20, "sp": 5, "gold": 8000},
	{"count": 30, "sp": 8, "gold": 20000},
]

func _ready() -> void:
	Events.monster_encountered.connect(func(id):
		if id != "" and id not in discovered_monsters:
			discovered_monsters.append(id)
			_check_codex()
			Events.stats_changed.emit())
	Events.item_obtained.connect(func(id):
		if id != "" and id not in discovered_items:
			discovered_items.append(id); Events.stats_changed.emit())
	Events.monster_defeated.connect(func(_id, named):
		_inc("monsters_killed", 1)
		if named: _inc("named_killed", 1))
	Events.gold_earned.connect(func(amt): _inc("gold_earned_total", amt))
	Events.item_crafted.connect(func(_id): _inc("crafts", 1))
	Events.crop_harvested.connect(func(_id, qty): _inc("harvests", qty))
	Events.quest_completed.connect(func(): _inc("quests_done", 1))
	Events.arena_won.connect(func(): _inc("arena_wins", 1))
	Events.dungeon_cleared.connect(func(): _inc("dungeons_cleared", 1))
	Events.fame_changed.connect(func(total): _set_max("max_fame", total))

func _inc(key: String, amount: int) -> void:
	stats[key] = int(stats.get(key, 0)) + amount
	_check_achievements()
	Events.stats_changed.emit()

## 외부에서 최고 기록형 통계 갱신(예: 도전의 탑 최고 층).
func record_max(key: String, value: int) -> void:
	_set_max(key, value)

func _set_max(key: String, value: int) -> void:
	if value > int(stats.get(key, 0)):
		stats[key] = value
		_check_achievements()
		Events.stats_changed.emit()

func _check_achievements() -> void:
	for a in Database.achievements:
		var id: String = a.id
		if id in unlocked:
			continue
		if int(stats.get(a.stat, 0)) >= int(a.threshold):
			unlocked.append(id)
			if int(a.get("gold", 0)) > 0: Player.add_gold(int(a.gold))
			if int(a.get("fame", 0)) > 0: Player.add_fame(int(a.fame))
			if int(a.get("sp", 0)) > 0: Player.add_skill_points(int(a.sp))
			Events.achievement_unlocked.emit(a.name)
			Events.toast.emit("🏅 업적 달성: %s!" % a.name)

func _check_codex() -> void:
	while codex_claimed < CODEX_MILESTONES.size() and discovered_monsters.size() >= int(CODEX_MILESTONES[codex_claimed].count):
		var m: Dictionary = CODEX_MILESTONES[codex_claimed]
		Player.add_gold(int(m.gold)); Player.add_skill_points(int(m.sp))
		codex_claimed += 1
		Events.toast.emit("📖 도감 보상! 몬스터 %d종 발견 — SP +%d, +%dG" % [int(m.count), int(m.sp), int(m.gold)])
		Events.achievement_unlocked.emit("도감 %d종" % int(m.count))

func progress(a: Dictionary) -> float:
	return clampf(float(stats.get(a.stat, 0)) / float(a.threshold), 0.0, 1.0)

func is_unlocked(id: String) -> bool:
	return id in unlocked

func to_dict() -> Dictionary:
	return {"stats": stats, "unlocked": unlocked,
		"dmon": discovered_monsters, "ditem": discovered_items, "codex_claimed": codex_claimed}

func from_dict(d: Dictionary) -> void:
	stats = d.get("stats", stats)
	unlocked = d.get("unlocked", [])
	discovered_monsters = d.get("dmon", [])
	discovered_items = d.get("ditem", [])
	codex_claimed = int(d.get("codex_claimed", 0))
	Events.stats_changed.emit()
