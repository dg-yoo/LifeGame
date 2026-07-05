extends Node
## 모든 정적 콘텐츠(JSON)를 로드해 사전 형태로 보관한다.
## 콘텐츠 추가는 data/*.json만 수정하면 되도록 설계.

var items: Dictionary = {}      # id -> item dict
var monsters: Dictionary = {}   # id -> monster dict
var jobs: Dictionary = {}       # id -> job dict
var skills: Dictionary = {}     # skill_id -> skill dict (소속 job_id 포함)
var titles: Array = []          # rank 순 정렬된 작위 배열
var economy: Dictionary = {}    # {config, trends}
var recipes: Dictionary = {}    # {smithing, cooking, crops}
var quests: Array = []          # 퀘스트 템플릿
var achievements: Array = []    # 업적 정의
var events: Array = []          # 마을 랜덤 이벤트
var businesses: Dictionary = {} # {managers, ventures} 사업/운영권 정의

func _ready() -> void:
	items = _load_indexed("res://data/items.json", "items")
	monsters = _load_indexed("res://data/monsters.json", "monsters")
	titles = _load_array("res://data/titles.json", "titles")
	economy = _load_json("res://data/economy.json")
	recipes = _load_json("res://data/recipes.json")
	quests = _load_array("res://data/quests.json", "quests")
	achievements = _load_array("res://data/achievements.json", "achievements")
	events = _load_array("res://data/events.json", "events")
	businesses = _load_json("res://data/businesses.json")
	_load_jobs()
	titles.sort_custom(func(a, b): return int(a.rank) < int(b.rank))

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("데이터 파일 없음: %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_error("JSON 파싱 실패: %s" % path)
		return {}
	return parsed

func _load_indexed(path: String, key: String) -> Dictionary:
	var data := _load_json(path)
	var out := {}
	for entry in data.get(key, []):
		out[entry["id"]] = entry
	return out

func _load_array(path: String, key: String) -> Array:
	return _load_json(path).get(key, [])

func _load_jobs() -> void:
	var data := _load_json("res://data/jobs.json")
	for job in data.get("jobs", []):
		jobs[job["id"]] = job
		for skill in job.get("skills", []):
			var s := (skill as Dictionary).duplicate()
			s["job_id"] = job["id"]
			skills[s["id"]] = s

# ---- 조회 헬퍼 ----
func item(id: String) -> Dictionary:
	return items.get(id, {})

func monster(id: String) -> Dictionary:
	return monsters.get(id, {})

func job(id: String) -> Dictionary:
	return jobs.get(id, {})

func skill(id: String) -> Dictionary:
	return skills.get(id, {})

func title_by_rank(rank: int) -> Dictionary:
	for t in titles:
		if int(t.rank) == rank:
			return t
	return {}

func random_monster(filter: String = "normal") -> Dictionary:
	var pool: Array = []
	for m in monsters.values():
		match filter:
			"normal":
				if not m.get("named", false) and not m.get("boss", false) and not m.get("raid", false):
					pool.append(m)
			"named":
				if m.get("named", false):
					pool.append(m)
			"boss":
				if m.get("boss", false):
					pool.append(m)
			"raid":
				if m.get("raid", false):
					pool.append(m)
	if pool.is_empty():
		return {}
	if filter == "normal":
		# 플레이어 수준에 맞는 티어를 가중 선택(초보는 약한 몬스터 위주, 성장하면 강한 몬스터 등장).
		var ptier := clampi(int(Player.combat_power() / 120.0) + 1, 1, 4)
		var weights: Array = []
		var total := 0.0
		for m in pool:
			var w: float = 1.0 / (1.0 + absf(float(int(m.get("tier", 1)) - ptier)))
			weights.append(w); total += w
		var r := randf() * total
		for i in pool.size():
			r -= weights[i]
			if r <= 0.0:
				return pool[i]
	return pool[randi() % pool.size()]
