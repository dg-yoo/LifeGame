extends Node
## 의뢰 보드. 항상 3개의 활성 의뢰가 있고, 완료해서 보상을 받으면 그 칸이 새 의뢰로 채워진다.
## 진행도는 Events의 행동 이벤트(처치/제작/수확/골드/명성)로 자동 추적된다.

const SLOTS := 3

# 활성 의뢰: { "tid": String, "progress": int, "claimed": bool }
var active: Array = []
var _templates: Dictionary = {}   # id -> template

func _ready() -> void:
	for q in Database.quests:
		_templates[q["id"]] = q
	Events.monster_defeated.connect(_on_monster_defeated)
	Events.item_crafted.connect(func(_id): _advance(["craft"], 1))
	Events.crop_harvested.connect(func(_id, qty): _advance(["gather"], qty))
	Events.gold_earned.connect(func(amt): _advance(["earn"], amt))
	Events.fame_changed.connect(func(total): _set_progress(["fame"], total))
	if active.is_empty():
		_fill_all()

func _on_monster_defeated(_id: String, is_named: bool) -> void:
	_advance(["kill"], 1)
	if is_named:
		_advance(["kill_named"], 1)

func template(tid: String) -> Dictionary:
	return _templates.get(tid, {})

func count_of(tid: String) -> int:
	return int(template(tid).get("count", 1))

func is_done(entry: Dictionary) -> bool:
	return int(entry.get("progress", 0)) >= count_of(entry.get("tid", ""))

# 누적형(처치/제작/수확/골드) 진행 증가
func _advance(types: Array, amount: int) -> void:
	var changed := false
	for e in active:
		var t := template(e.tid)
		if t.get("type", "") in types and not e.claimed and not is_done(e):
			e.progress = int(e.progress) + amount
			changed = true
	if changed:
		Events.quests_changed.emit()

# 도달형(명성 등) 진행 = 현재값으로 설정
func _set_progress(types: Array, value: int) -> void:
	var changed := false
	for e in active:
		var t := template(e.tid)
		if t.get("type", "") in types and not e.claimed:
			e.progress = value
			changed = true
	if changed:
		Events.quests_changed.emit()

func claim(index: int) -> bool:
	if index < 0 or index >= active.size():
		return false
	var e: Dictionary = active[index]
	if e.claimed or not is_done(e):
		return false
	var t := template(e.tid)
	Player.add_gold(int(t.get("gold", 0)))
	if int(t.get("fame", 0)) > 0:
		Player.add_fame(int(t.get("fame", 0)))
	if int(t.get("sp", 0)) > 0:
		Player.add_skill_points(int(t.get("sp", 0)))
	Events.toast.emit("의뢰 완료! '%s' (+%dG, 명성 +%d, SP +%d)" % [
		t.get("name", ""), int(t.get("gold", 0)), int(t.get("fame", 0)), int(t.get("sp", 0))])
	# 새 의뢰로 교체
	active[index] = _roll(_active_ids_except(index))
	Events.quest_completed.emit()
	Events.quests_changed.emit()
	return true

func _fill_all() -> void:
	active.clear()
	for i in SLOTS:
		active.append(_roll(_active_ids_except(-1)))
	Events.quests_changed.emit()

func _active_ids_except(skip: int) -> Array:
	var ids: Array = []
	for i in active.size():
		if i != skip:
			ids.append(active[i].tid)
	return ids

func _roll(exclude: Array) -> Dictionary:
	var pool: Array = []
	for tid in _templates:
		if tid not in exclude:
			pool.append(tid)
	if pool.is_empty():
		pool = _templates.keys()
	var tid: String = pool[randi() % pool.size()]
	var start := 0
	# 도달형(명성)은 현재값에서 시작
	if template(tid).get("type", "") == "fame":
		start = Player.fame
	return {"tid": tid, "progress": start, "claimed": false}

func to_dict() -> Dictionary:
	return {"active": active}

func from_dict(d: Dictionary) -> void:
	active = d.get("active", [])
	# 구버전/손상 세이브 방어: 필수 키 정규화, 유효하지 않은 항목은 새로 채움
	var cleaned: Array = []
	for e in active:
		if e is Dictionary and String(e.get("tid", "")) != "" and template(e.get("tid", "")) != {}:
			e["progress"] = int(e.get("progress", 0))
			e["claimed"] = bool(e.get("claimed", false))
			cleaned.append(e)
	active = cleaned
	while active.size() < SLOTS:
		active.append(_roll(_active_ids_except(-1)))
	if active.is_empty():
		_fill_all()
	else:
		Events.quests_changed.emit()
